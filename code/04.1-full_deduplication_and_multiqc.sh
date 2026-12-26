#!/usr/bin/env bash
# 04.1 | Deduplicate aligned paired BAMs; optional separate viewing BAM omitted.
source "$(dirname "${BASH_SOURCE[0]}")/00.1-common.sh"
start 04.1-full_deduplication_and_multiqc
require_tool "$DEDUP_BIN"; require_tool "$SAMTOOLS_BIN"; require_tool "$MULTIQC_BIN"
export PATH="$(dirname "$(command -v "$SAMTOOLS_BIN")"):$PATH"
load_samples; require_file "$ALIGN_DIR/PASS"
lock_settings "$DEDUP_DIR" "alignment=$(file_sha "$ALIGN_DIR/settings.txt")" "dedup=$DEDUP_BIN" "samtools=$(version "$SAMTOOLS_BIN")"
mkdir -p "$DEDUP_DIR/reports"
rm -f "$DEDUP_DIR/PASS"
for s in "${SAMPLES[@]}"; do
    d="$DEDUP_DIR/$s"; bam="$d/$s.deduplicated.bam"
    if [[ -s "$d/PASS" && -s "$bam" && -s "$d/dedup_report.txt" ]] && "$SAMTOOLS_BIN" quickcheck "$bam"; then
        cp "$d/dedup_report.txt" "$DEDUP_DIR/reports/$s.deduplication_report.txt"; continue
    fi
    require_file "$ALIGN_DIR/$s/PASS"; space_check "$DEDUP_DIR"; new_sample_dir "$d"
    check_pairs "$ALIGN_DIR/$s/aligned.bam"
    "$DEDUP_BIN" --paired --bam --output_dir "$d" "$ALIGN_DIR/$s/aligned.bam"
    out="$(one_file "$d/"*.deduplicated.bam)"; rpt="$(one_file "$d/"*.deduplication_report.txt)"
    mv "$out" "$bam"; mv "$rpt" "$d/dedup_report.txt"
    check_pairs "$bam"; cp "$d/dedup_report.txt" "$DEDUP_DIR/reports/$s.deduplication_report.txt"
    date > "$d/PASS"
done
"$MULTIQC_BIN" "$ALIGN_DIR/reports" "$DEDUP_DIR/reports" --outdir "$DEDUP_DIR/multiqc" --force
require_file "$DEDUP_DIR/multiqc/multiqc_report.html"; date > "$DEDUP_DIR/PASS"
note "PASS: precisely 24 pair-ordered deduplicated BAMs. Check duplication rates."
