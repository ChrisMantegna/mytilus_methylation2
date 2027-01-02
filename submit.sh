#!/bin/bash
# Run from login node; submits to an account/partition you actually verified.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
source code/00.0-config.sh
: "${SLURM_ACCOUNT:?Set account after hyakalloc}"
: "${SLURM_PARTITION:?Set partition after hyakalloc}"
stage="${1:?Usage: ./submit.sh STAGE [ARRAY] [--verify-only for index]}"
array=""
job=slurm/run.job
opts=()
case "$stage" in
 build) job=slurm/build.job;;
 environment) opts=(--cpus-per-task=2 --mem=8G --time=00:20:00);;
 reference) opts=(--cpus-per-task=2 --mem=8G --time=02:00:00);;
 index) opts=(--cpus-per-task=12 --mem=64G --time=04:00:00);;
 smoke) opts=(--cpus-per-task=8 --mem=48G --time=02:00:00);;
 raw) opts=(--cpus-per-task=4 --mem=12G --time=04:00:00); array="${2:-0-23%2}";;
 trim) opts=(--cpus-per-task=6 --mem=16G --time=04:00:00); array="${2:-0-23%2}";;
 trim-qc) opts=(--cpus-per-task=4 --mem=12G --time=04:00:00); array="${2:-0-23%2}";;
 pilot) opts=(--cpus-per-task=8 --mem=48G --time=02:00:00); array="${2:-0-5%2}";;
 align) opts=(--cpus-per-task=8 --mem=48G --time=1-00:00:00); array="${2:-0-23%2}";;
 dedup) opts=(--cpus-per-task=4 --mem=48G --time=08:00:00); array="${2:-0-23%2}";;
 mbias) opts=(--cpus-per-task=4 --mem=24G --time=08:00:00); array="${2:-0-23%2}";;
 extract) opts=(--cpus-per-task=6 --mem=32G --time=12:00:00); array="${2:-0-23%2}";;
 raw-summary|trim-summary|pilot-summary|align-summary|mbias-summary|extract-summary)
     opts=(--cpus-per-task=2 --mem=12G --time=02:00:00);;
 *) echo "Unknown stage: $stage"; exit 2;;
esac
[[ -z "$array" ]] || opts+=("--array=$array")
if [[ "$stage" =~ ^(pilot|align|smoke)$ ]]; then
    [[ "$ALIGN_PARALLEL" =~ ^[1-9][0-9]*$ ]] || exit 2
    # Non-directional Bismark launches several processes per instance.
    opts+=("--cpus-per-task=$((8*ALIGN_PARALLEL))" "--mem=$((48*ALIGN_PARALLEL))G")
fi
# Pilot estimates may be overridden from login, after reviewing sacct and partition limits.
[[ -z "${JOB_TIME:-}" ]] || opts+=("--time=$JOB_TIME")
[[ -z "${JOB_MEM:-}" ]] || opts+=("--mem=$JOB_MEM")
[[ -z "${JOB_CPUS:-}" ]] || opts+=("--cpus-per-task=$JOB_CPUS")
[[ -z "${DEPENDENCY:-}" ]] || opts+=("--dependency=$DEPENDENCY")
mkdir -p "$WORK_ROOT/slurm_logs"
args=()
if [[ "$stage" == index && "${2:-}" == --verify-only ]]; then args+=(--verify-only); fi
# Long CPU stages on checkpoint can restart repeatedly; ask user to explicitly override.
if [[ "$SLURM_PARTITION" == ckpt* && "$stage" =~ ^(index|align|dedup|mbias|extract)$ && "${ALLOW_CHECKPOINT_LONG:-NO}" != YES ]]; then
    echo "Checkpoint jobs can be requeued before long stages finish. Prefer a priority partition."
    echo "If deliberately testing checkpoint, set ALLOW_CHECKPOINT_LONG=YES and appropriate JOB_TIME."
    exit 1
fi
if [[ "$job" == slurm/build.job ]]; then
    sbatch --account="$SLURM_ACCOUNT" --partition="$SLURM_PARTITION" --chdir="$PROJECT_DIR" \
      --output="$WORK_ROOT/slurm_logs/build_%j.out" "${opts[@]}" "$job" "$PROJECT_DIR"
else
    log="$WORK_ROOT/slurm_logs/${stage}_%j.out"
    [[ -z "$array" ]] || log="$WORK_ROOT/slurm_logs/${stage}_%A_%a.out"
    sbatch --account="$SLURM_ACCOUNT" --partition="$SLURM_PARTITION" --chdir="$PROJECT_DIR" \
      --job-name="wgbs-$stage" --output="$log" "${opts[@]}" "$job" "$PROJECT_DIR" "$stage" "${args[@]}"
fi
