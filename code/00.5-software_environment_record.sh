{
  echo "Mytilus WGBS Software Environment"
  echo "Date: $(date)"
  echo "Host: $(hostname)"
  echo "Environment: $CONDA_PREFIX"
  echo "========================================"

  for tool in fastqc multiqc fastp bismark bowtie2 samtools python3
  do
    echo
    echo "=== $tool ==="
    echo "Path: $(command -v "$tool")"
    "$tool" --version
  done

} > environments/mytilus_wgbs_tool_versions.txt 2>&1