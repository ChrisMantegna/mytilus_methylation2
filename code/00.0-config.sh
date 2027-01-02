#!/usr/bin/env bash
CODE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$CODE_DIR/.." && pwd)"
[[ -f "$CODE_DIR/00.0-settings.local.sh" ]] || { echo "Copy 00.0-settings.local.example.sh to 00.0-settings.local.sh first" >&2; exit 1; }
source "$CODE_DIR/00.0-settings.local.sh"
: "${WORK_ROOT:?Set WORK_ROOT to your confirmed Klone storage directory}"
: "${RUN_ID:?Set RUN_ID}"
[[ "$WORK_ROOT" =~ ^/gscratch/[A-Za-z0-9_./-]+$ && "$WORK_ROOT" != */.. && "$WORK_ROOT" != */../* ]] || { echo "Use an absolute /gscratch project directory" >&2; exit 1; }
[[ "$RUN_ID" =~ ^[A-Za-z0-9._-]+$ && "$RUN_ID" != "." && "$RUN_ID" != ".." ]] || { echo "Invalid RUN_ID" >&2; exit 1; }
MODE="${WGBS_MODE:-full}"
case "$MODE" in full|smoke) ;; *) exit 2;; esac
ASSEMBLY=GCF_036588685.1
RAW_URL=https://owl.fish.washington.edu/nightingales/M_trossulus
EXPECTED_SEQUENCES=541
EXPECTED_BASES=1298590643
EXPECTED_SHA256=3f59882f0c4768619d78eed08f1b1f4cf77b9ffba3e7dae31e275802481eb8d6
MANIFEST="$PROJECT_DIR/metadata/sample_manifest.tsv"
RAW_DIR="$WORK_ROOT/data/raw"
REF_DIR="$WORK_ROOT/data/ref/$ASSEMBLY"
GENOME_DIR="$REF_DIR/genome"
GENOME_FASTA="$GENOME_DIR/genome.fa"
REF_QC="$WORK_ROOT/reference_qc/$ASSEMBLY"
CONTAINER="$WORK_ROOT/containers/mytilus-wgbs.sif"
CONTAINER_RECORD="$CONTAINER.sha256"
RUN_ROOT="$WORK_ROOT/runs/$RUN_ID/$MODE"
LOG_DIR="$RUN_ROOT/logs"
TMPDIR="${WGBS_TMP:-$RUN_ROOT/tmp}"
export TMPDIR
RAW_QC="$RUN_ROOT/raw_qc"
TRIM_DIR="$RUN_ROOT/trimmed"
TRIM_QC="$RUN_ROOT/trimmed_qc"
TRIM_MQC="$TRIM_QC/multiqc"
PILOT_DIR="$RUN_ROOT/pilot"
ALIGN_DIR="$RUN_ROOT/aligned"
DEDUP_DIR="$RUN_ROOT/deduplicated"
MBIAS_DIR="$RUN_ROOT/mbias"
METHYL_DIR="$RUN_ROOT/methylation"
HANDOFF_DIR="$RUN_ROOT/handoff"
SMOKE_PAIRS=10000
MIN_FREE_GIB="${MIN_FREE_GIB:-100}"
QC_THREADS=2
TRIM_THREADS=4
INDEX_THREADS=4
ALIGN_PARALLEL="${ALIGN_PARALLEL:-1}"
EXTRACTION_BUFFER=4G
FASTQC_BIN=fastqc
MULTIQC_BIN=multiqc
FASTP_BIN=fastp
BISMARK_BIN=bismark
BISMARK_PREP_BIN=bismark_genome_preparation
BOWTIE2_BIN=bowtie2
BOWTIE2_INSPECT_BIN=bowtie2-inspect
DEDUP_BIN=deduplicate_bismark
EXTRACT_BIN=bismark_methylation_extractor
SAMTOOLS_BIN=samtools
