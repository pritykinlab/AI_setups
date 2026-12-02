# Codex remote SSH + Princeton Argo — two example setups

Here are two examples of how to set up Codex to do work on the Argo cluster. Two directories for examples of how I set things up with two different projects. In the cancerln project, I am calling it the "restrictive" setup here because I specifically limited which folders and files within the project directory Codex can read and write to. Follow this guideline if you want these extra protections. For the TMA project, I did not impose such restrictions, therefore Codex has the ability to read and write any files in that project directory. Make sure to back up important files before trying either of these!

| Guide | Filesystem isolation | Compute-node execution | Setup cost |
|---|---|---|---|
| [01_restrictive_cancerln](01_restrictive_cancerln/README.md) | Custom filesystem profile, separate sandbox in Slurm job step | `safe_srun.sh` wrapper (reconstructed) | Higher |
| [02_default_tma](02_default_tma/README.md) | Standard `workspace-write` within project | Direct Slurm `srun` | Lower |

## Where are the `config.toml` files?

Each setup folder contains **two clearly visible** configs, both named `config.toml`:

- `config_files/for_project/config.toml` — the configuration intended for `<PROJECT_ROOT>/.codex/config.toml`.
- `config_files/for_home/config.toml` — an example of the configuration for `~/.codex/config.toml` **on the cluster**. The restrictive setup needed the matching home configuration in our tests; the default setup does not require replacing your home config.

For convenience, the project config is *also* present at `.codex/config.toml`, its actual Codex location. On some systems dot-directories are hidden, which is why the visible duplicate is supplied. See each setup's README before copying either configuration.

**Important:** These examples include personal filesystem paths and research context. **Review all files before making the repository public.** Neither setup replaces institutional approval for using external AI tools on research/clinical data.
