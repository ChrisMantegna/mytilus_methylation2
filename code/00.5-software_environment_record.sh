#!/bin/bash
source "$(dirname "${BASH_SOURCE[0]}")/00.1-common.sh"
require_compute; start 00.5-software_environment_record
mkdir -p "$RUN_ROOT/environment"
{
    echo "Container: $(container_id)"
    for t in fastqc fastp multiqc bismark bowtie2 samtools python3; do
        require_tool "$t"; printf '\n=== %s ===\n' "$t"; command -v "$t"; version "$t"
    done
    for t in bismark_genome_preparation bowtie2-inspect deduplicate_bismark bismark_methylation_extractor; do require_tool "$t"; command -v "$t"; done
    cat /opt/wgbs-conda-explicit.txt
} > "$RUN_ROOT/environment/tool_versions.txt"
date > "$RUN_ROOT/environment/PASS"
