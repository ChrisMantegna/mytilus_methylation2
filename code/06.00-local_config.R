# 06.00 | Local Mac configuration
# Run the notebooks from repo root (or code/). Edit only this file for paths.
# Use the same RUN_ID and pinned assembly from Raven.
run_id <- "raven_rebuild_01"
assembly <- "GCF_036588685.1"
external_drive <- "/Volumes/LabData"
# This is the folder containing the transferred output directory, not the repo.
backup_dir <- file.path(external_drive, "Gannet_Backup", "mytilus_methylation2")
output_dir <- file.path(backup_dir, "output")
handoff_dir <- file.path(output_dir, "handoff", run_id)
analysis_dir <- file.path(external_drive, "mytilus_methylation_analysis", run_id)
inventory_dir <- file.path(analysis_dir, "01_file_inventory")
object_dir <- file.path(analysis_dir, "02_methylkit_objects")
qc_dir <- file.path(analysis_dir, "03_quality_control")
logs_dir <- file.path(analysis_dir, "logs")
# Check the external volume is really mounted (not a regular local directory).
mounts <- system2("/sbin/mount", stdout = TRUE)
stopifnot(any(grepl(paste0(" on ", external_drive, " ("), mounts, fixed = TRUE)))
stopifnot(file.exists(file.path(handoff_dir, "PASS")))
for (folder in c(inventory_dir, object_dir, qc_dir, logs_dir)) {
  dir.create(folder, recursive = TRUE, showWarnings = FALSE)
}
# Set R's TMPDIR before launching R/RStudio if you want its tempdir on LabData.
