#!/usr/bin/env bash
# 01.0 | Fetch only manifest-defined FASTQs and published checksums.
source "$(dirname "${BASH_SOURCE[0]}")/00.1-common.sh"
start 01.0-sequence_pull
require_tool curl; require_tool md5sum; require_tool gzip
load_samples; space_check "$RAW_DIR"
lock_settings "$RAW_QC" "source=$RAW_URL" "manifest=$(file_sha "$MANIFEST")"
rm -f "$RAW_QC/download.PASS"
CHECKS="$RAW_QC/raw_checksums.tsv"
printf 'sample_id\tread\tfile\tpublished_md5\tobserved_md5\tstatus\n' > "$CHECKS"
for s in "${SAMPLES[@]}"; do
    for read in 1 2; do
        name="${s}_${read}.fastq.gz"; f="$RAW_DIR/$name"
        if [[ ! -s "$f.md5sum" ]]; then
            curl --fail --location --retry 3 --output "$f.md5sum.part" "$RAW_URL/$name.md5sum"
            mv "$f.md5sum.part" "$f.md5sum"
        fi
        expected="$(awk 'NR==1{print tolower($1)}' "$f.md5sum")"
        [[ "$expected" =~ ^[a-f0-9]{32}$ ]] || die "Invalid published checksum: $name"
        if [[ ! -s "$f" ]]; then
            curl --fail --location --retry 3 --continue-at - --output "$f.part" "$RAW_URL/$name"
            actual="$(md5sum "$f.part" | awk '{print $1}')"
            [[ "$actual" == "$expected" ]] || die "Incomplete/mismatched download: $f.part (inspect before retry)"
            gzip -t "$f.part"; mv "$f.part" "$f"
        fi
        actual="$(md5sum "$f" | awk '{print $1}')"
        [[ "$actual" == "$expected" ]] || die "Checksum mismatch: $f (preserved; investigate)"
        gzip -t "$f"
        printf '%s\t%s\t%s\t%s\t%s\tPASS\n' "$s" "$read" "$name" "$expected" "$actual" >> "$CHECKS"
    done
done
date > "$RAW_QC/download.PASS"
note "PASS: all 48 raw reads compared to published checksums."
