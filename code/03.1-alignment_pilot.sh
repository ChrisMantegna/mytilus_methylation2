#!/usr/bin/env bash
# 03.1 | Compare candidate score_min values before production.
source "$(dirname "${BASH_SOURCE[0]}")/00.1-common.sh"
start 03.1-alignment_pilot
require_tool "$BISMARK_BIN"; require_tool "$BOWTIE2_BIN"; require_tool "$SAMTOOLS_BIN"
load_samples; require_file "$REF_QC/index/PASS"; require_file "$TRIM_QC/PASS"
[[ "$DIRECTION_APPROVED" == YES ]] || die "Confirm library prep direction and document in decisions.tsv"
direction_args
[[ "$PILOT_SAMPLE_1" != "$PILOT_SAMPLE_2" ]] || die "Choose two distinct samples"
lock_settings "$PILOT_DIR" "direction=$LIBRARY_DIRECTION" "pairs=$PILOT_PAIRS" "max_insert=$MAX_INSERT" "trim=$(file_sha "$TRIM_DIR/settings.txt")" "reference=$(cat "$REF_QC/reference.PASS")" "bismark=$(version "$BISMARK_BIN")"
rm -f "$PILOT_DIR/PASS"
for s in "$PILOT_SAMPLE_1" "$PILOT_SAMPLE_2"; do
    printf '%s\n' "${SAMPLES[@]}" | grep -Fxq "$s" || die "Pilot sample not in manifest: $s"
    require_file "$TRIM_DIR/$s/PASS"
    for score in 'L,0,-0.6' 'L,0,-0.8' 'L,0,-1.0'; do
        label="${score##*,}"; d="$PILOT_DIR/$s/score_${label#-}"
        if [[ -s "$d/PASS" && -s "$d/aligned.bam" && -s "$d/alignment_report.txt" ]] && "$SAMTOOLS_BIN" quickcheck "$d/aligned.bam"; then continue; fi
        space_check "$PILOT_DIR"; new_sample_dir "$d"
        "$BISMARK_BIN" --genome "$GENOME_DIR" "${DIRECTION_ARGS[@]}" --path_to_bowtie2 "$(dirname "$(command -v "$BOWTIE2_BIN")")" --samtools_path "$(dirname "$(command -v "$SAMTOOLS_BIN")")" \
            --score_min "$score" -X "$MAX_INSERT" --parallel "$ALIGN_PARALLEL" -u "$PILOT_PAIRS" \
            -1 "$TRIM_DIR/$s/${s}_R1.fastp-trim.fq.gz" -2 "$TRIM_DIR/$s/${s}_R2.fastp-trim.fq.gz" -o "$d" --basename "$s"
        bam="$(one_file "$d/"*.bam)"; report="$(one_file "$d/"*_PE_report.txt)"
        mv "$bam" "$d/aligned.bam"; mv "$report" "$d/alignment_report.txt"
        check_pairs "$d/aligned.bam"; date > "$d/PASS"
    done
done
printf 'sample_id\tscore_min\tmetric\tvalue\n' > "$PILOT_DIR/pilot_metrics.tsv"
for s in "$PILOT_SAMPLE_1" "$PILOT_SAMPLE_2"; do
    for score in 0.6 0.8 1.0; do
        awk -v s="$s" -v score="L,0,-$score" -F ':' '/Sequence pairs analysed in total:|Number of paired-end alignments with a unique best hit:|Mapping efficiency:|C methylated in CpG context:|C methylated in CHG context:|C methylated in CHH context:/ {gsub(/^[ \t]+/,"",$2);print s "\t" score "\t" $1 "\t" $2}' "$PILOT_DIR/$s/score_$score/alignment_report.txt" >> "$PILOT_DIR/pilot_metrics.tsv"
    done
done
date > "$PILOT_DIR/PASS"
note "Review pilot metrics and all reports. A mapping increase alone is not sufficient evidence."
