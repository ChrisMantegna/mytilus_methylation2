#!/bin/bash
# All analysis stages run inside the same Apptainer image via Slurm.
source "$(dirname "${BASH_SOURCE[0]}")/00.1-common.sh"
require_compute
stage="${1:?Specify stage}"; task="${2:-0}"
start "$stage"
load_samples
if [[ "$MODE" == smoke ]]; then
    printf '%s\n' "${SAMPLES[@]}" | grep -Fxq "$PILOT_SAMPLE_1" || die "Smoke sample missing from manifest"
    SAMPLES=("$PILOT_SAMPLE_1")
    TRIM_APPROVED=YES; DIRECTION_APPROVED=YES; ALIGN_APPROVED=YES; EXTRACT_APPROVED=YES
    SCORE_MIN=L,0,-0.6
    IGNORE_R1=0; IGNORE_R2=0; IGNORE_3PRIME_R1=0; IGNORE_3PRIME_R2=0
    CYTOSINE_REPORT=NO
fi
# All approvals and pilot settings remain explicit for full mode.
[[ "$task" =~ ^[0-9]+$ ]] || die "Invalid task index"
base=("manifest=$(manifest_id)" "container=$(container_id)" "mode=$MODE")
check_member() { printf '%s\n' "${SAMPLES[@]}" | grep -Fxq "$1" || die "Sample not in manifest: $1"; }
select_sample() { ((task < ${#SAMPLES[@]})) || die "Task exceeds manifest"; s="${SAMPLES[$task]}"; }
verify_raw() {
    local s="$1" read name f expected actual md5file checksum_source
    mkdir -p "$RAW_QC/$s"
    printf 'sample_id\tread\tfile\tpublished_md5\tobserved_md5\tstatus\tchecksum_source\n' > "$RAW_QC/$s/raw_checksums.tsv.part"
    for read in 1 2; do
        name="${s}_${read}.fastq.gz"; f="$RAW_DIR/$name"; require_file "$f"
        md5file="$RAW_QC/$s/$name.md5sum"
        # Prefer the independently published sidecar if still available online.
        if curl --fail --location --retry 2 --connect-timeout 20 --max-time 120 -o "$md5file.part" "$RAW_URL/$name.md5sum"; then
            mv "$md5file.part" "$md5file"
            checksum_source="$RAW_URL/$name.md5sum"
            if [[ -s "$RAW_DIR/$name.md5sum" ]]; then
                [[ "$(awk 'NR==1{print tolower($1)}' "$RAW_DIR/$name.md5sum")" == "$(awk 'NR==1{print tolower($1)}' "$md5file")" ]] || die "Local and publisher sidecars disagree: $name"
            fi
        elif [[ -s "$RAW_DIR/$name.md5sum" ]]; then
            cp "$RAW_DIR/$name.md5sum" "$md5file"
            checksum_source="LabData original publisher sidecar: $name.md5sum"
        else
            die "Publisher unreachable and no original MD5 sidecar from LabData for $name"
        fi
        expected="$(awk 'NR==1{print tolower($1)}' "$md5file")"
        [[ "$expected" =~ ^[a-f0-9]{32}$ ]] || die "Invalid published checksum for $name"
        actual="$(md5sum "$f" | awk '{print $1}')"
        [[ "$actual" == "$expected" ]] || die "MD5 mismatch: $name; do not overwrite or proceed"
        gzip -t "$f"
        printf '%s\t%s\t%s\t%s\t%s\tPASS\t%s\n' "$s" "$read" "$name" "$expected" "$actual" "$checksum_source" >> "$RAW_QC/$s/raw_checksums.tsv.part"
    done
    mv "$RAW_QC/$s/raw_checksums.tsv.part" "$RAW_QC/$s/raw_checksums.tsv"
}
raw_signature() { stat -c '%n\t%s\t%Y' "$RAW_DIR/${s}_1.fastq.gz" "$RAW_DIR/${s}_2.fastq.gz"; }
raw_unchanged() {
    require_file "$RAW_QC/$s/raw_signature.txt"
    [[ "$(raw_signature)" == "$(cat "$RAW_QC/$s/raw_signature.txt")" ]] || die "Raw file size/mtime changed: $s; revalidate in a new RUN_ID"
}
raw_inputs() {
    if [[ "$MODE" == smoke ]]; then
        in1="$RAW_QC/$s/subset/${s}_1.fastq.gz"; in2="$RAW_QC/$s/subset/${s}_2.fastq.gz"
    else
        in1="$RAW_DIR/${s}_1.fastq.gz"; in2="$RAW_DIR/${s}_2.fastq.gz"
    fi
    require_file "$in1"; require_file "$in2"
}
qc_pair() {
    local directory="$1" f prefix
    shift; mkdir -p "$directory"
    "$FASTQC_BIN" --threads "$QC_THREADS" --outdir "$directory" "$@"
    for f in "$@"; do
        prefix="$(basename "$f")"; prefix="${prefix%.gz}"; prefix="${prefix%.*}"
        require_file "$directory/${prefix}_fastqc.html"
        unzip -tq "$directory/${prefix}_fastqc.zip" >/dev/null
    done
}
multiqc() {
    local out="$1"; shift
    mkdir -p "$out"
    "$MULTIQC_BIN" "$@" --outdir "$out" --force
    require_file "$out/multiqc_report.html"
}
check_approval() {
    [[ "$1" == YES ]] || die "$2: review reports, record decision, change approval to YES"
}
check_ref() {
    require_file "$REF_QC/reference.PASS"; require_file "$REF_QC/index/PASS"
    # Index stage verified full FASTA SHA and dictionary; do not sha256 the 1.3Gb FASTA on every task.
    grep -Fxq "reference_sha=$(cat "$REF_QC/reference.PASS")" "$REF_QC/index/settings.txt" || die "Index/reference mismatch"
    grep -Fxq "container=$(container_id)" "$REF_QC/index/settings.txt" || die "Index was built with a different container"
}
run_align() {
    local d="$1" score="$2" limit="$3"; local -a subset=()
    [[ "$limit" == 0 ]] || subset=(-u "$limit")
    require_file "$TRIM_DIR/$s/PASS"; direction_args
    if [[ -s "$d/PASS" ]]; then
        require_file "$d/$s.bam"; require_file "$d/alignment_report.txt"
        "$SAMTOOLS_BIN" quickcheck "$d/$s.bam"; return
    fi
    space_check "$RUN_ROOT"; new_sample_dir "$d"
    "$BISMARK_BIN" --genome "$GENOME_DIR" "${DIRECTION_ARGS[@]}" \
        --path_to_bowtie2 "$(dirname "$(command -v "$BOWTIE2_BIN")")" \
        --samtools_path "$(dirname "$(command -v "$SAMTOOLS_BIN")")" \
        --score_min "$score" -X "$MAX_INSERT" --parallel "$ALIGN_PARALLEL" "${subset[@]}" \
        -1 "$TRIM_DIR/$s/${s}_R1.fastp-trim.fq.gz" -2 "$TRIM_DIR/$s/${s}_R2.fastp-trim.fq.gz" -o "$d" --basename "$s"
    bam="$(one_file "$d/"*.bam)"; report="$(one_file "$d/"*_PE_report.txt)"
    [[ "$bam" == "$d/$s.bam" ]] || mv "$bam" "$d/$s.bam"
    cp "$report" "$d/alignment_report.txt"
    check_pairs "$d/$s.bam"
    "$SAMTOOLS_BIN" flagstat "$d/$s.bam" > "$d/flagstat.txt"
    date > "$d/PASS"
}
trim_lock() {
    require_file "$RAW_QC/PASS"
    lock_settings "$TRIM_DIR" "${base[@]}" "raw=$(file_sha "$RAW_QC/raw_checksums.tsv")" "front=$TRIM_FRONT" "tail=$TRIM_TAIL"
}
pilot_lock() {
    check_ref; require_file "$TRIM_QC/PASS"; check_approval "$DIRECTION_APPROVED" direction
    [[ "$PILOT_SAMPLE_1" != "$PILOT_SAMPLE_2" ]] || die "Use distinct pilot samples"
    check_member "$PILOT_SAMPLE_1"; check_member "$PILOT_SAMPLE_2"
    lock_settings "$PILOT_DIR" "${base[@]}" "trim=$(file_sha "$TRIM_DIR/settings.txt")" "reference=$(cat "$REF_QC/reference.PASS")" \
        "direction=$LIBRARY_DIRECTION" "parallel=$ALIGN_PARALLEL" "insert=$MAX_INSERT" "pairs=$PILOT_PAIRS" "samples=$PILOT_SAMPLE_1,$PILOT_SAMPLE_2" "scores=L,0,-0.6;L,0,-0.8;L,0,-1.0"
}
align_lock() {
    check_ref; require_file "$TRIM_QC/PASS"; check_approval "$ALIGN_APPROVED" alignment; check_approval "$DIRECTION_APPROVED" direction
    local p=smoke
    if [[ "$MODE" == full ]]; then
        pilot_lock; require_file "$PILOT_DIR/PASS"; p="$(file_sha "$PILOT_DIR/settings.txt")"
        case "$SCORE_MIN" in L,0,-0.6|L,0,-0.8|L,0,-1.0) ;; *) die "Score outside validated pilot grid";; esac
    fi
    lock_settings "$ALIGN_DIR" "${base[@]}" "trim=$(file_sha "$TRIM_DIR/settings.txt")" "reference=$(cat "$REF_QC/reference.PASS")" "pilot=$p" "score=$SCORE_MIN" "direction=$LIBRARY_DIRECTION" "parallel=$ALIGN_PARALLEL" "insert=$MAX_INSERT"
}
dedup_lock() {
    align_lock
    lock_settings "$DEDUP_DIR" "${base[@]}" "alignment=$(file_sha "$ALIGN_DIR/settings.txt")" "mode=paired"
}
mbias_lock() {
    dedup_lock
    lock_settings "$MBIAS_DIR" "${base[@]}" "dedup=$(file_sha "$DEDUP_DIR/settings.txt")" "overlap=excluded" "end_exclusions=0"
}
extract_lock() {
    mbias_lock; require_file "$MBIAS_DIR/PASS"; check_approval "$EXTRACT_APPROVED" extraction
    for n in "$IGNORE_R1" "$IGNORE_R2" "$IGNORE_3PRIME_R1" "$IGNORE_3PRIME_R2"; do [[ "$n" =~ ^[0-9]+$ ]] || die "Invalid M-bias exclusion"; done
    [[ "$CYTOSINE_REPORT" == YES || "$CYTOSINE_REPORT" == NO ]] || die "Invalid CYTOSINE_REPORT"
    lock_settings "$METHYL_DIR" "${base[@]}" "dedup=$(file_sha "$DEDUP_DIR/settings.txt")" "mbias=$(file_sha "$MBIAS_DIR/settings.txt")" \
        "ignore=$IGNORE_R1,$IGNORE_R2,$IGNORE_3PRIME_R1,$IGNORE_3PRIME_R2" "no_overlap=YES" "cpg_coverage=YES" "cytosine_report=$CYTOSINE_REPORT"
}
case "$stage" in
raw)
    select_sample
    lock_settings "$RAW_QC" "${base[@]}" "source=LabData rsync; MD5 from $RAW_URL or original LabData publisher sidecar"
    d="$RAW_QC/$s"
    if [[ -s "$d/PASS" ]]; then require_file "$d/raw_checksums.tsv"; raw_unchanged; raw_inputs; note "Already passed: $s"; exit 0; fi
    new_sample_dir "$d"; verify_raw "$s"; raw_signature > "$d/raw_signature.txt"
    if [[ "$MODE" == smoke ]]; then
        mkdir -p "$d/subset"
        python3 "$CODE_DIR/subset_pairs.py" "$RAW_DIR/${s}_1.fastq.gz" "$RAW_DIR/${s}_2.fastq.gz" "$d/subset/${s}_1.fastq.gz" "$d/subset/${s}_2.fastq.gz" "$SMOKE_PAIRS"
    fi
    raw_inputs; qc_pair "$d/fastqc" "$in1" "$in2"; date > "$d/PASS"
    ;;
raw-summary)
    lock_settings "$RAW_QC" "${base[@]}" "source=LabData rsync; MD5 from $RAW_URL or original LabData publisher sidecar"
    paths=()
    printf 'sample_id\tread\tfile\tpublished_md5\tobserved_md5\tstatus\tchecksum_source\n' > "$RAW_QC/raw_checksums.tsv.part"
    for s in "${SAMPLES[@]}"; do
        require_file "$RAW_QC/$s/PASS"; require_file "$RAW_QC/$s/raw_checksums.tsv"; raw_unchanged
        tail -n +2 "$RAW_QC/$s/raw_checksums.tsv" >> "$RAW_QC/raw_checksums.tsv.part"
        paths+=("$RAW_QC/$s/fastqc")
    done
    mv "$RAW_QC/raw_checksums.tsv.part" "$RAW_QC/raw_checksums.tsv"
    multiqc "$RAW_QC/multiqc" "${paths[@]}"
    date > "$RAW_QC/PASS"
    ;;
