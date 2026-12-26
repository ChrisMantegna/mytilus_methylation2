#!/usr/bin/env bash
# Standalone: does not need the other scripts, even before cloning.
set -euo pipefail
URL="${REMOTE_URL:-https://github.com/ChrisMantegna/mytilus_methylation2.git}"
ACTION="${1:-capacity}"
case "$ACTION" in
    capacity)
        TARGET="${2:-$PWD}"
        echo "=== Raven capacity ==="; date; hostname
        df -h "$TARGET"; df -ih "$TARGET"
        command -v free >/dev/null && free -h || true
        command -v nproc >/dev/null && nproc || true
        command -v uptime >/dev/null && uptime || true
        command -v quota >/dev/null && quota -s || true
        echo "=== Top current CPU users (snapshot; no processes changed) ==="
        ps -eo user,pid,%cpu,%mem,comm --sort=-%cpu | sed -n '1,16p'
        echo "=== Tools on PATH ==="
        for t in git curl fastqc multiqc fastp bismark bismark_genome_preparation bowtie2 bowtie2-inspect deduplicate_bismark bismark_methylation_extractor samtools Rscript rsync; do
            printf '%-32s ' "$t"; command -v "$t" || echo "not found"
        done
        ;;
    clone)
        TARGET="${2:-mytilus_methylation2}"
        [[ ! -e "$TARGET" ]] || { echo "Target already exists; use status inside it instead." >&2; exit 1; }
        git clone "$URL" "$TARGET"
        ;;
    status|pull|commit|push)
        ROOT="$(git rev-parse --show-toplevel)"
        cd "$ROOT"
        ORIGIN="$(git remote get-url origin)"
        case "$ORIGIN" in
            "$URL"|git@github.com:ChrisMantegna/mytilus_methylation2.git|https://github.com/ChrisMantegna/mytilus_methylation2) ;;
            *) echo "Unexpected origin: $ORIGIN. Stop and verify." >&2; exit 1;;
        esac
        BRANCH="$(git symbolic-ref --short HEAD)" || { echo "Detached HEAD; stop."; exit 1; }
        case "$ACTION" in
            status) git status --short --branch; git remote -v; git log -5 --oneline || true;;
            pull) [[ -z "$(git status --porcelain)" ]] || { echo "Working tree not clean. Commit/stash manually first."; exit 1; }
                  git pull --ff-only origin "$BRANCH";;
            commit)
                [[ "$#" -ge 3 ]] || { echo 'Usage: commit "message" path [path...]'; exit 1; }
                MESSAGE="$2"; shift 2
                # Stage individually named code/documentation paths only. No git add -A.
                git diff --cached --quiet || { echo "Existing staged files; inspect/unstage first."; exit 1; }
                for f in "$@"; do
                    case "$f" in
                        code/*.sh|code/*.R|code/*.Rmd|tests/*.sh|README.md|.gitignore|metadata/*.example.tsv|metadata/decisions.tsv|metadata/README.md) ;;
                        *) echo "Path not in allowlist: $f"; exit 1;;
                    esac
                    [[ -f "$f" && ! -L "$f" ]] || { echo "Not a regular file: $f"; exit 1; }
                    [[ "$f" != *.local.sh && "$f" != */../* && "$f" != /* && "$f" != */./* ]] || exit 1
                    [[ "$(wc -c < "$f")" -lt 5000000 ]] || { echo "File too large: $f"; exit 1; }
                done
                git add -- "$@"; git diff --cached --stat; git commit -m "$MESSAGE"
                ;;
            push) git push -u origin "$BRANCH";;
        esac;;
    *) echo "Usage: $0 capacity [filesystem path] | clone [target] | status | pull | commit MESSAGE FILE... | push"; exit 2;;
esac
