#!/usr/bin/env bash
# 02.1 | FastQC on trimmed reads and MultiQC with fastp reports.
source "$(dirname "${BASH_SOURCE[0]}")/00.1-common.sh"
start 02.1-trimmed_qc
require_tool "$FASTQC_BIN"; require_tool "$MULTIQC_BIN"; require_tool unzip
load_samples; require_file "$TRIM_DIR/PASS"
mkdir -p "$TRIM_QC" "$TRIM_MQC"
lock_settings "$TRIM_QC" "trim_settings=$(file_sha "$TRIM_DIR/settings.txt")" "fastqc=$(version "$FASTQC_BIN")"
rm -f "$TRIM_QC/PASS"
reports=()
for s in "${SAMPLES[@]}"; do
    require_file "$TRIM_DIR/$s/PASS"; reports+=("$TRIM_DIR/$s/$s.fastp.json")
    for mate in 1 2; do
        f="$TRIM_DIR/$s/${s}_R${mate}.fastp-trim.fq.gz"; require_file "$f"
        prefix="$TRIM_QC/${s}_R${mate}.fastp-trim_fastqc"
        if [[ -s "$prefix.PASS" && -s "$prefix.html" && -s "$prefix.zip" ]] && unzip -tq "$prefix.zip" >/dev/null; then
            continue
        fi
        "$FASTQC_BIN" --threads "$QC_THREADS" --outdir "$TRIM_QC" "$f"
        require_file "$prefix.html"; unzip -tq "$prefix.zip" >/dev/null; date > "$prefix.PASS"
    done
done
"$MULTIQC_BIN" "$TRIM_QC" "${reports[@]}" --outdir "$TRIM_MQC" --force
require_file "$TRIM_MQC/multiqc_report.html"; date > "$TRIM_QC/PASS"
note "REVIEW trimmed length, quality, adapter content and retained paired reads."