trim)
    select_sample; check_approval "$TRIM_APPROVED" trimming; trim_lock
    d="$TRIM_DIR/$s"; raw_unchanged; raw_inputs
    r1="$d/${s}_R1.fastp-trim.fq.gz"; r2="$d/${s}_R2.fastp-trim.fq.gz"
    if [[ -s "$d/PASS" ]]; then require_file "$r1"; require_file "$r2"; require_file "$d/$s.fastp.json"; exit 0; fi
    space_check "$RUN_ROOT"; new_sample_dir "$d"
    "$FASTP_BIN" --in1 "$in1" --in2 "$in2" --out1 "$r1" --out2 "$r2" --detect_adapter_for_pe \
        --trim_front1 "$TRIM_FRONT" --trim_front2 "$TRIM_FRONT" --trim_tail1 "$TRIM_TAIL" --trim_tail2 "$TRIM_TAIL" \
        --thread "$TRIM_THREADS" --json "$d/$s.fastp.json" --html "$d/$s.fastp.html"
    gzip -t "$r1" "$r2"; require_file "$d/$s.fastp.json"; require_file "$d/$s.fastp.html"; date > "$d/PASS"
    ;;
trim-qc)
    select_sample; trim_lock; require_file "$TRIM_DIR/$s/PASS"
    lock_settings "$TRIM_QC" "${base[@]}" "trim=$(file_sha "$TRIM_DIR/settings.txt")"
    d="$TRIM_QC/$s"; if [[ -s "$d/PASS" ]]; then exit 0; fi
    new_sample_dir "$d"
    qc_pair "$d" "$TRIM_DIR/$s/${s}_R1.fastp-trim.fq.gz" "$TRIM_DIR/$s/${s}_R2.fastp-trim.fq.gz"
    date > "$d/PASS"
    ;;
