# Mytilus WGBS: Klone migration and staged restart

This is a standalone replacement **workflow bundle**, not a patch applied to your GitHub repo or Klone account. Preserve your Raven scripts as historical records. The new workflow reuses reference and validation logic from your supplied scripts, moves expensive steps into Slurm, and adds deduplication and extraction. The sample manifest is deliberately NOT populated with inferred sample assignments.

## 0. First session on Klone: account, storage, node navigation

From your Mac terminal:
```bash
ssh YOUR_NETID@klone.hyak.uw.edu
```
On the login node:
```bash
hostname
echo "$USER"
pwd
hyakalloc
hyakstorage
sinfo -o "%P %a %l %D %c %m"
```
Record your actual account and priority CPU partition (the original examples say `srlab` and `compute`, but your membership/available partition must be checked). For example, **only if confirmed**:
```bash
srun -A srlab -p compute --ntasks=1 --cpus-per-task=2 --mem=8G --time=00:30:00 --pty bash
hostname
echo "$SLURM_JOB_ID"
command -v apptainer
apptainer --version
exit
hostname
```
The login node is for editing, transfer and submission. The prompt changes to a compute node (e.g., n####); `exit` releases the interactive allocation and returns to login. If no priority partition is available, use an account + checkpoint partition shown by hyakalloc for the small tests. Do not run FastQC, build containers, compress large files, index, align or extract on login.

Klone shared filesystems are visible from both node types; there is no separate data transfer between login and compute. Prefer confirmed lab storage under /gscratch/<account>/<netid> for this project. Scrubbed (/gscratch/scrubbed/<netid>) has a 21-day access-based purge, 5 TB individual limit subject to shared capacity, and no backup. Never use it as your only copy; never circumvent the purge. Klone has no automatic backup. Home is appropriate for code and metadata, not WGBS FASTQs/BAMs. Check storage quota separately from filesystem free space (`hyakstorage` versus `df -h`).

## 1. Install the code bundle; keep existing repository intact

Unzip this package on your Mac. Transfer the **directory** (no data yet) to your Klone home:
```bash
rsync -avh klone_wgbs/ YOUR_NETID@klone.hyak.uw.edu:~/klone_wgbs/
```
On Klone login:
```bash
cd ~/klone_wgbs
cp code/00.0-settings.local.example.sh code/00.0-settings.local.sh
nano code/00.0-settings.local.sh
```
Set WORK_ROOT, SLURM_ACCOUNT, SLURM_PARTITION; use your actual NetID and verified storage entitlement. Example (not confirmed):
```bash
WORK_ROOT=/gscratch/srlab/YOUR_NETID/mytilus_methylation2
SLURM_ACCOUNT=srlab
SLURM_PARTITION=compute
RUN_ID=klone_rebuild_01
```
Do not use the Raven paths, your advisor's username, or a Mac path in Klone settings. No tokens/passwords. Do not edit an active run's settings while jobs are queued/running. For parameter changes after a completed stage, use a new RUN_ID or, for the shared reference/container, an explicitly new WORK_ROOT.

```bash
bash code/00.3-project_setup.sh
```
Copy your **confirmed** sample_manifest.tsv from the previous project/backup into ~/klone_wgbs/metadata/ (use scp/rsync from Mac). Required columns exactly:
`sample_id, sample_code, site_name, pah_group, treatment, replicate_within_site` (tab-delimited, header). Exactly 24 unique IDs, 6 sites, 4 distinct replicates/site, 3 high + 3 low sites, 12 libraries/group, treatment 1=high / 0=low. Keep the original order. The header-only example is not runnable. Use your verified current manifest, not old inferred group assignments; 69M and 272M must be in it unless you change pilot IDs. On login, lightweight manifest check:
```bash
bash -c 'source code/00.1-common.sh; load_samples; printf "%s\n" "${SAMPLES[@]}"'
awk -F '\t' 'NR>1 {print NR-2, $1, $3, $4}' metadata/sample_manifest.tsv
```
The index printed by awk is the zero-based Slurm array task ID. Keep this mapping stable.

### Directory map
```text
~/klone_wgbs/                 code, Slurm, container recipe, manifest, decisions
  code/                       local settings and stage scripts
  slurm/                      job wrappers
  containers/wgbs.def         recipe for read-only SIF
  metadata/
<WORK_ROOT>/
  data/raw/                   transferred original 48 FASTQs + optional original MD5 sidecars
  data/ref/GCF_036588685.1/    NCBI archive, annotations, genome FASTA, CT and GA index
  reference_qc/               FASTA and index audit
  containers/                 SIF, SHA-256, exact resolved Conda package list
  slurm_logs/                 stage/job/array-specific logs
  runs/klone_rebuild_01/
    smoke/                    isolated 10k-pair experiment (NOT biological results)
    full/
      raw_qc/ trimmed/ trimmed_qc/ pilot/ aligned/ deduplicated/ mbias/ methylation/
      environment/ handoff/ logs/ tmp/
```

## 2. Build and test your container

Using Klone login, submit a build, not an interactive heavy workload:
```bash
./submit.sh build
squeue -u "$USER"
# after successful completion:
./submit.sh environment
```
The definition uses a Miniforge base with Bioconda/conda-forge packages, deliberately pins the **legacy Perl Bismark 0.25.1** to retain your provided CLI and output conventions, and constrains Bowtie2, SAMtools, fastp, FastQC, MultiQC and Python. Exact resolved packages and image SHA are recorded. These are proposed compatible versions, not verified Raven versions; if you find the old recorded versions we can match them before build. Do not overwrite an image used by a run. Build in node-local /tmp (per UW example); insufficient /tmp, network restrictions, package solver failure, or unsupported unprivileged build require adjustment before running anything. The image is not bundled because it must be built in the cluster environment. No separate Mac ARM Conda environment is reused.

If desired, test interactively **after** obtaining an allocation:
```bash
cd ~/klone_wgbs
source code/00.0-config.sh
apptainer exec --cleanenv --bind "$WORK_ROOT:$WORK_ROOT" "$CONTAINER" bismark --version
apptainer exec --cleanenv "$CONTAINER" fastp --version
exit
```
For all other stages, use submit.sh on login. Check environment/tool_versions.txt after the environment job.

## 3. Transfer original reads from LabData, not LabData2

On your Mac, identify the exact directory with the original files named `69M_1.fastq.gz`, `69M_2.fastq.gz`, etc. (Do **not** transfer lane chunks or trimmed files.) Example; replace the path:
```bash
find /Volumes/LabData -name '69M_1.fastq.gz' -print
```
Use your local copy of the exact same 24-row manifest sent to Klone. First transfer only the raw pair for 69M, for the smoke test:
```bash
bash klone_wgbs/code/transfer_from_labdata.sh \
  /path/to/sample_manifest.tsv \
  "/Volumes/LabData/PATH/TO/RAW" \
  YOUR_NETID@klone.hyak.uw.edu:/gscratch/srlab/YOUR_NETID/mytilus_methylation2/data/raw/ \
  69M
```
Replace the remote path with your confirmed WORK_ROOT + /data/raw/. For all samples repeat with `all` instead of `69M`; rsync resumes partial transfers and skips matching files without deleting anything. The helper sends only manifest-listed read files and copies existing .md5sum sidecars when present. Use only original publisher checksum sidecars; never generate a new MD5 and call it the expected checksum. The raw QC stage verifies against published MD5s from Nightingales if reachable, or original sidecars from LabData if not. It fails if both are unavailable or if checksums conflict; preserve the questionable input for investigation. It also checks gzip integrity. Do not replace validated raw files while a run is in progress.

## 4. NCBI reference and bisulfite index

After environment verification, on login submit and wait for successful completion of each:
```bash
./submit.sh reference
./submit.sh index
```
The reference comes **directly from NCBI Datasets** using the original pinned assembly GCF_036588685.1. Archive includes genome, GFF and sequence report; only the genomic FASTA goes into genome/ with CT/GA index directories. The original exact SHA-256, 541-sequence and 1,298,590,643-base expectations and full NCBI ID/length concordance are retained. A hash mismatch stops execution (investigate format/version, do not casually replace). Bowtie2 index verification inspects names after normalizing only Bismark conversion suffixes, checks all six CT and six GA components and both dictionaries. Index is built once; don't run concurrent reference/index jobs. To verify an existing index without rebuilding:
```bash
./submit.sh index --verify-only
```
The original index prep uses 4 threads **per conversion**; requested 12 CPUs/64G. A priority CPU partition is recommended. Do not make assumptions about current account/partition walltime.

## 5. Small end-to-end test

When pilot sample raw pair is transferred, reference/index PASS exists, and the container works:
```bash
./submit.sh smoke
```
Smoke mode validates the **complete transferred pair's** original MD5 and gzip; reads only the first 10,000 synchronized pairs into a separate smoke directory; FastQC + MultiQC; fastp and trimmed FastQC + MultiQC; Bismark; BAM quickcheck and adjacent primary R1/R2 test; paired deduplication; initial M-bias; extraction with provisional zero additional exclusions; CpG coverage validation; final MultiQC. It uses score L,0,-0.6 and the configured candidate direction, defaults 20 bp front/tail and 500 max insert, and overrides approvals only in smoke mode. It cannot write full-run locations. The smoke is plumbing, not evidence to accept final trimming, alignment, conversion efficiency or extraction parameters. Its low read count makes methylation/duplication estimates noisy.

Inspect `runs/$RUN_ID/smoke/` and the corresponding Slurm log before continuing. Confirm alignment report, deduplicated BAM, M-bias text, splitting report, coverage (six columns: chromosome start end percent methylated methylated-count unmethylated-count, 1-based), extraction report and MultiQC. If no mapped pairs, test a larger subset after diagnosing direction/index etc.; don't claim failure means no biological methylation.

## 6. Production in gates (submit after prior jobs succeed)

For each line, wait for the preceding stage; `squeue` and `sacct` are described below. Single-stage summary jobs check all samples' PASS markers before combining QC. Dependencies are possible using `DEPENDENCY=afterok:<jobid> ./submit.sh stage` but the review gates should stay manual. Per-library arrays default to 0–23 with at most 2 tasks running simultaneously (24 paired libraries, not 48 independent reads). Pilot array is 0–5 (two samples x three scores). A single index or range override is allowed, e.g. `./submit.sh align 0`. Re-issue array only once old jobs have finished. Avoid duplicate concurrent tasks for the same stage/sample.

### A — Raw verification + QC
Transfer all reads from LabData (step 3, all). Then:
```bash
./submit.sh raw
./submit.sh raw-summary
```
Inspect raw_qc/multiqc/multiqc_report.html and raw_checksums.tsv (48 records). Review mate-specific quality, base composition (WGBS is asymmetric; do not grade solely by standard FASTQC per-base composition), adapter sequence, read length, duplication and anomalous samples. Verify the library kit and actual reported construction before claiming non-directional. Record rationale and reports in metadata/decisions.tsv. Candidate trim is 20 bases on both ends of both mates, fastp adapter detection enabled (as in your current script), and other fastp defaults. Approve only after reviewing raw data; set TRIM_APPROVED=YES in local settings. If approval was premature, stop before trim.
### B — Trim + QC
```bash
./submit.sh trim
./submit.sh trim-qc
./submit.sh trim-summary
```
Review trimmed_qc/multiqc/multiqc_report.html, fastp HTML/JSON, length distribution, paired retention, adapter and quality changes. Set DIRECTION_APPROVED=YES only once library prep supports that choice. Non_directional, directional or pbat are supported; the earlier project treated non-directional as candidate, not confirmed. Score and max insert are independent decisions.
### C — Alignment pilot
```bash
./submit.sh pilot
./submit.sh pilot-summary
```
Each pilot alignment uses up to 1 million **trimmed** read pairs (first pairs, not random sampling) from 69M and 272M, for 3 scores L,0,-0.6 / -0.8 / -1.0; these are six independent tasks. Verify actual pairs processed; compare mapping efficiency, unique hits, CpG/CHG/CHH metrics, strand distribution, mapping consistency and pair checks, not maximum mapping alone. Pilot metrics TSV plus reports reside in pilot/. Check whether samples are representative of high/low and QC variation. Record score choice in SCORE_MIN, then ALIGN_APPROVED=YES. Increasing ALIGN_PARALLEL after the pilot changes concurrency/output order; use a fresh run/pilot if doing so. Bismark -X 500 is preserved; if insert size or direction is uncertain, separate planned sensitivity tests are preferable to arbitrarily changing them. No conversion-control inference from CHH alone.

### D — one full library, then full alignments and deduplication
Use `awk -F '\t' 'NR>1 && $1=="69M" {print NR-2}' metadata/sample_manifest.tsv` to obtain ARRAY_INDEX. Set INDEX to the actual number, not necessarily 0:
```bash
INDEX=0   # replace with verified 69M array index
./submit.sh align "$INDEX"
./submit.sh dedup "$INDEX"
./submit.sh mbias "$INDEX"
```
After each job completes, inspect logs, BAM checks, report, duplicate rate, M-bias and Slurm accounting. There is no automatic coordinate sorting; deduplicate_bismark expects adjacent paired records. If paired adjacency fails, stop and diagnose; do not blindly sort coordinate-wise. Keep raw and dedup BAMs separate. Test results must use the chosen settings; these jobs are reusable if PASS and expected artifact exist. Then submit the full arrays:
```bash
./submit.sh align
./submit.sh align-summary
./submit.sh dedup
./submit.sh mbias
./submit.sh mbias-summary
```
Review the alignment MultiQC and M-bias MultiQC; examine all per-sample M-bias plots/tables, dedup report and flagstats. M-bias is computed on deduplicated paired BAM, no overlap, no additional end exclusions; assess R1 and R2 separately and choose coherent trimming based on CpG profiles, contexts and depth. Set IGNORE_R1, IGNORE_R2, IGNORE_3PRIME_R1, IGNORE_3PRIME_R2 if necessary. These are *in addition* to fastp trimming. Set EXTRACT_APPROVED=YES only after reviewing. Record choices before submitting. 
### E — Final extraction
```bash
./submit.sh extract "$INDEX"
# inspect the first full sample and resource use, then:
./submit.sh extract
./submit.sh extract-summary
```
Extractor explicitly prevents double counting overlapping mates, writes compressed comprehensive per-context calls, sorted CpG bedGraph and 1-based Bismark coverage with counts and coverage cutoff 1. CHG/CHH are retained as diagnostics; later methylKit/DSS filters remain downstream, not applied prematurely. By default **no genome-wide cytosine report** (huge for 1.3 Gb genome); if scientifically required, choose CYTOSINE_REPORT=YES before final extraction, allocate space. Coverage rows are checked for six columns, same 1-based start/end, percent/count consistency, valid reference coordinates, positive count and SHA256. Final extraction MultiQC includes alignment, dedup, extraction and M-bias reports. Handoff coverage_manifest.tsv links one canonical .bismark.cov.gz per sample and SHA256; sample_manifest.tsv is included. Do not feed the bedGraph or aligned BAM directly into the previous methylKit coverage import. Preserve strand-coordinate behavior when deciding how to destrand/merge CpGs in downstream analysis. Full PASS means technical completion, not scientific approval.

## 7. Slurm resource and troubleshooting guide

| Stage | CPUs | RAM | Time requested* | Array |
|---|---:|---:|---:|---|
| build | 4 | 24G | 2 h | no |
| environment | 2 | 8G | 20 min | no |
| reference | 2 | 8G | 2 h | no |
| index | 12 | 64G | 4 h | no |
| smoke | 8 | 48G | 2 h | no |
| raw | 4 | 12G | 4 h | 24 |
| trim | 6 | 16G | 4 h | 24 |
| trim-qc | 4 | 12G | 4 h | 24 |
| pilot | 8 | 48G | 2 h | 6 |
| align | 8 | 48G | 24 h | 24 |
| dedup | 4 | 48G | 8 h | 24 |
| mbias | 4 | 24G | 8 h | 24 |
| extract | 6 | 32G | 12 h | 24 |
| summaries | 2 | 12G | 2 h | no |

*Provisional requests, not runtimes measured on Klone. Bismark --parallel=1 is intentional: its additional instances multiply aligners, RAM and CPU; use sacct before tuning and scale CPU/memory accordingly. Extractor uses default single worker + gzip/sort and a 4G sort buffer. CPU and memory requests may need tuning after realistic full-library tests.

Checkpoint partition jobs can be preempted/requeued; CPU jobs exceeding ~4 hours can be requeued. These tools do not have internal fine-grained checkpoints. Scripts can restart completed samples, but an interrupted sample starts over (old partial folder preserved). submit.sh requires explicit ALLOW_CHECKPOINT_LONG=YES for index/full alignment/dedup/M-bias/extract on checkpoint; a long stage that cannot finish in an uninterrupted window should use a priority allocation. If no priority partition and full alignment never finishes, contact Hyak/your lab about access before considering per-library chunking with pair-safe merge and one library-wide dedup; do not deduplicate chunks independently. 
```bash
squeue -u "$USER"
sacct -j JOBID --format=JobID,JobName%24,State,ExitCode,Elapsed,AllocCPUS,ReqMem,MaxRSS
scontrol show job JOBID
tail -n 60 /gscratch/.../slurm_logs/align_JOBID_0.out
scancel JOBID  # only when you intend to cancel the job
```
Example override after measurement (doesn't change scientific options): `JOB_MEM=64G JOB_TIME=2-00:00:00 ./submit.sh align 0`. Check partition maximum. To explicitly choose single pilot checkpoint test: `ALLOW_CHECKPOINT_LONG=YES JOB_TIME=03:45:00 ./submit.sh align 0` only if appropriate; a killed long alignment will not resume at a read boundary. On failure inspect .out and stage log; do not create PASS markers by hand. If a file was lost or corrupted, use a new run or carefully diagnose retained files. Stage locks prevent silent reuse if settings, manifest, upstream settings or image identity differ. PASS-based reuse is a checkpoint, not protection against storage modifications or silent corruptions; keep validated outputs immutable. Never change code/settings during active jobs.

## 8. Back up and verify

On Mac, pull the small high-value artifacts at every gate to LabData (replace WORK_ROOT path and destination). Create the destination first. Do not use --delete.
```bash
mkdir -p /Volumes/LabData/mytilus_klone_backup/klone_rebuild_01
rsync -avh --partial YOUR_NETID@klone.hyak.uw.edu:/gscratch/srlab/YOUR_NETID/mytilus_methylation2/runs/klone_rebuild_01/full/handoff/ \
  /Volumes/LabData/mytilus_klone_backup/klone_rebuild_01/handoff/
```
Also copy coverage files (and per-sample checksums), QC reports, pilot reports, settings/decisions, Slurm logs, reference checksums/dictionary/annotations and container definition + explicit packages/SIF checksum. For large BAMs prioritize raw/dedup based on future reprocessing needs. Keep original raw data on LabData, and a separate durable copy; verify copied files against recorded checksums rather than trusting rsync alone. Absolute coverage paths in handoff manifest point to Klone and must be remapped when importing locally. Do not remove cluster files before verification and quota review; scrubbed deletion is automatic.

## Mapping from the previous scripts

| Previous | Replacement |
|---|---|
| 00.0 config / local settings | code/00.0-config.sh + example settings |
| 00.1 common | revised helpers in code/00.1-common.sh |
| 00.2 git_and_raven / 00.3 setup | manual Git/checkpoint guidance + 00.3-project_setup.sh |
| 00.5 environment | submit.sh environment |
| 01.0 sequence_pull | Mac transfer helper + raw stage published/original MD5 verification |
| 01.1 raw QC | raw and raw-summary |
| 01.2–01.3 reference | same pinned NCBI scripts via reference job |
| 02.0 simple_trim | trim array |
| 02.1 trimmed QC | trim-qc and trim-summary |
| 03.0 index | index job including verify-only |
| 03.1 pilot | pilot and pilot-summary |
| 03.2 my_env_bismark_only | align and align-summary |
| advisor's three .job scripts | build.job, run.job and submit.sh, stage-specific resources and arrays |
| new | dedup, mbias, mbias-summary, extract, extract-summary |

Corrected prior Bash comparisons like `[[ "$TRIM_APPROVED"=YES ]]` (single string test, not comparison) and contradictory direction gate from production/pilot. No direct shared executable paths, hard-coded advisor paths or 48-lane task assumptions. No automatic decisions about user account, sample assignments, trimming, direction, score or M-bias. 

## Validation and limitations

Local tests: `bash tests/test_local.sh` on Linux/Bash. All shipped Bash scripts syntax-checked; synthetic tests cover manifest design, settings locking, coverage rows, BAM adjacency helper (mock samtools), and FASTQ pair subsetting. No real Klone jobs have been submitted; no live access to your account, local disks, previous manifest, NCBI archive bytes or container solver in the test environment. The first container build and smoke test are required to confirm exact tool flags/output file naming, available compute resources, network access, storage and the real FASTA hash. Job requests are starting values; large genomes and libraries can need adjustments. 

## References

- Roberts Lab: https://robertslab.github.io/resources/klone_Node-Types/
- UW Hyak: https://hyak.uw.edu/docs/systems/klone/get-started/
- UW Hyak scheduling: https://hyak.uw.edu/docs/systems/klone/scheduling-jobs/
- UW Hyak allocations: https://hyak.uw.edu/docs/systems/klone/resource-monitoring/
- UW Hyak storage: https://hyak.uw.edu/docs/systems/klone/storage/
- UW Hyak shared data reminder: https://hyak.uw.edu/docs/systems/klone/data/
- UW Hyak container build: https://hyak.uw.edu/docs/tutorials/jupyter-notebooks/container/
- UW Hyak rsync: https://hyak.uw.edu/docs/guides/data-transfer/scp-rsync/
- Bismark legacy release: https://github.com/FelixKrueger/Bismark/releases/tag/v0.25.1
- Bismark methylation extraction: https://felixkrueger.github.io/Bismark/usage/methylation-extraction/
