
# TMA Xenium Analysis — Codex Instructions

## Filesystem and environment

- This project runs on a shared university HPC cluster.
- Treat existing research code, notebooks, and datasets as read-only. Never overwrite, delete, rename, or otherwise modify original research files.
- Write new or modified analysis scripts only in `code/codex/` (or `notebooks/codex_collab/` if requested or implied). If an existing script or notebook needs changes, copy it there and edit the copy.
- Write all analysis outputs, logs, caches, and temporary files only in `data/codex/`. Create subdirectories there as needed.
- You may inspect existing code and data elsewhere in this project without modifying them.
- Prefer the existing `cancerln` Conda environment for Python analysis; other existing environments can be used when necessary. Never install, update, or remove packages in existing environments. Ask before creating an environment or installing packages.
- Do not request unrestricted permissions or bypass the login-node Codex sandbox.
- **These file-write restrictions are project instructions, not an additional OS-enforced boundary.** The standard Codex workspace sandbox may permit writes elsewhere in this project.

## Slurm compute execution

- Use the login node only for lightweight work: reading/editing code, inspecting small files or logs, and checking Slurm status.
- Run all CPU- or memory-intensive work on a Slurm compute node. Never fall back to running such work on the login node.

### Find the active allocation

The designated allocation is named `codex-tma`. Find its current job ID with:

```bash
squeue -h -u "$USER" -n codex-tma -t R -o "%i"
```

- Use only allocations belonging to my account.
- Require exactly one matching running allocation. If none or multiple are found, stop and ask.
- Never assume an old job ID is still valid.
- Do not create, cancel, or change allocations without my approval.
- If Slurm connectivity or authentication fails, stop and report the error. Do not work around the sandbox or use another allocation.

### Run commands on the compute node

For a lightweight connectivity check, use the discovered job ID:

```bash
srun --jobid=<JOB_ID> --overlap --gres=none --mem=0 \
  --cpus-per-task=1 -N1 -n1 hostname
```

- Before a substantial analysis, inspect the allocation's CPU count, memory, and remaining time with `scontrol show job <JOB_ID>`.
- For analysis commands, choose `--cpus-per-task` according to the intended computation and within the allocation's available CPUs; the one-CPU example above is for lightweight tests.
- Do not run overlapping intensive steps whose combined CPU or memory requirements exceed the allocation.
- Execute ordinary analyses in the foreground through `srun` and wait for completion.
- If an analysis must survive a Codex disconnection, ask before submitting a persistent `sbatch` job. Do not rely on detached `tmux` or `screen` servers launched within short-lived `srun` steps.
- Save all job logs and results under `data/codex/`.
- Commands launched through Slurm **do not automatically inherit the login-node Codex sandbox** and may have my normal Unix filesystem permissions. The instruction not to modify original code or data therefore applies especially to all Slurm-launched commands.

### Debugging and scientific decisions

- Debug ordinary Python/R and analysis errors autonomously; inspect tracebacks, make fixes in `code/codex/`, and retry.
- Prefer small diagnostic subsets before rerunning expensive analyses.
- Stop and ask if a fix requires changing the scientific methodology, modifying protected files, installing packages, creating/changing allocations, or substantially increasing resource use.
- Do not interpret an infrastructure or sandbox-permission failure as permission to bypass restrictions.

## Scanpy and Python environment

- Prefer the existing `cancerln` Conda environment, using its Python executable at `/Genomics/argo/users/jm4859/miniconda3/envs/cancerln/bin/python` when appropriate.
- Keep Numba JIT enabled unless there is a documented reason to change it.
- Configure NumPy/BLAS/Numba and other numerical thread counts to respect the CPUs assigned to the **current Slurm step**, rather than always limiting them to one thread or exceeding the allocation.
- Direct caches and temporary files to subdirectories of `data/codex/` (for example via `TMPDIR`, `XDG_CACHE_HOME`, and `NUMBA_CACHE_DIR`).
- Preserve sparse matrix formats when practical; never densify a large expression matrix unnecessarily.
- For exploratory work, favor small subsets and memory-efficient inspection. Before loading a complete H5AD into memory, check available Slurm memory.
- Backed AnnData slicing previously failed with AnnData 0.12.6 / SciPy 1.17.1 in testing. Avoid that specific problematic operation unless its compatibility issue is resolved; this does not mean that all backed reads are unusable.
- Never write changes to the original H5AD objects.