trim-summary)
    trim_lock; lock_settings "$TRIM_QC" "${base[@]}" "trim=$(file_sha "$TRIM_DIR/settings.txt")"
    paths=()
    for s in "${SAMPLES[@]}"; do require_file "$TRIM_DIR/$s/PASS"; require_file "$TRIM_QC/$s/PASS"; paths+=("$TRIM_QC/$s" "$TRIM_DIR/$s/$s.fastp.json"); done
    multiqc "$TRIM_MQC" "${paths[@]}"
    date > "$TRIM_QC/PASS"
    ;;
pilot)
    [[ "$MODE" == full ]] || die "Full pilot only"; pilot_lock
    ((task < 6)) || die "Pilot tasks 0–5"
    samples=("$PILOT_SAMPLE_1" "$PILOT_SAMPLE_2"); scores=(0.6 0.8 1.0)
    s="${samples[$((task/3))]}"; score="${scores[$((task%3))]}"
    run_align "$PILOT_DIR/$s/score_$score" "L,0,-$score" "$PILOT_PAIRS"
    ;;
pilot-summary)
    pilot_lock
    printf 'sample_id\tscore_min\tmetric\tvalue\n' > "$PILOT_DIR/pilot_metrics.tsv.part"
    for s in "$PILOT_SAMPLE_1" "$PILOT_SAMPLE_2"; do
        for score in 0.6 0.8 1.0; do
            d="$PILOT_DIR/$s/score_$score"; require_file "$d/PASS"; require_file "$d/alignment_report.txt"
            awk -v s="$s" -v score="L,0,-$score" -F ':' '/Sequence pairs analysed in total:|Number of paired-end alignments with a unique best hit:|Mapping efficiency:|C methylated in CpG context:|C methylated in CHG context:|C methylated in CHH context:/ {gsub(/^[ \t]+/,"",$2);print s "\t" score "\t" $1 "\t" $2}' "$d/alignment_report.txt" >> "$PILOT_DIR/pilot_metrics.tsv.part"
        done
    done
    mv "$PILOT_DIR/pilot_metrics.tsv.part" "$PILOT_DIR/pilot_metrics.tsv"
    [[ "$(grep -c 'Mapping efficiency' "$PILOT_DIR/pilot_metrics.tsv")" == 6 ]] || die "Missing pilot mapping metrics"
    date > "$PILOT_DIR/PASS"
    ;;
