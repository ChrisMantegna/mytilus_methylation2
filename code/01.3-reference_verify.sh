#!/usr/bin/env bash
# 01.3 | Verify FASTA identity, sequence count, bases and complete NCBI dictionary.
source "$(dirname "${BASH_SOURCE[0]}")/00.1-common.sh"
require_compute; start 01.3-reference_verify
require_tool python3; require_file "$GENOME_FASTA"
REPORT="$REF_DIR/unpacked/ncbi_dataset/data/$ASSEMBLY/sequence_report.jsonl"
require_file "$REPORT"; mkdir -p "$REF_QC"
rm -f "$REF_QC/reference.PASS"
[[ "$(file_sha "$GENOME_FASTA")" == "$EXPECTED_SHA256" ]] || die "Historical FASTA SHA-256 differs. Investigate exact assembly/format before changing expected checksum."
# Python standard library is used solely for safe JSON parsing and dictionary comparison.
python3 - "$GENOME_FASTA" "$REPORT" "$REF_QC" "$EXPECTED_SEQUENCES" "$EXPECTED_BASES" <<'PY'
import sys, json, pathlib
fasta, report, out, n, bases = sys.argv[1:]
records = {}
name = None
with open(fasta) as fh:
    for line in fh:
        if line.startswith(">"):
            name = line[1:].split()[0]
            if name in records:
                sys.exit("Duplicate FASTA identifier: " + name)
            records[name] = 0
        else:
            if name is None:
                sys.exit("Invalid FASTA")
            records[name] += len("".join(line.split()))
ncbi = {}
with open(report) as fh:
    for line in fh:
        if not line.strip():
            continue
        row = json.loads(line)
        key = row["refseqAccession"]
        if key in ncbi:
            sys.exit("Duplicate report identifier: " + key)
        ncbi[key] = int(row["length"])
with open(pathlib.Path(out)/"reference_sequence_dictionary.tsv", "w") as fh:
    fh.write("sequence_id\tlength\n")
    for key, size in sorted(records.items()):
        fh.write(f"{key}\t{size}\n")
print("Sequences:", len(records), "Bases:", sum(records.values()))
if records != ncbi or len(records) != int(n) or sum(records.values()) != int(bases) or min(records.values()) < 1:
    sys.exit("FASTA/assembly report mismatch; investigate before alignment")
PY
file_sha "$GENOME_FASTA" > "$REF_QC/reference.PASS"
note "PASS: reference identity and dictionary."
