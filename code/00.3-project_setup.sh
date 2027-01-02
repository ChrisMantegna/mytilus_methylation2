#!/bin/bash
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/00.0-config.sh"
umask 077
mkdir -p "$WORK_ROOT" "$RAW_DIR" "$GENOME_DIR" "$REF_QC" "$WORK_ROOT/containers" "$WORK_ROOT/slurm_logs" "$RUN_ROOT" "$PROJECT_DIR/metadata"
chmod 700 "$WORK_ROOT"
echo "Project code: $PROJECT_DIR"
echo "Working storage: $WORK_ROOT"
df -h "$WORK_ROOT"
hyakstorage || true
hyakalloc || true
