# Copy to 00.0-settings.local.sh on Klone. Edit before submitting.
# Paths must be absolute, shared between login and compute nodes, and free of spaces.
# WORK_ROOT=/gscratch/srlab/YOUR_NETID/mytilus_methylation2
# If lab storage unavailable, explicitly choose /gscratch/scrubbed/YOUR_NETID/mytilus_methylation2 (21-day purge).
WORK_ROOT=
SLURM_ACCOUNT=
SLURM_PARTITION=
RUN_ID=klone_rebuild_01
# The manifest stays under the code checkout; do not replace with a guessed sample list.
TRIM_FRONT=20
TRIM_TAIL=20
TRIM_APPROVED=NO
LIBRARY_DIRECTION=non_directional
DIRECTION_APPROVED=NO
MAX_INSERT=500
# Leave 1 through smoke and pilot. Higher values multiply CPU and memory; use a new RUN_ID/repilot.
ALIGN_PARALLEL=1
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
# Free filesystem threshold is NOT your quota; separately check hyakstorage.
MIN_FREE_GIB=300
