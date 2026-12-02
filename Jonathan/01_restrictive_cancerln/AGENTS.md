

# Cancer Xenium Analysis — Codex Instructions

## Filesystem and environment

- This project runs on a shared university HPC cluster.
- Existing research code and data must never be modified.
- Write new scripts only to `code/codex/`.
- Write analysis outputs, logs, and temporary files only to `data/codex/`.
- You may read existing code and data elsewhere in the project.
- You may use existing Conda environments, but must never
  install, update, or remove packages from them. The cancerln Conda environment is the primary one intended for this project.
- Ask before creating a new environment or installing packages.
- Never bypass the Codex sandbox or request unrestricted access.

## Slurm compute execution

The designated Slurm allocation is named codex-cancerln.

All CPU- or memory-intensive computations must execute on a
Slurm compute node.

Use the following helper to execute commands:

/Genomics/pritykinlab/jonathan/cancer-xenium-analysis/code/safe_srun.sh

Example:

code/safe_srun.sh python3 -c 'print(2 + 2)'

This helper automatically:
- Finds the running codex-cancerln allocation.
- Requires exactly one matching allocation.
- Connects through Slurm.
- Launches a new cancerln-restricted Codex sandbox on
  the compute node.
- Executes the requested command inside that sandbox.

Rules:
- Always use safe_srun.sh for compute-node execution.
- Never execute raw srun commands that bypass the nested sandbox.
- Never perform intensive computation on the login node.
- Never modify existing research code, datasets, or Conda environments.
- Write new code only to code/codex/.
- Write results and temporary data only to data/codex/.
- Never request unrestricted permissions or bypass the sandbox.
- Do not create or cancel Slurm allocations without approval.
- If safe_srun.sh fails because of a Python/R error or other
  ordinary analysis error, investigate, fix, and retry.
- If safe_srun.sh fails because of Slurm connectivity,
  sandbox permissions, missing allocations, or other
  infrastructure/security issues, stop and report the error.

The current helper uses a one-CPU Slurm step.
Do not run parallel workloads requiring additional CPUs through it.
Ask before changing its resource configuration.



## Scanpy sparse analysis

- Use the existing cancerln Conda environment through safe_srun.sh.
- Keep Numba JIT enabled and limit numerical libraries to one thread.
- Keep all caches and temporary files under data/codex/.
- Load the full H5AD with sc.read_h5ad(); retain sparse CSR format.
- Avoid backed slicing with the current AnnData 0.12.6 / SciPy 1.17.1
  combination, which failed in testing.
- Working reference: code/codex/sparse_normalization_smoke_test.py.
- Full sparse normalization was verified with Scanpy 1.12;
  peak process memory was about 7.4 GiB.



  

## Experimental system and data overview
- Cells of the MC38 cancer cell line were put in mice and grown to be tumors. Tumors and tumor-draining lymph nodes were harvested after some time (need to check how long). Mice were also split into groups to receive a combined treatment of high fat diet + anti-PD1 (HFD_aPD1), regular diet + anti-PD1 (SFD_aPD1), high fat diet + isotype control (HFD_Isotype), or regular diet + isotype control (SFD_Isotype).
- Data have been generated in two batches. In batch 1 we have N=5 mice in each treatment group for a total of 20 mice. In batch 2, we have 5 HFD_Isotype mice, 5 HFD_aPD1 mice, 4 SFD_Isotype mice, and 4 SFD_aPD1 mice. Within each batch, each biological sample (mouse) is given a unique number. For instance, in batch 2 mouse number 10 happens to be in the HFD-Isotype group and thus has a condition-sample identified of HFD_Isotype_10. These condition-sample identifiers are called "condition_group_num" in metadata columns of various data objects generated from this data. Note that in batch 2, sample SFD_Isotype_2 is of low quality and should be excluded.

## Directory restrictions
- These are also explicitly stated in the config.toml file, but I'll reiterate them here.
- You are allowed to read anything in /Genomics/pritykinlab/jonathan/cancer-xenium-analysis/
- You are only allowed to write into the following directories:
    - /Genomics/pritykinlab/jonathan/cancer-xenium-analysis/code/codex
    - /Genomics/pritykinlab/jonathan/cancer-xenium-analysis/notebooks/codex
    - /Genomics/pritykinlab/jonathan/cancer-xenium-analysis/data/codex
    - /Genomics/pritykinlab/jonathan/cancer-xenium-analysis/results/codex

## Description of raw data objects

### Xenium lymph node raw output from machine (data batch 1)
-raw Xenium directories (direct outputs from the machine) can be found in /Genomics/pritykinlab/jonathan/cancer-xenium-analysis/data/raw/xenium/tumor_ln_data_lymphnodes/10xdata/20251217__191247__20251217/
-Note that each such directory contains the raw data from a portion of a given Xenium slide. Importantly, this means that the raw data in each file within one of these directories often contains data from multiple biological samples. For instance, an individual transcripts.parquet file will often contains the molecule-level data for multiple biological samples together. Let's refer to samples at this whole directory level as "raw regions" when discussing.
-Each directory contains standard Xenium outputs such as analysis_summary.html, cell_boundaries.parquet, morphology.ome.tif, and transcripts.parquet among others.

### Xenium lymph node raw counts + metadata (data batch 1)
- Directory: /Genomics/pritykinlab/jonathan/cancer-xenium-analysis/data/raw/xenium_counts/ln_data_prepped_jan15_2026.h5ad
- This is a scanpy adata object consisting of mouse lymph node Xenium data from batch-1 at the cell level.
- Samples in this dataset needs to be understood at multiple levels. What we did to produce the counts + metadata object was computationally separate out the biological samples from each raw region (since raw regions may each contain multiple biological samples). In the metadata described below, biological sample annotations can be found in the column called "condition_group_num", appropriately named since values represent the condition group and sample number (e.g., HFD_Isotype_11). Also in this metadata, the raw regions are in a column called "sample" (remember that this is NOT a biological sample). Please also note that the full raw region directories are called names like output-XETG00151__0068373__Region_1__20251217__191448, however the values in "sample" just capture the variable part of them such as 0068373__Region_1.
- In preprocessing we accidentally switched sample numbers 8 and 10. So the sample currently labeled as SFD_aPD1_8 should actually be SFD_aPD1_10, and the sample currently labeled as SFD_aPD1_10 should actually be SFD_aPD1_8.
- Raw counts are found in .X (no layers have been created yet). I'm pretty sure this excludes negative control probes.
- Cells were retained that had n_counts (library size) greater than or equal to 50 transcripts.
- Important obs columns include:
      -Name: cell_id, dtype: category. This is a cell_id, but doesn't have sample appended to it, so generally don't use this. Instead, use adata.obs_names which has values like 'aaaabjoc-1-0068373__Region_1', where the cell_id is apended to the raw region sample - thus, these are unique in the dataset.
      -Name: x_centroid, dtype: float64. The cell's x centroid coordinate. Only interpret this in the context of the relevant sample. I believe standard units of Xenium are in microns.
      -Name: y_centroid, dtype: float64. The cell's y centroid coordinate. Only interpret this in the context of the relevant sample.
      -Name: y_centroid, dtype: float64. The cell's y centroid coordinate. Only interpret this in the context of the relevant sample.
      -Name: n_counts, dtype: float32. The library size.
      -Name: condition, dtype: category. Categories (4, str): ['HFD_Isotype', 'HFD_aPD1', 'SFD_Isotype', 'SFD_aPD1']
      -Other columns are either self explanatory or extraneous.













