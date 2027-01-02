# Copy to code/00.0-settings.local.sh and edit. Never put tokens/passwords here.
RUN_ID=raven_rebuild_01
# DATA_DIR=mytilus_methylation2/data
# OUTPUT_DIR=/mytilus_methylation2/output
# WORK_TMPDIR=/path/to/large/storage/tmp
FASTQC_BIN=/home/shared/8TB_HDD_02/cnmntgna/miniconda3/envs/mytilus_wgbs/bin/fastqc
MULTIQC_BIN=/home/shared/8TB_HDD_02/cnmntgna/miniconda3/envs/mytilus_wgbs/bin/multiqc
FASTP_BIN=/home/shared/8TB_HDD_02/cnmntgna/miniconda3/envs/mytilus_wgbs/bin/fastp
BISMARK_BIN=/home/shared/8TB_HDD_02/cnmntgna/miniconda3/envs/mytilus_wgbs/bin/bismark
BISMARK_PREP_BIN=/home/shared/8TB_HDD_02/cnmntgna/miniconda3/envs/mytilus_wgbs/bin/bismark_genome_preparation
BOWTIE2_BIN=/home/shared/8TB_HDD_02/cnmntgna/miniconda3/envs/mytilus_wgbs/bin/bowtie2
BOWTIE2_INSPECT_BIN=/home/shared/8TB_HDD_02/cnmntgna/miniconda3/envs/mytilus_wgbs/bin/bowtie2-inspect
DEDUP_BIN=/home/shared/8TB_HDD_02/cnmntgna/miniconda3/envs/mytilus_wgbs/bin/deduplicate_bismark
EXTRACT_BIN=//home/shared/8TB_HDD_02/cnmntgna/miniconda3/envs/mytilus_wgbs/bin/bismark_methylation_extractor
SAMTOOLS_BIN=/home/shared/8TB_HDD_02/cnmntgna/miniconda3/envs/mytilus_wgbs/bin/samtools
# Decisions: change NO to YES only after reviewing evidence; record in metadata/decisions.tsv.
TRIM_FRONT=20
TRIM_TAIL=20
TRIM_APPROVED=NO
LIBRARY_DIRECTION=non_directional
DIRECTION_APPROVED=NO
MAX_INSERT=500
PILOT_SAMPLE_1=69M
PILOT_SAMPLE_2=272M
PILOT_PAIRS=1000000
SCORE_MIN=L,0,-0.6
ALIGN_APPROVED=NO
IGNORE_R1=0
IGNORE_R2=0
IGNORE_3PRIME_R1=0
IGNORE_3PRIME_R2=0
EXTRACT_APPROVED=NO
CYTOSINE_REPORT=NO
MIN_FREE_GIB=300


