#!/usr/bin/env bash
# 05.0 | Pilot M-bias on two deduplicated libraries; then extract all 24.
# No coverage threshold here: preserve every covered CpG for later sensitivity analyses.
source "$(dirname "${BASH_SOURCE[0]}")/00.1-common.sh"
MODE="${1:-pilot}"
start "05.0-extraction-$MODE"
require_tool "$EXTRACT_BIN"; require_tool "$SAMTOOLS_BIN"; require_tool "$MULTIQC_BIN"
load_samples; require_file "$DEDUP_DIR/PASS"; require_file "$REF_QC/index/PASS"
case "$MODE" in
    pilot) ROOT="$METHYL_DIR/pilot"; SELECTED=("$PILOT_SAMPLE_1" "$PILOT_SAMPLE_2")
           I1=0; I2=0; I3=0; I4=0;;
    full) ROOT="$METHYL_DIR/full"; SELECTED=("${SAMPLES[@]}")
          require_file "$METHYL_DIR/pilot/PASS"
          [[ "$EXTRACT_APPROVED" == YES ]] || die "Review pilot M-bias; document and approve exclusions"
          I1="$IGNORE_R1"; I2="$IGNORE_R2"; I3="$IGNORE_3PRIME_R1"; I4="$IGNORE_3PRIME_R2";;
    *) die "Use pilot or full";;
esac
EXTRA=()
if [[ "$CYTOSINE_REPORT" == YES && "$MODE" == full ]]; then
    EXTRA=(--cytosine_report --genome_folder "$GENOME_DIR")
fi
lock_settings "$ROOT" "dedup=$(file_sha "$DEDUP_DIR/settings.txt")" "ignore_R1=$I1" "ignore_R2=$I2" "ignore_3prime_R1=$I3" "ignore_3prime_R2=$I4" "cytosine_report=${EXTRA[*]}" "extractor=$EXTRACT_BIN" "buffer=$EXTRACTION_BUFFER"
mkdir -p "$ROOT/reports"
rm -f "$ROOT/PASS"
for s in "${SELECTED[@]}"; do
    d="$ROOT/$s"; cov="$d/$s.bismark.cov.gz"
    if [[ -s "$d/PASS" && -s "$cov" && -s "$d/splitting_report.txt" && -s "$d/M-bias.txt" ]] && gzip -t "$cov"; then
        cp "$d/splitting_report.txt" "$ROOT/reports/${s}_splitting_report.txt"; cp "$d/M-bias.txt" "$ROOT/reports/$s.M-bias.txt"; continue
    fi
    require_file "$DEDUP_DIR/$s/PASS"; space_check "$ROOT"; space_check "$TMPDIR"; new_sample_dir "$d"
    bam="$DEDUP_DIR/$s/$s.deduplicated.bam"
    check_pairs "$bam"
    # Bismark standard .cov.gz stays one-based. --no_overlap avoids double counting overlap.
    # --scaffolds handles the fragmented reference. No --CX: coverage is CpG only.
    "$EXTRACT_BIN" --paired-end --no_overlap --gzip --bedGraph --scaffolds --cutoff 1 \
        --buffer_size "$EXTRACTION_BUFFER" --samtools_path "$(dirname "$(command -v "$SAMTOOLS_BIN")")" \
        --ignore "$I1" --ignore_r2 "$I2" --ignore_3prime "$I3" --ignore_3prime_r2 "$I4" \
        "${EXTRA[@]}" --output "$d" "$bam"
    f="$(one_file "$d/"*.bismark.cov.gz)"; mv "$f" "$cov"
    rpt="$(one_file "$d/"*_splitting_report.txt)"; mv "$rpt" "$d/splitting_report.txt"
    mb="$(one_file "$d/"*.M-bias.txt)"; mv "$mb" "$d/M-bias.txt"
    check_cov "$cov"
    cp "$d/splitting_report.txt" "$ROOT/reports/${s}_splitting_report.txt"; cp "$d/M-bias.txt" "$ROOT/reports/$s.M-bias.txt"
    date > "$d/PASS"
done
"$MULTIQC_BIN" "$ALIGN_DIR/reports" "$DEDUP_DIR/reports" "$ROOT/reports" --outdir "$ROOT/multiqc" --force
require_file "$ROOT/multiqc/multiqc_report.html"
date > "$ROOT/PASS"
note "PASS: $MODE extraction. Review M-bias, conversion proxy (CHG/CHH), coverage and sample representation."
