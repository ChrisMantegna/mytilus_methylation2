#!/bin/bash
# Run on your Mac, NOT Klone. Uses the authoritative manifest copied from your repo.
# Usage: bash transfer_from_labdata.sh MANIFEST /Volumes/LabData/.../raw UWNetID@klone.hyak.uw.edu:/gscratch/.../mytilus_methylation2/data/raw/ [69M|all]
set -euo pipefail
[[ $# -ge 3 ]] || { echo "Usage: $0 MANIFEST LABDATA_RAW_DIR REMOTE_RAW_DIR [sample|all]"; exit 2; }
manifest="$1"; src="${2%/}"; dest="$3"; selection="${4:-all}"
[[ "$src" == /Volumes/LabData/* && -d "$src" ]] || { echo "Choose the exact existing raw FASTQ folder on LabData (not LabData2)."; exit 1; }
[[ "$dest" =~ @klone\.hyak\.uw\.edu:/gscratch/ && "$dest" == */data/raw/ ]] || { echo "Use confirmed Klone remote raw directory with trailing /data/raw/"; exit 1; }
list="$(mktemp)"; trap 'rm -f "$list" "$list.md5"' EXIT
awk -F '\t' -v sel="$selection" 'NR==1 {if($1!="sample_id")exit 2;next} {if($1!~/^[A-Za-z0-9_-]+$/||seen[$1]++)exit 2;n++; if(sel=="all"||$1==sel){print $1 "_1.fastq.gz";print $1 "_2.fastq.gz";found++}} END{if(n!=24||!found)exit 2}' "$manifest" > "$list"
while IFS= read -r f; do [[ -s "$src/$f" ]] || { echo "Missing $src/$f"; exit 1; }; done < "$list"
echo "Transferring $(wc -l < "$list") FASTQ files; destination: $dest"
# Also copy any original publisher sidecars already present, not regenerated MD5 files.
while IFS= read -r f; do
    if [[ -s "$src/$f.md5sum" ]]; then printf '%s\n' "$f.md5sum"; fi
done < "$list" > "$list.md5"
cat "$list.md5" >> "$list"
rm -f "$list.md5"
# No --delete and no compression on already-gzipped files. --partial permits resumption.
rsync -avh --partial --progress --files-from="$list" "$src/" "$dest"
echo "Transfer complete. Klone raw stage independently fetches published MD5s and validates files."
