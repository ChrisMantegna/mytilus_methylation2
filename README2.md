# Mytilus methylation 2 | Raven → LabData
Starter rebuild, 2026-12-26. Repository: https://github.com/ChrisMantegna/mytilus_methylation2.git

## Scope
A staged rebuild for 24 paired-end WGBS libraries, six sites, four mussels/site, three high-PAH and three low-PAH sites. It ends at the methylKit raw coverage-1 import on the Mac. It does not run on Raven, authenticate to GitHub, invent sample identities, select production biological parameters, or overwrite old analysis. The screenshot was unavailable; the tree follows the supplied old Bash paths and centralizes them in one config. The historical assembly GCF_036588685.1 expectations (541 sequences, 1,298,590,643 bases, SHA-256 in config) are taken from supplied scripts, not re-downloaded or independently verified here.

Extract to a temporary location, compare, and copy the reviewed files into the actual new repository. Do not unzip over existing scripts without comparison. Keep old scripts separately if desired. Do not run all stages back-to-back blindly.

## 0. Start on Raven

If you have already cloned the repository, go into it. Otherwise put the standalone Git/capacity script wherever convenient and use it to clone:

    bash /path/to/00.2-git_and_raven.sh capacity /path/to/raven/storage
    bash /path/to/00.2-git_and_raven.sh clone mytilus_methylation2
    cd mytilus_methylation2

After copying reviewed files into the repository, run from its root:

    bash code/00.2-git_and_raven.sh status
    bash code/00.2-git_and_raven.sh capacity "$PWD"
    cp code/00.0-settings.example.sh code/00.0-settings.local.sh
    nano code/00.0-settings.local.sh
    bash code/00.3-project_setup.sh

Edit the settings for actual tool executables, filesystem, resources and run ID. The capacity report shows host, free space/inodes at selected path, memory, CPU, load, quota if installed, busiest processes and executable availability. It is a snapshot, not a resource reservation. Confirm lab allocation and check every data/output/temp filesystem. Index threads are per conversion (4 × 2 = up to 8 indexing threads); Bismark alignment parallelism can also use multiple cores per instance. The 300 GiB minimum is a guardrail, not a storage estimate. For 48 large FASTQs, trimmed reads, alignment, dedup and extraction, substantially more space may be required. Measure representative pilot sizes, consider scratch, quota and active users. Use tmux or screen if installed and compliant with lab policy; run only one stage at a time per RUN_ID. Prepare the shared reference only once at a time.

### Git operations

    bash code/00.2-git_and_raven.sh status
    bash code/00.2-git_and_raven.sh pull
    bash code/00.2-git_and_raven.sh commit "Add rebuild configuration" code/00.0-config.sh .gitignore
    bash code/00.2-git_and_raven.sh push

The remote is prefilled. Git uses your existing approved credential or SSH setup; never put tokens in code or history. If using SSH, change origin to git@github.com:ChrisMantegna/mytilus_methylation2.git only after verifying authentication. Pull is fast-forward-only on a clean working tree; commit excludes pre-staged files, private settings, data and bulk outputs, and requires individually named paths. Push acts on current branch, never force-pushes. Check git ls-files and git status first: .gitignore does not untrack existing files. Address already-tracked data explicitly before pushing; never delete sole copies. Compare starter .gitignore to existing policy.

## 1. Authoritative sample manifest

    cp metadata/sample_manifest.example.tsv metadata/sample_manifest.tsv
    nano metadata/sample_manifest.tsv

Fill 24 real rows from the verified sample sheet, not inferred order. First column is EXACT raw filename prefix, e.g. 69M (if filenames are 69M_1.fastq.gz and 69M_2.fastq.gz), not EB60 unless that is the actual prefix. Other columns are sample code, site, high/low group, treatment (1=high), replicate 1–4. Bash checks unique IDs/codes, 6 sites with 4 replicates each, balanced and consistent treatment. Existing chemistry/phenotype metadata remains separate and unchanged. The manifest is ignored by Git by default; archive it with data.

