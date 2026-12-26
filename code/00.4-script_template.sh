#!/usr/bin/env bash
# NN.N | Short title
# Purpose: explain why the step is performed and what it produces.
source "$(dirname "${BASH_SOURCE[0]}")/00.1-common.sh"
start NN.N-short_title
# 1. Directory assignments and parameters: from shared configuration.
# 2. Tools and prerequisites: require_tool, require_file, load_samples as needed.
# 3. Settings and validation: lock_settings; space_check for large outputs.
# 4. Processing: loop over explicit samples; validate results and preserve partials.
# 5. Export/QC: summary table, logs, PASS only after checks.
note "Template only: replace these comments with analysis steps."