align)
    select_sample; align_lock; run_align "$ALIGN_DIR/$s" "$SCORE_MIN" 0
    ;;
align-summary)
    align_lock; reports=()
    for s in "${SAMPLES[@]}"; do require_file "$ALIGN_DIR/$s/PASS"; reports+=("$(one_file "$ALIGN_DIR/$s/"*_PE_report.txt)"); done
    multiqc "$ALIGN_DIR/multiqc" "${reports[@]}"; date > "$ALIGN_DIR/PASS"
    ;;
dedup)
    select_sample; dedup_lock; require_file "$ALIGN_DIR/$s/PASS"; d="$DEDUP_DIR/$s"
    if [[ -s "$d/PASS" ]]; then require_file "$d/$s.deduplicated.bam"; "$SAMTOOLS_BIN" quickcheck "$d/$s.deduplicated.bam"; exit 0; fi
    space_check "$RUN_ROOT"; new_sample_dir "$d"
    check_pairs "$ALIGN_DIR/$s/$s.bam"
    "$DEDUP_BIN" --paired --bam --output_dir "$d" "$ALIGN_DIR/$s/$s.bam"
    bam="$(one_file "$d/"*.deduplicated.bam)"; require_file "$(one_file "$d/"*deduplication_report.txt)"
    [[ "$bam" == "$d/$s.deduplicated.bam" ]] || mv "$bam" "$d/$s.deduplicated.bam"
    check_pairs "$d/$s.deduplicated.bam"
    "$SAMTOOLS_BIN" flagstat "$d/$s.deduplicated.bam" > "$d/flagstat.txt"
    date > "$d/PASS"
    ;;
