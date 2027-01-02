#!/usr/bin/env bash
# 01.2 | Fetch the pinned NCBI archive; keep annotation separate from index folder.
source "$(dirname "${BASH_SOURCE[0]}")/00.1-common.sh"
require_compute; start 01.2-reference_pull
mkdir -p "$REF_QC"
require_tool curl; require_tool unzip; space_check "$REF_DIR"
url="https://api.ncbi.nlm.nih.gov/datasets/v2/genome/accession/$ASSEMBLY/download?include_annotation_type=GENOME_FASTA&include_annotation_type=GENOME_GFF&include_annotation_type=RNA_FASTA&include_annotation_type=CDS_FASTA&include_annotation_type=PROT_FASTA&include_annotation_type=SEQUENCE_REPORT&hydrated=FULLY_HYDRATED"
zip="$REF_DIR/ref.zip"
if [[ ! -s "$zip" ]]; then
    curl --fail --location --retry 3 --output "$zip.part" "$url"
    unzip -tq "$zip.part"; mv "$zip.part" "$zip"
fi
unzip -tq "$zip"
mkdir -p "$REF_DIR/unpacked" "$GENOME_DIR"
unzip -oq "$zip" -d "$REF_DIR/unpacked"
src="$REF_DIR/unpacked/ncbi_dataset/data/$ASSEMBLY"
# Select the full genomic FASTA using the assembly accession.
# This excludes the coding-sequence FASTA.
fasta="$(one_file "$src/${ASSEMBLY}_"*_genomic.fna)"
require_file "$src/sequence_report.jsonl"
require_file "$src/genomic.gff"
if [[ -e "$GENOME_FASTA" ]]; then
    cmp -s "$fasta" "$GENOME_FASTA" || die "Existing index FASTA differs from downloaded file"
else
    cp "$fasta" "$GENOME_FASTA"
fi
sha256sum "$zip" "$GENOME_FASTA" "$src/sequence_report.jsonl" "$src/genomic.gff" > "$REF_QC/reference_sha256.txt"
note "Reference archive downloaded; run verification next."
