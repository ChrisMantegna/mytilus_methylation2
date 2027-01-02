#!/usr/bin/env bash
# Small shared helpers: keeps the actual analysis scripts readable.
set -euo pipefail
shopt -s nullglob
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/00.0-config.sh"
die() { echo "ERROR: $*" >&2; exit 1; }
note() { printf '[%s] %s\n' "$(date '+%F %T')" "$*"; }
require_file() { [[ -s "$1" ]] || die "Missing or empty: $1"; }
require_tool() {
    local executable
    executable="$(command -v "$1")" || die "Tool not found: $1 (activate environment or edit settings)"
    [[ -f "$executable" && -x "$executable" ]] || die "Not an executable file: $executable"
}
start() {
    [[ "$RUN_ID" =~ ^[A-Za-z0-9._-]+$ && "$RUN_ID" != "." && "$RUN_ID" != ".." ]] || die "Invalid RUN_ID"
    mkdir -p "$LOG_DIR" "$TMPDIR"
    # A fresh log per invocation, including retries.
    exec > >(tee -a "$LOG_DIR/$1.$(date +%Y%m%d-%H%M%S).$$.log") 2>&1
    note "$1 | host $(hostname) | run $RUN_ID"
    trap 'echo "FAILED at line $LINENO (exit $?)" >&2' ERR
}
space_check() {
    local target="$1" avail
    mkdir -p "$target"
    avail="$(df -Pk "$target" | awk 'END{print $4}')"
    (( avail >= MIN_FREE_GIB * 1024 * 1024 )) || die "Free storage below ${MIN_FREE_GIB} GiB on $target"
}
# Lock decisions per stage so a changed parameter cannot silently reuse old outputs.
# A changed upstream stage requires a NEW RUN_ID and downstream rerun.
lock_settings() {
    local folder="$1"; shift
    mkdir -p "$folder"
    local proposed
    proposed="$(printf '%s\n' "$@")"
    local tmp
    tmp="$(mktemp "$folder/.settings.XXXXXX")"
    printf '%s\n' "$proposed" > "$tmp"
    # Atomic hardlink: concurrent array tasks cannot write a partial settings file.
    if ln "$tmp" "$folder/settings.txt" 2>/dev/null; then :; fi
    rm -f "$tmp"
    [[ -s "$folder/settings.txt" && "$(cat "$folder/settings.txt")" == "$proposed" ]] || die "Settings changed in $folder. Use a new RUN_ID."
}
version() { "$1" --version 2>&1 || die "Cannot get version from $1"; }
file_sha() { sha256sum "$1" | awk '{print $1}'; }
# Require an exact sample list, not a wildcard download of the entire nightingales folder.
load_samples() {
    require_file "$MANIFEST"
    mapfile -t SAMPLES < <(awk -F '\t' 'NR>1 {sub(/\r$/, "", $1); print $1}' "$MANIFEST")
    [[ "$(head -n1 "$MANIFEST" | cut -f1)" == sample_id ]] || die "Manifest first column must be sample_id"
    [[ "${#SAMPLES[@]}" -eq 24 ]] || die "Expected exactly 24 sample rows"
    awk -F '\t' '
    NR==1 {if ($1!="sample_id" || $2!="sample_code" || $3!="site_name" || $4!="pah_group" || $5!="treatment" || $6!="replicate_within_site") exit 1; next}
    {sub(/\r$/, "", $6); group=tolower($4);
     if(NF!=6 || $2=="" || $3=="" || (group!="high" && group!="low") ||
        $5!=(group=="high"?1:0) || $6!~/^[1-4]$/ || codes[$2]++ || reps[$3 SUBSEP $6]++) bad=1;
     if($3 in groups && groups[$3]!=group) bad=1;
     groups[$3]=group; sites[$3]++; groups_n[group]++}
    END{for(s in sites){n++; if(sites[s]!=4) bad=1; site_groups[groups[s]]++}
        if(bad || n!=6 || groups_n["high"]!=12 || groups_n["low"]!=12 || site_groups["high"]!=3 || site_groups["low"]!=3) exit 1}' "$MANIFEST" || die "Manifest format/design invalid: verify six sites, unique codes and four replicates/site"
    local s
    for s in "${SAMPLES[@]}"; do
        [[ "$s" =~ ^[A-Za-z0-9_-]+$ ]] || die "Invalid sample ID: $s"
    done
    [[ "$(printf '%s\n' "${SAMPLES[@]}" | sort -u | wc -l)" -eq 24 ]] || die "Duplicate sample IDs"
}
# Exact number of files for patterns; avoids choosing the first ambiguous match.
one_file() {
    [[ "$#" -eq 1 && -s "$1" ]] || die "Expected exactly one nonempty file; got: $*"
    printf '%s\n' "$1"
}
# Preserve interrupted work for diagnosis; retry into a clean directory.
new_sample_dir() {
    local d="$1"
    if [[ -e "$d" ]]; then
        mv "$d" "$d.incomplete.$(date +%s).$$"
    fi
    mkdir -p "$d"
}
# Check that the BAM consists of adjacent pairs, one primary R1 + R2 per name.
# A full read of the BAM is intentional. It catches the prior pair-order failure.
check_pairs() {
    "$SAMTOOLS_BIN" quickcheck -v "$1"
    "$SAMTOOLS_BIN" view "$1" | awk '
    NR%2==1 {name=$1; flag=$2}
    NR%2==0 {
        a=int(flag/64)%2; b=int($2/64)%2
        c=int(flag/128)%2; d=int($2/128)%2
        if ($1!=name || a+b!=1 || c+d!=1 || a+c!=1 || b+d!=1 ||
            int(flag/256)%2 || int($2/256)%2 ||
            int(flag/2048)%2 || int($2/2048)%2 ||
            flag%2!=1 || $2%2!=1) bad++
    }
    END {if(NR==0 || NR%2 || bad) {print "Invalid adjacent pairs:",bad+0,"records:",NR > "/dev/stderr"; exit 1}}'
}
direction_args() {
    DIRECTION_ARGS=()
    case "$LIBRARY_DIRECTION" in
        directional) ;;
        non_directional) DIRECTION_ARGS=(--non_directional);;
        pbat) DIRECTION_ARGS=(--pbat);;
        *) die "Invalid LIBRARY_DIRECTION";;
    esac
}
# A basic standard Bismark coverage file is 1-based, six columns, CpG only.
# Allow small rounding differences between reported percentages and counts.
check_cov() {
    gzip -t "$1"
    gzip -dc "$1" | awk 'BEGIN{FS="\t"}
    NF!=6 || $2!~/^[0-9]+$/ || $3!~/^[0-9]+$/ || $5!~/^[0-9]+$/ || $6!~/^[0-9]+$/ ||
      $2<1 || $2!=$3 || $5+$6<=0 || $4!~/^[0-9]+([.][0-9]+)?$/ || $4<0 || $4>100 {bad++;next}
    {err=$4-100*$5/($5+$6); if(err>0.02 || err< -0.02) bad++}
    END{if(NR==0 || bad){print "Invalid coverage rows:",bad+0,"records:",NR > "/dev/stderr";exit 1}}'
}

require_compute() {
    [[ -n "${SLURM_JOB_ID:-}" || -n "${WGBS_IN_ALLOCATION:-}" ]] || die "Run this stage via Slurm, not the login node."
}
container_id() { require_file "$CONTAINER_RECORD"; awk 'NR==1{print $1}' "$CONTAINER_RECORD"; }
manifest_id() { file_sha "$MANIFEST"; }
