#!/usr/bin/env bash
# ============================================================
# 00.0 | Shared configuration (source; do not run directly)
# Edit persistent machine-specific settings in 00.0-settings.local.sh.
# ============================================================
CODE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$CODE_DIR/.." && pwd)"
# Optional: use an untracked, machine-specific settings file.
[[ ! -f "$CODE_DIR/00.0-settings.local.sh" ]] || source "$CODE_DIR/00.0-settings.local.sh"

REMOTE_URL="${REMOTE_URL:-https://github.com/ChrisMantegna/mytilus_methylation2.git}"
RUN_ID="${RUN_ID:-raven_rebuild_01}"
ASSEMBLY=GCF_036588685.1
RAW_URL="${RAW_URL:-https://owl.fish.washington.edu/nightingales/M_trossulus}"
EXPECTED_SEQUENCES=541
EXPECTED_BASES=1298590643
# Previous audited SHA-256: confirm it is the unmodified downloaded FASTA before enforcing.
EXPECTED_SHA256="${EXPECTED_SHA256:-3f59882f0c4768619d78eed08f1b1f4cf77b9ffba3e7dae31e275802481eb8d6}"

DATA_DIR="${DATA_DIR:-$PROJECT_DIR/data}"
OUTPUT_DIR="${OUTPUT_DIR:-$PROJECT_DIR/output}"
METADATA_DIR="${METADATA_DIR:-$PROJECT_DIR/metadata}"
LOG_DIR="$PROJECT_DIR/logs/$RUN_ID"
TMPDIR="${WORK_TMPDIR:-$PROJECT_DIR/tmp/$RUN_ID}"
export TMPDIR
MANIFEST="$METADATA_DIR/sample_manifest.tsv"
RAW_DIR="$DATA_DIR/raw"
REF_DIR="$DATA_DIR/ref/$ASSEMBLY"
GENOME_DIR="$REF_DIR/genome"
GENOME_FASTA="$GENOME_DIR/genome.fa"
REF_QC="$OUTPUT_DIR/reference_qc/$ASSEMBLY"
RAW_QC="$OUTPUT_DIR/qc_reports/$RUN_ID"
TRIM_ROOT="$DATA_DIR/trimmed"
TRIM_DIR="$TRIM_ROOT/fastp/$RUN_ID"
TRIM_QC="$TRIM_ROOT/fastqc/$RUN_ID"
TRIM_MQC="$TRIM_ROOT/multiqc/$RUN_ID"
PILOT_DIR="$OUTPUT_DIR/alignment_pilot/$RUN_ID"
ALIGN_DIR="$OUTPUT_DIR/aligned_full/$RUN_ID"
DEDUP_DIR="$OUTPUT_DIR/deduplicated/$RUN_ID"
METHYL_DIR="$OUTPUT_DIR/methylation_extraction/$RUN_ID"
HANDOFF_DIR="$OUTPUT_DIR/handoff/$RUN_ID"

# Conservative starting resources; check Raven and lab policy before increasing.
QC_THREADS="${QC_THREADS:-2}"
TRIM_THREADS="${TRIM_THREADS:-4}"
INDEX_THREADS="${INDEX_THREADS:-4}"
ALIGN_PARALLEL="${ALIGN_PARALLEL:-1}"
SORT_THREADS="${SORT_THREADS:-2}"
EXTRACTION_BUFFER="${EXTRACTION_BUFFER:-4G}"
MIN_FREE_GIB="${MIN_FREE_GIB:-300}"
# QC-derived historical candidates. Approvals must be recorded in settings.
TRIM_FRONT="${TRIM_FRONT:-20}"
TRIM_TAIL="${TRIM_TAIL:-20}"
TRIM_APPROVED="${TRIM_APPROVED:-YES}"
LIBRARY_DIRECTION="${LIBRARY_DIRECTION:-non_directional}"
DIRECTION_APPROVED="${DIRECTION_APPROVED:-NO}"
MAX_INSERT="${MAX_INSERT:-500}"
PILOT_SAMPLE_1="${PILOT_SAMPLE_1:-69M}"
PILOT_SAMPLE_2="${PILOT_SAMPLE_2:-272M}"
PILOT_PAIRS="${PILOT_PAIRS:-1000000}"
SCORE_MIN="${SCORE_MIN:-L,0,-0.6}"
ALIGN_APPROVED="${ALIGN_APPROVED:-NO}"
# M-bias end exclusions in addition to fastp trim, in bases. Choose after pilot.
IGNORE_R1="${IGNORE_R1:-0}"
IGNORE_R2="${IGNORE_R2:-0}"
IGNORE_3PRIME_R1="${IGNORE_3PRIME_R1:-0}"
IGNORE_3PRIME_R2="${IGNORE_3PRIME_R2:-0}"
EXTRACT_APPROVED="${EXTRACT_APPROVED:-NO}"
# Optional: cytosine report is genome-wide and potentially enormous.
CYTOSINE_REPORT="${CYTOSINE_REPORT:-NO}"

# Explicit executables or commands already in PATH. No broad /home/shared search.
FASTQC_BIN="${FASTQC_BIN:-fastqc}"
MULTIQC_BIN="${MULTIQC_BIN:-multiqc}"
FASTP_BIN="${FASTP_BIN:-fastp}"
BISMARK_BIN="${BISMARK_BIN:-bismark}"
BISMARK_PREP_BIN="${BISMARK_PREP_BIN:-bismark_genome_preparation}"
BOWTIE2_BIN="${BOWTIE2_BIN:-bowtie2}"
BOWTIE2_INSPECT_BIN="${BOWTIE2_INSPECT_BIN:-bowtie2-inspect}"
DEDUP_BIN="${DEDUP_BIN:-deduplicate_bismark}"
EXTRACT_BIN="${EXTRACT_BIN:-bismark_methylation_extractor}"
SAMTOOLS_BIN="${SAMTOOLS_BIN:-samtools}"