## 2. Directory tree

    mytilus_methylation2/
      code/                             scripts, Rmd notebooks
      metadata/                         sample manifest, decision log
      data/
        raw/                            48 FASTQs, published MD5s
        ref/GCF_036588685.1/
          ref.zip
          unpacked/                     untouched NCBI package (GFF, sequence report)
          genome/                       genome.fa, CT/GA Bisulfite_Genome
        trimmed/
          fastp/<RUN_ID>/<sample>/       matched trimmed reads, HTML/JSON, PASS
          fastqc/<RUN_ID>/               trimmed FastQC ZIP/HTML
          multiqc/<RUN_ID>/              trimmed aggregate
      output/
        qc_reports/<RUN_ID>/             MD5 comparisons, raw QC
        reference_qc/GCF_036588685.1/    reference dictionary/reference SHA/index QC
        alignment_pilot/<RUN_ID>/        sample × score, report + BAM + metrics
        aligned_full/<RUN_ID>/           one folder per sample + reports
        deduplicated/<RUN_ID>/           one pair-ordered dedup BAM per sample
        methylation_extraction/<RUN_ID>/
          pilot/                       two libraries, no additional end exclusions
          full/                        24 standard cov files, M-bias, reports
          filtered_cov/                optional depth previews
        handoff/<RUN_ID>/               exact metadata, relative paths and hashes
      logs/<RUN_ID>/                    dated stage logs
      tmp/<RUN_ID>/                     temporary files
      tests/
      .gitignore
      README.md

RUN_ID isolates derived outputs; raw and verified reference inputs are shared and should be read-only after validation. If screenshot spellings differ, edit the config before first execution. If storing on separate filesystem, set DATA_DIR and OUTPUT_DIR in local settings. Adapt backup paths accordingly.

## 3. Execution order and review gates
Run scripts from project root. Do NOT submit the entire sequence at once.

| Stage | File | Decision and deliverables |
|---|---|---|
| 00 | Config/common/Git/setup/templates | Confirm paths, capacity, software, manifest. |
| 01.0 | 01.0-sequence_pull.sh | Only 48 manifest FASTQs and matching published MD5; gzip integrity. |
| 01.1 | 01.1-raw_qc.sh | FastQC/MultiQC; raw QC review before trim. |
| 01.2–01.3 | 01.2-reference_pull.sh; 01.3-reference_verify.sh | Pinned NCBI ZIP, GFF, FASTA, report; verify SHA, count, length and full dictionary. |
| 02.0 | 02.0-simple_trim.sh | Candidate 20bp front/tail both mates + adapter detection + fastp default filtering; record decision and approve. |
| 02.1 | 02.1-trimmed_qc.sh | FastQC and fastp MultiQC; review retained pairs, lengths, quality and adapters. |
| 03.0 | 03.0-bisulfite_index.sh | CT/GA Bowtie2 indexes; six index files each and normalized sequence identifiers. |
| 03.1 | 03.1-alignment_pilot.sh | Confirm library prep direction; two samples, three score candidates, first 1M pairs each. |
| 03.2 | 03.2-my_env_bismark_only.sh | Full paired alignment, only after pilot review/approval. |
| 04.1 | 04.1-full_deduplication_and_multiqc.sh | Exactly one pair-ordered dedup BAM per sample, duplication report. |
| 05.0 | 05.0-methylation_extraction_and_qc.sh pilot | M-bias/context QC on two full dedup libraries, no additional end exclusions. |
| 05.0 | 05.0-methylation_extraction_and_qc.sh full | Approve M-bias exclusions; all 24 unfiltered CpG coverage files and full QC. |
| 05.1 | 05.1-coverage_filter.sh 5 (also 3 or 10) | Optional independent threshold previews. |
| 05.3 | 05.3-handoff.sh | Validate all raw coverage, exact relative paths, SHA-256 + byte counts, decisions/settings and Git state. |
| 06.0/06.01 | Pilot/full methylKit Rmd | Mac-only; tabix-backed raw import and validation. |

