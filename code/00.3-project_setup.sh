#!/usr/bin/env bash
# 00.3 | Create project directories and record software availability.
source "$(dirname "${BASH_SOURCE[0]}")/00.1-common.sh"
start 00.3-project_setup
mkdir -p "$METADATA_DIR" "$RAW_DIR" "$GENOME_DIR" "$REF_QC" "$RAW_QC" "$TRIM_DIR" "$TRIM_QC" "$TRIM_MQC" "$PILOT_DIR" "$ALIGN_DIR" "$DEDUP_DIR" "$METHYL_DIR" "$HANDOFF_DIR"
space_check "$DATA_DIR"; space_check "$OUTPUT_DIR"; space_check "$TMPDIR"
bash "$CODE_DIR/00.2-git_and_raven.sh" capacity "$DATA_DIR"
for tool in "$FASTQC_BIN" "$MULTIQC_BIN" "$FASTP_BIN" "$BISMARK_BIN" "$BISMARK_PREP_BIN" "$BOWTIE2_BIN" "$BOWTIE2_INSPECT_BIN" "$DEDUP_BIN" "$EXTRACT_BIN" "$SAMTOOLS_BIN"; do
    if command -v "$tool" >/dev/null && [[ -f "$(command -v "$tool")" && -x "$(command -v "$tool")" ]]; then
        printf '%s\t%s\n' "$tool" "$(command -v "$tool")"
        "$tool" --version 2>&1 || echo "Version flag unavailable; inspect installed help"
    else
        echo "Not available: $tool"
    fi
done
note "Directories ready. Complete and verify metadata/sample_manifest.tsv before downloading."
