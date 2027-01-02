#!/bin/bash
# Tests on a local Linux/Bash environment; no Klone account or biological reads required.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
for f in "$root"/submit.sh "$root"/code/*.sh "$root"/slurm/*.job; do bash -n "$f"; done
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/code" "$tmp/metadata" "$tmp/bin"
cp "$root/code/00.0-config.sh" "$root/code/00.1-common.sh" "$root/code/00.0-settings.local.example.sh" "$tmp/code/"
# Config validates paths, but helpers below only write to this isolated temp folder.
cp "$tmp/code/00.0-settings.local.example.sh" "$tmp/code/00.0-settings.local.sh"
sed -i 's|^WORK_ROOT=$|WORK_ROOT=/gscratch/test-fixture|' "$tmp/code/00.0-settings.local.sh"
source "$tmp/code/00.1-common.sh"
printf 'sample_id\tsample_code\tsite_name\tpah_group\ttreatment\treplicate_within_site\n' > "$MANIFEST"
for site in {1..6}; do
    group=high; trt=1; [[ $site -le 3 ]] || { group=low; trt=0; }
    for rep in {1..4}; do printf 'S%s%s\tC%s%s\tSite%s\t%s\t%s\t%s\n' "$site" "$rep" "$site" "$rep" "$site" "$group" "$trt" "$rep" >> "$MANIFEST"; done
done
load_samples; [[ "${#SAMPLES[@]}" == 24 && "${SAMPLES[0]}" == S11 && "${SAMPLES[23]}" == S64 ]]
cp "$MANIFEST" "$tmp/valid.tsv"; sed -i '$d' "$MANIFEST"
if (load_samples) 2>/dev/null; then echo "Invalid manifest accepted"; exit 1; fi
cp "$tmp/valid.tsv" "$MANIFEST"
lock_settings "$tmp/lock" "test=one"
lock_settings "$tmp/lock" "test=one"
if (lock_settings "$tmp/lock" "test=two") 2>/dev/null; then echo "Conflicting settings accepted"; exit 1; fi
printf 'chr1\t5\t5\t75\t3\t1\n' | gzip > "$tmp/pass.cov.gz"
printf 'chr1\t5\t6\t75\t3\t1\n' | gzip > "$tmp/fail.cov.gz"
check_cov "$tmp/pass.cov.gz"
if (check_cov "$tmp/fail.cov.gz") 2>/dev/null; then echo "Invalid coverage accepted"; exit 1; fi
cat > "$tmp/bin/samtools" <<'MOCK'
#!/bin/bash
case "$1" in quickcheck) exit 0;; view) cat "$2";; *) exit 1;; esac
MOCK
chmod +x "$tmp/bin/samtools"
SAMTOOLS_BIN="$tmp/bin/samtools"
printf 'pair1\t99\npair1\t147\npair2\t83\npair2\t163\n' > "$tmp/pass.bam"
printf 'pair1\t99\npair2\t147\n' > "$tmp/fail.bam"
check_pairs "$tmp/pass.bam"
if (check_pairs "$tmp/fail.bam") 2>/dev/null; then echo "Nonmatching pairs accepted"; exit 1; fi
printf '@test/1\nACGT\n+\nIIII\n' | gzip > "$tmp/r1.gz"
printf '@test/2\nACGT\n+\nIIII\n' | gzip > "$tmp/r2.gz"
python3 "$root/code/subset_pairs.py" "$tmp/r1.gz" "$tmp/r2.gz" "$tmp/o1.gz" "$tmp/o2.gz" 1
[[ "$(gzip -dc "$tmp/o1.gz" | wc -l)" -eq 4 ]]
if python3 "$root/code/subset_pairs.py" "$tmp/r1.gz" "$tmp/r2.gz" "$tmp/o1.gz" "$tmp/o2.gz" 2 2>/dev/null; then echo "Truncated FASTQ accepted"; exit 1; fi
printf 'PASS: syntax, manifest layout, settings locks, coverage shape, pair adjacency, synchronized FASTQ subset\n'