mbias)
    select_sample; mbias_lock; require_file "$DEDUP_DIR/$s/PASS"; d="$MBIAS_DIR/$s"
    if [[ -s "$d/PASS" ]]; then require_file "$(one_file "$d/"*M-bias.txt)"; exit 0; fi
    new_sample_dir "$d"
    check_pairs "$DEDUP_DIR/$s/$s.deduplicated.bam"
    "$EXTRACT_BIN" --paired-end --no_overlap --mbias_only --output "$d" "$DEDUP_DIR/$s/$s.deduplicated.bam"
    require_file "$(one_file "$d/"*M-bias.txt)"
    date > "$d/PASS"
    ;;
mbias-summary)
    mbias_lock; reports=()
    for s in "${SAMPLES[@]}"; do
        require_file "$DEDUP_DIR/$s/PASS"; require_file "$MBIAS_DIR/$s/PASS"
        reports+=("$(one_file "$DEDUP_DIR/$s/"*deduplication_report.txt)" "$(one_file "$MBIAS_DIR/$s/"*M-bias.txt)")
    done
    multiqc "$MBIAS_DIR/multiqc" "${reports[@]}"; date > "$MBIAS_DIR/PASS"
    ;;
extract)
    select_sample; extract_lock; d="$METHYL_DIR/$s"; require_file "$DEDUP_DIR/$s/PASS"
    if [[ -s "$d/PASS" ]]; then require_file "$d/$s.bismark.cov.gz"; exit 0; fi
    space_check "$RUN_ROOT"; new_sample_dir "$d"
    args=()
    if [[ "$CYTOSINE_REPORT" == YES ]]; then args=(--cytosine_report --genome_folder "$GENOME_DIR"); fi
    check_pairs "$DEDUP_DIR/$s/$s.deduplicated.bam"
    "$EXTRACT_BIN" --paired-end --no_overlap --comprehensive --gzip --bedGraph --counts --cutoff 1 --buffer_size "$EXTRACTION_BUFFER" \
        --ignore "$IGNORE_R1" --ignore_r2 "$IGNORE_R2" --ignore_3prime "$IGNORE_3PRIME_R1" --ignore_3prime_r2 "$IGNORE_3PRIME_R2" \
        --output "$d" "${args[@]}" "$DEDUP_DIR/$s/$s.deduplicated.bam"
    cov="$(one_file "$d/"*.bismark.cov.gz)"; require_file "$(one_file "$d/"*splitting_report.txt)"
    require_file "$(one_file "$d/"*M-bias.txt)"; require_file "$(one_file "$d/"*.bedGraph.gz)"
    check_cov "$cov"
    gzip -dc "$cov" | awk -F '\t' 'NR==FNR {if(FNR>1) len[$1]=$2;next} !($1 in len)||$2>len[$1]{bad++} END{if(bad)exit 1}' "$REF_QC/reference_sequence_dictionary.tsv" -
    [[ "$cov" == "$d/$s.bismark.cov.gz" ]] || mv "$cov" "$d/$s.bismark.cov.gz"
    if [[ "$CYTOSINE_REPORT" == YES ]]; then require_file "$(one_file "$d/"*CpG_report.txt.gz)"; fi
    sha256sum "$d/$s.bismark.cov.gz" > "$d/coverage.sha256"
    date > "$d/PASS"
    ;;
