#!/usr/bin/env bash
# 01.1 | FastQC per raw mate, MultiQC aggregate.
source "$(dirname "${BASH_SOURCE[0]}")/00.1-common.sh"
start 01.1-raw_qc
require_tool "$FASTQC_BIN"; require_tool "$MULTIQC_BIN"; require_tool unzip
load_samples; require_file "$RAW_QC/download.PASS"
grep -Fxq "manifest=$(file_sha "$MANIFEST")" "$RAW_QC/settings.txt" || die "Manifest changed after download"
[[ "$(wc -l < "$RAW_QC/raw_checksums.tsv")" -eq 49 ]] || die "Incomplete checksum table"
# Only manifest-listed reads; no lane-level or unrelated samples are analyzed.
mkdir -p "$RAW_QC/fastqc" "$RAW_QC/multiqc"
rm -f "$RAW_QC/raw_qc.PASS"
lock_settings "$RAW_QC/fastqc" "fastqc=$(version "$FASTQC_BIN")" "raw_manifest=$(file_sha "$RAW_QC/raw_checksums.tsv")"
for s in "${SAMPLES[@]}"; do
    for mate in 1 2; do
        f="$RAW_DIR/${s}_${mate}.fastq.gz"; require_file "$f"
        prefix="$RAW_QC/fastqc/${s}_${mate}_fastqc"
        if [[ -s "$prefix.PASS" && -s "$prefix.html" && -s "$prefix.zip" ]] && unzip -tq "$prefix.zip" >/dev/null; then
            note "Skip verified QC: $s/$mate"
        else
            "$FASTQC_BIN" --threads "$QC_THREADS" --outdir "$RAW_QC/fastqc" "$f"
            require_file "$prefix.html"; unzip -tq "$prefix.zip" >/dev/null
            date > "$prefix.PASS"
        fi
    done
done
"$MULTIQC_BIN" "$RAW_QC/fastqc" --outdir "$RAW_QC/multiqc" --force
require_file "$RAW_QC/multiqc/multiqc_report.html"
date > "$RAW_QC/raw_qc.PASS"
note "REVIEW before trimming: adapter, per-base quality/content, read lengths, overrepresented sequences."
