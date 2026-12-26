#!/usr/bin/env bash
# 03.2 | Full paired-end production alignment.
source "$(dirname "${BASH_SOURCE[0]}")/00.1-common.sh"
start 03.2-my_env_bismark_only
require_tool "$BISMARK_BIN"; require_tool "$BOWTIE2_BIN"; require_tool "$SAMTOOLS_BIN"; require_tool "$MULTIQC_BIN"
load_samples; require_file "$PILOT_DIR/PASS"; require_file "$TRIM_QC/PASS"; require_file "$REF_QC/index/PASS"
[[ "$ALIGN_APPROVED" == YES && "$DIRECTION_APPROVED" == YES ]] || die "Review pilot and trimmed QC; approve production settings explicitly."
direction_args
grep -Fxq "direction=$LIBRARY_DIRECTION" "$PILOT_DIR/settings.txt" || die "Direction differs from pilot"
grep -Fxq "max_insert=$MAX_INSERT" "$PILOT_DIR/settings.txt" || die "Insert limit differs from pilot"
grep -Fxq "trim=$(file_sha "$TRIM_DIR/settings.txt")" "$PILOT_DIR/settings.txt" || die "Trim settings differ from pilot"
lock_settings "$ALIGN_DIR" "score=$SCORE_MIN" "direction=$LIBRARY_DIRECTION" "max_insert=$MAX_INSERT" "parallel=$ALIGN_PARALLEL" "pilot=$(file_sha "$PILOT_DIR/settings.txt")" "trim=$(file_sha "$TRIM_DIR/settings.txt")" "reference=$(cat "$REF_QC/reference.PASS")" "bismark=$(version "$BISMARK_BIN")"
# Do not use a score not actually piloted without deliberately extending the pilot.
case "$SCORE_MIN" in L,0,-0.6|L,0,-0.8|L,0,-1.0) ;; *) die "Score was not in the pilot grid";; esac
rm -f "$ALIGN_DIR/PASS"
reports=()
for s in "${SAMPLES[@]}"; do
    d="$ALIGN_DIR/$s"
    if [[ -s "$d/PASS" && -s "$d/aligned.bam" && -s "$d/alignment_report.txt" ]] && "$SAMTOOLS_BIN" quickcheck "$d/aligned.bam"; then
        reports+=("$d/alignment_report.txt"); continue
    fi
    require_file "$TRIM_DIR/$s/PASS"; space_check "$ALIGN_DIR"; space_check "$TMPDIR"; new_sample_dir "$d"
    "$BISMARK_BIN" --genome "$GENOME_DIR" "${DIRECTION_ARGS[@]}" --path_to_bowtie2 "$(dirname "$(command -v "$BOWTIE2_BIN")")" --samtools_path "$(dirname "$(command -v "$SAMTOOLS_BIN")")" \
        --score_min "$SCORE_MIN" -X "$MAX_INSERT" --parallel "$ALIGN_PARALLEL" \
        -1 "$TRIM_DIR/$s/${s}_R1.fastp-trim.fq.gz" -2 "$TRIM_DIR/$s/${s}_R2.fastp-trim.fq.gz" -o "$d" --basename "$s"
    bam="$(one_file "$d/"*.bam)"; report="$(one_file "$d/"*_PE_report.txt)"
    # Keep original Bismark report name so MultiQC can recognize the sample.
    mv "$bam" "$d/aligned.bam"; cp "$report" "$d/alignment_report.txt"
    check_pairs "$d/aligned.bam"; date > "$d/PASS"; reports+=("$report")
done
# Per-sample canonical reports are copied into a dedicated report folder for MultiQC.
mkdir -p "$ALIGN_DIR/reports"
for s in "${SAMPLES[@]}"; do cp "$ALIGN_DIR/$s/alignment_report.txt" "$ALIGN_DIR/reports/${s}_bismark_bt2_PE_report.txt"; done
"$MULTIQC_BIN" "$ALIGN_DIR/reports" --outdir "$ALIGN_DIR/multiqc" --force
require_file "$ALIGN_DIR/multiqc/multiqc_report.html"; date > "$ALIGN_DIR/PASS"
note "PASS: 24 full alignments. Inspect mapping and context proportions."
