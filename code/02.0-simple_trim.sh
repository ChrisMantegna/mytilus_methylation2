#!/usr/bin/env bash
# 02.0 | Trim approved paired reads with fastp.
source "$(dirname "${BASH_SOURCE[0]}")/00.1-common.sh"
start 02.0-simple_trim
require_tool "$FASTP_BIN"; load_samples
require_file "$RAW_QC/raw_qc.PASS"
[[ "$TRIM_APPROVED" == YES ]] || die "Review raw QC, document trim choices and set TRIM_APPROVED=YES"
space_check "$TRIM_DIR"; space_check "$TMPDIR"
lock_settings "$TRIM_DIR" "front=$TRIM_FRONT" "tail=$TRIM_TAIL" "fastp=$(version "$FASTP_BIN")" "raw_manifest=$(file_sha "$RAW_QC/raw_checksums.tsv")"
rm -f "$TRIM_DIR/PASS"
for s in "${SAMPLES[@]}"; do
    d="$TRIM_DIR/$s"
    r1="$d/${s}_R1.fastp-trim.fq.gz"; r2="$d/${s}_R2.fastp-trim.fq.gz"
    if [[ -s "$d/PASS" && -s "$r1" && -s "$r2" && -s "$d/$s.fastp.json" && -s "$d/$s.fastp.html" ]] && gzip -t "$r1" "$r2"; then
        note "Skip verified trim: $s"; continue
    fi
    space_check "$TRIM_DIR"; new_sample_dir "$d"
    require_file "$RAW_DIR/${s}_1.fastq.gz"; require_file "$RAW_DIR/${s}_2.fastq.gz"
    "$FASTP_BIN" --in1 "$RAW_DIR/${s}_1.fastq.gz" --in2 "$RAW_DIR/${s}_2.fastq.gz" \
        --out1 "$r1" --out2 "$r2" --detect_adapter_for_pe \
        --trim_front1 "$TRIM_FRONT" --trim_front2 "$TRIM_FRONT" \
        --trim_tail1 "$TRIM_TAIL" --trim_tail2 "$TRIM_TAIL" \
        --thread "$TRIM_THREADS" --json "$d/$s.fastp.json" --html "$d/$s.fastp.html"
    gzip -t "$r1" "$r2"; require_file "$d/$s.fastp.json"; require_file "$d/$s.fastp.html"
    date > "$d/PASS"
done
date > "$TRIM_DIR/PASS"
