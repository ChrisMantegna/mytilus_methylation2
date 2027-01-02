#!/usr/bin/env bash
# 05.1 | OPTIONAL coverage previews, derived from the same raw cov1 files.
# Do not feed these as primary methylKit input or rerun extraction for each threshold.
source "$(dirname "${BASH_SOURCE[0]}")/00.1-common.sh"
start 05.1-coverage_filter
load_samples; require_file "$METHYL_DIR/full/PASS"
CUTOFF="${1:-5}"
[[ "$CUTOFF" == 3 || "$CUTOFF" == 5 || "$CUTOFF" == 10 ]] || die "Choose 3, 5 or 10"
ROOT="$METHYL_DIR/filtered_cov/min${CUTOFF}x"
mkdir -p "$ROOT"; space_check "$ROOT"
printf 'sample_id\tminimum_depth\tretained_loci\n' > "$ROOT/summary.tsv"
for s in "${SAMPLES[@]}"; do
    f="$METHYL_DIR/full/$s/$s.bismark.cov.gz"; require_file "$f"
    out="$ROOT/$s.min${CUTOFF}x.bismark.cov.gz"
    gzip -dc "$f" | awk -v min="$CUTOFF" 'BEGIN{FS=OFS="\t"} $5+$6>=min' | gzip -c > "$out.part"
    gzip -t "$out.part"; mv "$out.part" "$out"
    n="$(gzip -dc "$out" | wc -l)"
    printf '%s\t%s\t%s\n' "$s" "$CUTOFF" "$n" >> "$ROOT/summary.tsv"
done
date > "$ROOT/PASS"
