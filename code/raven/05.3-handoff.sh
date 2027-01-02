#!/usr/bin/env bash
# 05.3 | Prepare a relative-path manifest and checksums for local methylKit.
# No data are transferred or deleted by this script.
source "$(dirname "${BASH_SOURCE[0]}")/00.1-common.sh"
start 05.3-handoff
load_samples; require_file "$METHYL_DIR/full/PASS"
mkdir -p "$HANDOFF_DIR"
rm -f "$HANDOFF_DIR/PASS"
printf 'sample_id\tcov_relative_path\tbytes\tsha256\n' > "$HANDOFF_DIR/coverage_manifest.tsv"
cd "$OUTPUT_DIR"
for s in "${SAMPLES[@]}"; do
    f="methylation_extraction/$RUN_ID/full/$s/$s.bismark.cov.gz"
    require_file "$f"; check_cov "$f"
    printf '%s\t%s\t%s\t%s\n' "$s" "$f" "$(stat -c %s "$f")" "$(file_sha "$f")" >> "$HANDOFF_DIR/coverage_manifest.tsv"
done
cp "$MANIFEST" "$HANDOFF_DIR/sample_manifest.tsv"
cp "$METADATA_DIR/decisions.tsv" "$HANDOFF_DIR/decisions.tsv"
cp "$METHYL_DIR/full/settings.txt" "$HANDOFF_DIR/extraction_settings.txt"
cp "$ALIGN_DIR/settings.txt" "$HANDOFF_DIR/alignment_settings.txt"
cp "$REF_QC/reference_sha256.txt" "$HANDOFF_DIR/reference_sha256.txt"
# Capture repository provenance without assuming all code has been committed.
git -C "$PROJECT_DIR" rev-parse HEAD > "$HANDOFF_DIR/git_commit.txt" || true
git -C "$PROJECT_DIR" status --short > "$HANDOFF_DIR/git_status.txt" || true
date > "$HANDOFF_DIR/PASS"
note "Handoff manifest ready: $HANDOFF_DIR. Transfer output/ and archive other data separately; verify local SHA-256."