extract-summary)
    extract_lock; require_file "$ALIGN_DIR/PASS"; reports=(); mkdir -p "$HANDOFF_DIR"
    printf 'sample_id\tcoverage_path\tsha256\n' > "$HANDOFF_DIR/coverage_manifest.tsv.part"
    for s in "${SAMPLES[@]}"; do
        d="$METHYL_DIR/$s"; require_file "$d/PASS"; sha256sum -c "$d/coverage.sha256"
        printf '%s\t%s\t%s\n' "$s" "$d/$s.bismark.cov.gz" "$(awk '{print $1}' "$d/coverage.sha256")" >> "$HANDOFF_DIR/coverage_manifest.tsv.part"
        reports+=("$(one_file "$ALIGN_DIR/$s/"*_PE_report.txt)" "$(one_file "$DEDUP_DIR/$s/"*deduplication_report.txt)" "$(one_file "$d/"*splitting_report.txt)" "$(one_file "$d/"*M-bias.txt)")
    done
    multiqc "$METHYL_DIR/multiqc" "${reports[@]}"
    mv "$HANDOFF_DIR/coverage_manifest.tsv.part" "$HANDOFF_DIR/coverage_manifest.tsv"
    cp "$MANIFEST" "$HANDOFF_DIR/sample_manifest.tsv"
    date > "$METHYL_DIR/PASS"
    ;;
*) die "Unknown stage: $stage";;
esac
note "PASS: $stage task=$task"