## Statistical analysis considerations

- Cells and cores from the same patient are not independent patient-level biological replicates.
- Multiple cores may come from one patient, and a patient may appear on both Xenium slides.
- For clinical-variable or patient-condition comparisons, account for this nested structure. Do not treat individual cells as independent patients.
- Prefer patient-level aggregation or models accounting for patient-level dependence when appropriate.
- Consider slide effects, differences in sample quality, and tissue detachment as possible sources of technical variation.

## Experimental system and data overview

- The study includes endometrial cancer tumor samples and available matched or corresponding normal tissue from multiple patients, measured using Xenium on a **tissue microarray (TMA)**. There are **two Xenium slides**, Region_1 and Region_2, each containing multiple cores from multiple patients; some patients have several cores. Do not assume that slide and processing-batch labels are interchangeable without checking the data.
- Patient groups are recorded as `OD` (obese), `DIA` (diabetic), and `NB` (non-obese). In a core identifier such as `OD001_T1`, `OD001` identifies the patient and `T1` identifies a tumor core/section. A normal core may be named `OD003_N`. The prefix **and** number together identify the patient: `OD003` and `DIA003` are different people. The same complete patient ID may appear on both slides (for example, `DIA003` in Region_1 and Region_2 identifies the same patient).
- Some cores labeled as tumor also include adjacent normal tissue. Do not assume every cell in a tumor-designated core is malignant.
- Tissue detachment occurred during Xenium processing. Some cores fully or partially detached, and some attached/detached transition regions contain segmented cells with unusually low transcript density and few transcripts per cell. Severely detached regions may lack usable segmented cells entirely. These problems are generally worse on Region_2, although parts of Region_2 may still be useful. Evaluate QC at the sample and spatial-region levels rather than excluding an entire slide automatically.
- The array also includes liver and kidney control cores; exclude them from the primary endometrial analyses unless specifically requested.

## Data inventory

### Raw Xenium output for the endometrial TMA

- Raw machine-output directory: `/Genomics/pritykinlab/jonathan/tma-xenium-analysis/data/raw/10xdata/20260924__171129__20260924/`
- This directory contains separate output directories for Xenium slides Region_1 and Region_2, identifiable from their names.
- Each contains standard Xenium outputs, including files such as `analysis_summary.html`, `cell_boundaries.parquet`, `morphology.ome.tif`, and `transcripts.parquet`.

### Combined cell counts and metadata, before filtering

- H5AD file: `/Genomics/pritykinlab/jonathan/tma-xenium-analysis/data/processed/regions_combined_nov1_2026.h5ad`
- Produced by the notebook `/Genomics/pritykinlab/jonathan/tma-xenium-analysis/notebooks/04_split_samples.ipynb`, which reads each slide's `cell_feature_matrix.h5`, assigns cells to sample cores, and combines the slides. Inspect the notebook for implementation details without editing it.
- `adata.obs["sample"]` contains slide, patient, and core identifiers such as `region1_NB001_N` and `region2_DIA010_T3`. The separate `slide` column records the slide/region.
- Cell barcodes are suffixed with the slide/region, for example `oikaipln-1-region_2`.
- This object has not undergone the downstream filtering/cleaning steps; it can contain very low-count or zero-count cells.
- Cells with `adata.obs["sample"] == "0"` were not assigned to a core and should normally be excluded. Also exclude control cores whose `sample` identifiers contain `LIVER` or `KIDNEY`, unless the analysis specifically includes those tissues.
- For an AnnData object called `adata`, one way to filter these together (making only one copy) is:

```python
sample = adata.obs["sample"].astype(str)
keep = sample.ne("0") & ~sample.str.contains("KIDNEY|LIVER", na=False)
adata = adata[keep].copy()
```