Initial execution:

    bash code/01.0-sequence_pull.sh
    bash code/01.1-raw_qc.sh
    bash code/01.2-reference_pull.sh
    bash code/01.3-reference_verify.sh

STOP: inspect raw MultiQC for read length, adapters, quality, overrepresented sequences, mate symmetry and base composition. Bisulfite libraries can naturally have atypical GC/base composition. Inspect reference verification. Historical SHA is strict: stop if it differs, even if only header/wrapping changed; inspect source, dictionary and reason before updating. No TLS certificate bypass.

Record each decision in metadata/decisions.tsv and set appropriate *_APPROVED=YES in private settings only after review. Historical 20-bp trim, non-directional library direction, maximum insert 500, and score grid are candidates, not accepted experimental parameters. If QC indicates different trim, adjust before approval. Confirm the original library preparation report before selecting directional / non-directional / PBAT protocol. Review retained length and mate pairs after trimming.

    bash code/02.0-simple_trim.sh
    bash code/02.1-trimmed_qc.sh
    bash code/03.0-bisulfite_index.sh
    # Confirm library direction and set DIRECTION_APPROVED=YES before pilot.
    bash code/03.1-alignment_pilot.sh

Pilot candidates 69M and 272M are inherited; verify actual site/PAH representation in metadata. Score grid L,0,-0.6 / -0.8 / -1.0 compares unique mapped pairs, ambiguous/unmapped counts, context methylation and alignment quality. Lower stringency may increase both mapping and false matches. Do not select on mapping efficiency alone. First 1M pairs is diagnostic rather than a random subsample. Extend to other samples/random paired subsets before claiming parameter robustness. Review maximum insert setting. Same trimming, insert and direction must be used in production.

    # After updating SCORE_MIN and setting ALIGN_APPROVED=YES:
    bash code/03.2-my_env_bismark_only.sh
    bash code/04.1-full_deduplication_and_multiqc.sh
    bash code/05.0-methylation_extraction_and_qc.sh pilot
    # Inspect both mates, document M-bias choice and set EXTRACT_APPROVED=YES:
    bash code/05.0-methylation_extraction_and_qc.sh full
    # Optional previews:
    bash code/05.1-coverage_filter.sh 5
    bash code/05.1-coverage_filter.sh 10
    bash code/05.3-handoff.sh

M-bias exclusions apply to already-trimmed reads; don't automatically repeat 20 bp. CHH/CHG methylation is a useful conversion proxy but not a definitive conversion estimate without a control. Review pilot and all full M-bias/context reports; extend pilot if inconsistent. Standard CpG coverage is six columns, 1-based start=end; bedGraph start is zero-based. Overlapping mates are not double counted. All covered CpGs retained with cutoff 1. Optional genome-wide cytosine report is off by default to conserve space; decide if needed for strand/zero-coverage analysis. Coverage-5 and coverage-10 are optional derived previews, not separate extractions or primary methylKit input.

### Restart and provenance rules
- Dated logs; sample PASS only after output checks. Re-run same script with same settings to resume; incomplete sample folders renamed rather than overwritten. Existing PASS plus report/file presence and format checks allow skips; not all resume checks are full cryptographic checks. Handoff hashes are definitive for coverage-transfer comparison.
- Stage locks reject changed settings; new RUN_ID when changing analysis choices, rerun affected stages. Shared raw/reference files may be reused after validation. Do not manually replace completed-run inputs. Markers are not a substitute for biological review. Locks are not a complete reproducibility hash of all inputs and binaries.
- Use explicit manifest paths; no broad globs across BAMs or older outputs. Pair adjacency checked before dedup and extraction. Coordinate-sorted BAMs are not generated; if needed for viewing, derive and store separately, never as extraction input. If pair checks fail, stop and investigate.
- Confirm installed versions and --help on Raven. Existing classic Bismark executable names are used; options and output layout can differ across releases. Do not upgrade shared lab software unilaterally. Record versions and environment, inspect small pilot before reserving major resources. --buffer_size may matter to classic Perl Bismark but not modern implementations. Exact one-file guards deliberately stop on unexpected naming rather than selecting the first file.
- Copy private settings to archive (without secrets), commit scripts and document decisions, preserve stage outputs and logs.

