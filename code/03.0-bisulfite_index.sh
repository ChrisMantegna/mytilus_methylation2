#!/usr/bin/env bash
# 03.0 | Prepare Bismark indexes and compare CT/GA index names to FASTA.
source "$(dirname "${BASH_SOURCE[0]}")/00.1-common.sh"
require_compute; start 03.0-bisulfite_index
require_tool "$BISMARK_PREP_BIN"; require_tool "$BOWTIE2_BIN"; require_tool "$BOWTIE2_INSPECT_BIN"
require_file "$REF_QC/reference.PASS"
[[ "$(cat "$REF_QC/reference.PASS")" == "$(file_sha "$GENOME_FASTA")" ]] || die "Reference changed after verification"
space_check "$GENOME_DIR"
lock_settings "$REF_QC/index" "reference_sha=$(file_sha "$GENOME_FASTA")" "bowtie2=$(version "$BOWTIE2_BIN")" "container=$(container_id)"
if [[ "${1:-}" != "--verify-only" && ! -s "$REF_QC/index/PASS" ]]; then
    if [[ -d "$GENOME_DIR/Bisulfite_Genome" ]]; then
        mv "$GENOME_DIR/Bisulfite_Genome" "$GENOME_DIR/Bisulfite_Genome.incomplete.$(date +%s).$$"
    fi
    "$BISMARK_PREP_BIN" --bowtie2 --path_to_aligner "$(dirname "$(command -v "$BOWTIE2_BIN")")" --parallel "$INDEX_THREADS" "$GENOME_DIR"
fi
# Inspect all chromosome/scaffold IDs for each conversion; normalize only Bismark's conversion suffix.
cut -f1 "$REF_QC/reference_sequence_dictionary.tsv" | tail -n +2 | LC_ALL=C sort > "$REF_QC/index/expected_names.txt"
for pair in CT GA; do
    d="$GENOME_DIR/Bisulfite_Genome/${pair}_conversion"
    # Explicit index prefix for CT or GA conversion.
# Avoid matching reverse-index files.
prefix="$d/BS_${pair}"

# Verify whether a standard or large Bowtie2 index exists.
if [[ -s "$prefix.1.bt2" ]]; then
    extension="bt2"
elif [[ -s "$prefix.1.bt2l" ]]; then
    extension="bt2l"
else
    die "Bowtie2 index missing for $pair conversion"
fi
    "$BOWTIE2_INSPECT_BIN" -n "$prefix" | awk '{print $1}' | sed -E 's/_(CT|GA)_converted$//' | LC_ALL=C sort > "$REF_QC/index/${pair}_names.txt"
    diff -u "$REF_QC/index/expected_names.txt" "$REF_QC/index/${pair}_names.txt"
    # Verify all six index components exist and are nonempty.
    for suffix in 1 2 3 4 rev.1 rev.2; do
      require_file "$prefix.$suffix.$extension"
done
done
date > "$REF_QC/index/PASS"
note "PASS: both indexes complete and dictionary names concordant."
