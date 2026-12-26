#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
for f in "$ROOT"/code/*.sh; do bash -n "$f"; done
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
export DATA_DIR="$WORK/data" OUTPUT_DIR="$WORK/output" METADATA_DIR="$WORK/metadata" WORK_TMPDIR="$WORK/tmp"
mkdir -p "$METADATA_DIR"
source "$ROOT/code/00.1-common.sh"
printf 'sample_id\tsample_code\tsite_name\tpah_group\ttreatment\treplicate_within_site\n' > "$MANIFEST"
for i in {1..6}; do
    group=Low; trt=0; if (( i > 3 )); then group=High; trt=1; fi
    for j in {1..4}; do
        printf 's%s%s\tAA%s%s\tSite %s\t%s\t%s\t%s\n' "$i" "$j" "$i" "$j" "$i" "$group" "$trt" "$j"
    done
done >> "$MANIFEST"
load_samples
[[ "${#SAMPLES[@]}" -eq 24 ]]
cp "$MANIFEST" "$WORK/good.tsv"
sed -i '2s/Low/High/' "$MANIFEST"
if (load_samples >/dev/null 2>&1); then echo "Unbalanced manifest accepted"; exit 1; fi
cp "$WORK/good.tsv" "$MANIFEST"
lock_settings "$WORK/lock" "alpha=1"
lock_settings "$WORK/lock" "alpha=1"
if (lock_settings "$WORK/lock" "alpha=2" >/dev/null 2>&1); then echo "Changed settings accepted"; exit 1; fi
printf 'NC_1.1\t1\t1\t50\t1\t1\nNC_1.1\t2\t2\t100\t5\t0\n' | gzip -c > "$WORK/good.cov.gz"
check_cov "$WORK/good.cov.gz"
printf 'NC_1.1\t0\t1\t50\t1\t1\n' | gzip -c > "$WORK/bad.cov.gz"
if (check_cov "$WORK/bad.cov.gz" >/dev/null 2>&1); then echo "Invalid coverage accepted"; exit 1; fi
printf 'NC_1.1\t2\t2\t50\t2\t1\n' | gzip -c > "$WORK/bad.cov.gz"
if (check_cov "$WORK/bad.cov.gz" >/dev/null 2>&1); then echo "Inconsistent percentage accepted"; exit 1; fi
cat > "$WORK/mock_samtools" <<'MOCK'
#!/usr/bin/env bash
case "$1" in quickcheck) exit 0;; view) cat "$2";; *) exit 1;; esac
MOCK
chmod +x "$WORK/mock_samtools"; SAMTOOLS_BIN="$WORK/mock_samtools"
printf 'readA\t99\nreadA\t147\nreadB\t83\nreadB\t163\n' > "$WORK/good.sam"
check_pairs "$WORK/good.sam"
printf 'readA\t99\nreadB\t147\nreadA\t83\nreadB\t163\n' > "$WORK/bad.sam"
if (check_pairs "$WORK/bad.sam" >/dev/null 2>&1); then echo "Nonadjacent BAM pairs accepted"; exit 1; fi
new_sample_dir "$WORK/sample"; touch "$WORK/sample/partial"
new_sample_dir "$WORK/sample"; [[ ! -e "$WORK/sample/partial" ]]
find "$WORK" -name partial | grep -q partial
echo "PASS: Bash syntax, manifest validation, immutable settings, coverage validation, pair order, partial preservation"