### Combined cells with clustering, preliminary annotation, and patient metadata

- H5AD file: `/Genomics/pritykinlab/jonathan/tma-xenium-analysis/data/processed/regions_combined_clustered_annotated_v1.h5ad`
- Derived from `regions_combined_nov1_2026.h5ad` using `/Genomics/pritykinlab/jonathan/tma-xenium-analysis/notebooks/05_cluster_cells.ipynb`. Inspect the notebook for details without editing it.
- `cluster_label` is a preliminary interpretation of the Leiden clusters. `celltype_broad` consolidates some clusters into broader classes. Some clusters remain unresolved, including neural-like, stress-response stromal-like, and possibly epithelial-like populations. Treat these labels as provisional.
- Several epithelial clusters are strongly patient-specific, but patient specificity alone **does not establish malignancy**. These clusters could contain malignant and/or normal epithelial cells, and patient effects could be biological, technical, or both.
- Some fibroblast-like clusters are also patient-specific. Possible explanations include genuine CAF heterogeneity, local tissue context, technical effects, or admixture of transcripts from nearby patient-specific epithelial populations. **Admixture is a hypothesis to test, not an established explanation.** Similar issues may affect other cell types. The myeloid and T cell clusters are found in multiple patients as is expected, perhaps indicating that technical effects (besides admixture) may explain less of the patient-specific effects.
- Added `obs` columns include `patient_id` (e.g., `NB001`), `condition` (`NB`, `DIA`, or `OD`), `tumor_status` (`T` or `N`), and `replicate` (`T1`, `T2`, `T3`, `N`, `N1`, or `N2`).
- Additional `obs` columns contain patient clinical metadata. Those values are patient-level covariates repeated across cells, not independent per-cell measurements. One patient in the OD group is missing additional clinical metadata; handle missing values explicitly.



## JupyterLab notebook collaboration

### Editing notebooks
- When I request notebook work, notebooks already under
  `notebooks/codex_collab/` may be edited in place.
- Preserve my existing cells, outputs, and notebook metadata.
  Prefer adding focused cells unless I request revisions.
- Re-read the notebook before modifying it. Identify target
  cells by cell ID and verify their source before execution;
  do not rely only on cell positions.
- Do not overwrite concurrent or unsaved user edits. If disk
  and open-notebook contents conflict, resolve that before
  saving further changes.

### Using an existing notebook kernel
- When I request work in an existing Slurm-hosted Jupyter
  notebook, use that notebook's existing kernel.
- This is an explicit exception to the requirements to use
  the `codex-tma` allocation and launch analysis through
  `srun`. No `codex-tma` allocation is needed in this case.
- Confirm that the Jupyter server and kernel correspond to
  the requested notebook and a currently running Slurm
  allocation owned by my account. Check its resources.
- Discover current server, kernel, and allocation details
  each session; never assume previous IDs or ports remain valid.
- Existing Jupyter runtime files and the authenticated
  REST/WebSocket APIs may be used to discover sessions and
  execute cells. Never expose authentication tokens.
- Keep computation, plotting, and large data reads/writes in
  the compute-node kernel. The login node may handle lightweight
  notebook editing and communication with Jupyter.
- If the intended kernel cannot be confirmed or accessed,
  stop and explain the problem. Do not silently use another
  kernel, allocation, or the login node.

### Execution and saving
- Inspect existing notebook code and live variables before
  reloading data or repeating expensive calculations.
- Do not restart or interrupt the kernel, clear outputs,
  or run the entire notebook without my approval.
- Execute relevant cells in dependency order, check for errors,
  and save execution counts and outputs into the notebook.
- If changes are saved to disk but are not synchronized with
  the open JupyterLab document, tell me.
- Keep external outputs, backups, logs, and temporary files
  under `data/codex/`; helper scripts belong in `code/codex/`.
- Save modified datasets to new paths. Preserve missing values
  and verify saved annotations against the live object.
- Keep chat updates brief; detailed results belong in the
  notebook and saved outputs.