## 4. Backup and local transfer
Confirm Gannet host/path and approved route first (mounted, SSH accessible or other storage service). No Gannet path assumed. Commands below are EDITABLE EXAMPLES, not runnable defaults. Confirm destination/quota.

If Gannet is a mounted filesystem, on Raven from repo root:

    rsync -avhn -- data/ /GANNET/PATH/mytilus_methylation2/data/
    rsync -avhn -- output/ /GANNET/PATH/mytilus_methylation2/output/
    rsync -avhn -- metadata/ /GANNET/PATH/mytilus_methylation2/metadata/
    rsync -avhn -- logs/ /GANNET/PATH/mytilus_methylation2/logs/
    rsync -avhn -- code/ /GANNET/PATH/mytilus_methylation2/code/

If SSH accessible, substitute USER@GANNET_HOST:/approved/path/.../. Adjust actual root paths if settings point elsewhere. Inspect dry run, remove only n, add --partial if supported; never use --delete or --remove-source-files. Include prior raw/reference and derived results, metadata, logs, scripts and decisions in archive. Generate/verify archive checksums as lab policy specifies; included handoff hashes coverage, not every bulk backup file.

On Mac, check true LabData mount and free space before writing:

    mount | grep -F ' on /Volumes/LabData ('
    df -h /Volumes/LabData

Example pulling from Raven (replace host/source path before running):

    mkdir -p /Volumes/LabData/Gannet_Backup/mytilus_methylation2
    rsync -avhn USER@RAVEN_HOST:/actual/repo/output/ /Volumes/LabData/Gannet_Backup/mytilus_methylation2/output/

Review dry-run, then remove n. Repeat for archive folders. If pulling from Gannet directly, substitute the approved host/path. Full archive may exceed local capacity. For immediate methylKit only, transfer output/handoff/<RUN_ID>/ and output/methylation_extraction/<RUN_ID>/full/ preserving relative paths, plus annotation/reference and provenance for later analysis. Keep local derived objects separately. Verify coverage hashes in R notebook. Do not delete Raven originals until Gannet and LabData copies are independently verified and lab policy permits removal.

## 5. Local methylKit starting point
Clone/pull reviewed code on Mac. Edit code/06.00-local_config.R for the mounted drive, archive root and matching RUN_ID. Set R temporary storage before launching R/RStudio:

    mkdir -p /Volumes/LabData/mytilus_methylation_analysis/temp
    export TMPDIR=/Volumes/LabData/mytilus_methylation_analysis/temp
    Rscript -e 'library(methylKit); sessionInfo()'

Confirm tempdir() in the actual R session. Run pilot notebook chunks in order, inspect pilot object, timing and database, then run full notebook. Both verify checksums and IDs, treatments, tabix paths; never overwrite pre-existing database directories. Future chemistry/phenotype join by sample_id to original authoritative metadata. Preserve site as a biological clustering unit (four mussels per site; six exposure sites). Coverage retention, coverage sensitivity, unite, site-aware differential analysis, annotation/interpretation are the next phase, not included here.

## 6. Conventions and validation
Every Bash step: header/purpose → shared config → checks → stage settings lock → process explicitly listed samples → validation/PASS → logs/report. Rmd: directories → packages → import/validation → parameters → processing/QC → export/reproducibility.

Run bash tests/smoke_test.sh. All Bash scripts syntax checked and helper logic tested with synthetic fixtures. Production bioinformatics tools and R/methylKit were unavailable in scratch. The real FASTQs, reference ZIP, GitHub authentication, Raven capacity and Gannet paths have not been accessed or tested. First run should validate installed versions and naming conventions.

Official Bismark documentation consulted:
- https://felixkrueger.github.io/Bismark/usage/methylation-extraction/
- https://felixkrueger.github.io/Bismark/options/alignment/
- https://felixkrueger.github.io/Bismark/usage/genome-preparation/
