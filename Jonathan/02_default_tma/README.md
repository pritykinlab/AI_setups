# Standard Codex workspace setup — TMA example

**Purpose:** The simpler project workflow tested on Princeton Argo: the Codex desktop app connects by SSH to the login node, and Codex CLI uses the built-in **`workspace-write`** sandbox with project-wide write access. Codex reaches an existing named Slurm allocation directly with `srun`. This requires much less setup, **but does not enforce read-only protection of the original project files**, especially on compute nodes.

> **Safety:** This is the *less restrictive* workflow. Read the warnings before using it with unpublished or human research data. These files include real project locations and scientific context; check lab policy and review the `AGENTS.md` contents before posting to a public GitHub repository. Never commit SSH private keys, auth tokens, patient data, or `~/.codex/auth.json`.

![Diagram of the simpler Codex, login node, compute node, and shared filesystem setup](assets/architecture.svg)

## What is in this folder?

| Example file | Intended destination | Why it exists |
|---|---|---|
| `AGENTS.md` | `<PROJECT_ROOT>/AGENTS.md` | Project science context, paths, Slurm etiquette, write-location and analysis instructions |
| `.codex/config.toml` | `<PROJECT_ROOT>/.codex/config.toml` | **Installation-ready project configuration**: `workspace-write` mode with network access enabled (needed for Slurm on this installation) |
| `config_files/for_project/config.toml` | Same contents as `.codex/config.toml` | **Visible copy** of the project configuration, easy to find when your file browser hides `.codex/` |
| `config_files/for_home/config.toml` | **Reference only:** example of `~/.codex/config.toml` on the cluster | Historical user's general personal settings (including project trust, model and plugins); **not** a portable file to overwrite your own home config with |


**Finding the configs:** Both configurations are provided as files literally named **`config.toml`** under the visible `config_files/` directory. The project configuration is also included in `.codex/config.toml` at the exact path Codex expects; folders starting with a dot may be hidden in some file browsers. The two project copies are identical. **The home config is optional for this setup; do not overwrite your existing `~/.codex/config.toml` with this example.**

`AGENTS.md` and the project `.codex/config.toml` are copies of the uploaded source files. They refer to a **specific TMA project and Conda path**. Adapt before using them elsewhere.

## Architecture

```mermaid
flowchart LR
    Mac["Mac laptop<br/>Codex desktop app / SSH key"] -->|SSH| Login["HPC login node<br/>Codex CLI<br/>workspace-write sandbox"]
    Login -->|"squeue → srun"| Compute["Slurm compute node<br/>Python / R<br/>normal Unix filesystem permissions"]
    Storage[("Shared HPC storage<br/>AGENTS.md, code, datasets,<br/>project and user configs, Conda")]
    Login -.access shared files.-> Storage
    Compute -.access shared files.-> Storage
```

The Mac runs the **interface**; the cluster runs the **CLI and commands**. The project files and datasets remain on HPC storage. Your SSH login may start at `~`, but in the app you explicitly select `<PROJECT_ROOT>` as the remote source folder.

**Critical difference from [the restrictive setup](../01_restrictive_cancerln/README.md):** `workspace-write` can write throughout the selected project, and Slurm-launched commands **do not automatically inherit** the login-node sandbox. “Do not modify original data” in `AGENTS.md` is a **behavioral instruction**, not an OS-level read-only guarantee.

## 0. Prerequisites and values to customize

- Confirm HPC administrator / university policy allows Codex, model context transfer, key-based SSH, and outbound networking for the datasets you work with. Human clinical or controlled-access data may have extra requirements.
- Have an Argo account, SSH access from Mac, Codex desktop app, and authorization to run interactive Slurm jobs.
- Edit the example `AGENTS.md` to remove any scientific details or paths not relevant to your new project.

| Example | Replace with |
|---|---|
| `jm4859` | Your cluster username |
| `argo-comp2.princeton.edu` | Your working login-node hostname / SSH alias |
| `/Genomics/pritykinlab/jonathan/tma-xenium-analysis` | Your own project root |
| `codex-tma` | A unique allocation **name** for your project |
| `/Genomics/argo/users/jm4859/miniconda3/envs/cancerln/bin/python` | Actual desired Conda interpreter (`conda env list`) |
| `--cpus-per-task=8 --mem=300G --time=72:00:00` | Your appropriate resource request |
| TMA H5AD paths, patient/sample conventions and Jupyter workflow in `AGENTS.md` | Your own project-specific datasets and rules |

## 1. Set up SSH key on the **Mac**

From Mac Terminal:

```bash
ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519_princeton
```

**Prefer a passphrase plus your SSH agent/Keychain**, if compatible with the app and site policy:

```bash
ssh-add --apple-use-keychain ~/.ssh/id_ed25519_princeton
```

The original setup eventually used a key without a passphrase to troubleshoot desktop-app compatibility, **but this is not a general recommendation**. If the app cannot authenticate, check agent support and ask Research Computing rather than disabling institutional MFA or exposing private keys.

Install the **public key** using approved cluster procedures, for example:

```bash
ssh-copy-id -i ~/.ssh/id_ed25519_princeton.pub YOUR_USERNAME@argo-comp2.princeton.edu
ssh -i ~/.ssh/id_ed25519_princeton YOUR_USERNAME@argo-comp2.princeton.edu
```

`ssh-copy-id` may need to be installed on your Mac. The `.pub` key goes on the server; the un-suffixed private key stays on Mac and never belongs in a Git repo.

## 2. Install Codex CLI **on the cluster**

SSH into Argo, then run (within site policy):

```bash
curl -fsSL https://chatgpt.com/codex/install.sh -o ~/install-codex.sh
less ~/install-codex.sh
sh ~/install-codex.sh
command -v codex
codex --version
```

This is a user-local standalone CLI installation, not a Conda package or a root/system-wide install. The app requires `codex` on the remote login shell's `PATH`. If the app reports “Codex CLI not installed” but interactive `codex --version` works, compare the noninteractive SSH login environment / PATH.

## 3. Add SSH connection and remote project in Codex app

On Mac: **Settings → Connections → SSH**. Choose any descriptive **Display name** (it is not your username). Use your SSH host/login and an **Identity file path to the *private* key on the Mac**, e.g., `/Users/YOU/.ssh/id_ed25519_princeton`. Authenticate the remote CLI if asked.

Then add a **Remote** project using the source folder `<PROJECT_ROOT>` (not merely `code/codex/`). The app should automatically load `<PROJECT_ROOT>/AGENTS.md`. Project-specific config goes under `<PROJECT_ROOT>/.codex/config.toml`; global settings live at `~/.codex/config.toml` **on the cluster**.

## 4. Configure standard `workspace-write` with networking

Create `<PROJECT_ROOT>/.codex/config.toml` from the supplied example:

```toml
sandbox_mode = "workspace-write"

[sandbox_workspace_write]
network_access = true
```

Without network access, our initial `squeue` call failed with `Error creating slurm stream socket: Operation not permitted`. Enabling this setting allowed Slurm to find the allocation and `srun hostname` to succeed. **This allows broader outbound command networking; it is not a Slurm-only allowlist.** Verify compliance with data security rules.

You generally **do not need** the custom Slurm config, SSSD and MUNGE socket allowances, or nested sandbox helper from the restrictive guide here. In our tests, standard `workspace-write` with networking was sufficient to run Slurm commands.

### Important if you previously configured the restrictive project

The earlier setup used a user-level `default_permissions = "cancerln-restricted"`. In this app version, a new project could accidentally inherit or select that profile; we observed the wrong profile active during setup. The ordinary **reference** global config in `config_files/for_home/config.toml` did not contain that restrictive default.

**Do not mix** `sandbox_mode` / `[sandbox_workspace_write]` with custom `default_permissions` / `[permissions]` and assume both apply: the older sandbox mode takes precedence. If changing your global config to switch projects, back it up, restart the app / start a new chat, and **verify the effective permission mode**. Avoid assuming old chats reflect new settings.

## 5. Add the project instructions (`AGENTS.md`)

Put [`AGENTS.md`](AGENTS.md) directly in the project root. The supplied example is detailed because it includes: directory conventions, Slurm job-name discovery, permitted error retries, the existing Conda environment, Scanpy sparse-matrix caveats, sample/patient metadata, and an optional existing-Jupyter-kernel workflow. **Replace those scientific details for your own project.**

The example instructs Codex to keep existing inputs untouched and new code/results under `code/codex/` / `data/codex/`. These are not enforced write boundaries in standard `workspace-write`. If a source notebook must be edited, make a copy first. Use Git, independent backups, and supervised prompts.

## 6. Request a persistent named Slurm allocation

In a normal cluster SSH shell:

```bash
salloc --no-shell --job-name=codex-tma \
  --nodes=1 --ntasks=1 --cpus-per-task=8 \
  --mem=300G --time=72:00:00
squeue -h -u "$USER" -n codex-tma -t R -o '%i %j %T %N'
```

`--no-shell` creates a Slurm allocation without tying its lifetime to the shell that requested it. A fresh numeric ID is assigned for each allocation, so Codex **must discover the job ID by the job name**. Do not hardcode old job IDs in `AGENTS.md`. Resources remain reserved until the walltime, cluster limits, or your cancellation. Use `scancel <JOB_ID>` only after confirming the ID. Do not reserve resources you don't need.

`--mem=300G` is a **shared total for the allocation**, not 300/8 GB for each CPU.

## 7. Smoke-test Slurm from the **Codex app**

Give Codex this instruction (after selecting `workspace-write`, not `cancerln-restricted`):

> Find **exactly one** running `codex-tma` allocation owned by me, using `squeue -h -u "$USER" -n codex-tma -t R -o '%i'`. Report ID, host, CPUs, RAM, and time left (`scontrol show job <ID>`). Run `srun --jobid=<ID> --overlap --gres=none --mem=0 --cpus-per-task=1 -N1 -n1 hostname` and then a trivial `python3 -c 'print(2+2)'` on the compute node. Do not create an allocation, write data, request elevated permissions, or run heavy analysis. Stop if Slurm connectivity fails.

**In the original test:** the app discovered exactly one `codex-tma` allocation, reported 8 CPUs and 300 GB RAM, and `hostname` returned `argo-21.gen.pvt`.

## 8. Verify Conda and a small H5AD read

Use the *actual* full interpreter path, e.g. `/Genomics/argo/users/<YOU>/miniconda3/envs/<ENV>/bin/python`. Codex should run a lightweight import/version check and `sc.read_h5ad(PATH, backed="r")` **through Slurm**, then inspect `.shape` and `.obs.columns` without loading the whole expression matrix. Close the H5AD backed handle. Do not modify the environment or original H5AD. Test writes only under your deliberately chosen output directory.

### What you can and cannot conclude

| Established | Not established |
|---|---|
| SSH remote and Codex CLI worked | Every SSH host handles Codex identically |
| `workspace-write` could read/write selected workspace paths | All project files are protected from accidental writes (**they are not**) |
| `squeue`, `srun hostname` worked with network enabled | Compute-node processes inherit the login sandbox (**they do not necessarily**) |
| `AGENTS.md` told Codex to preserve original code/data | That these instructions are an OS security policy (**they are not**) |

### Day-to-day recommendations

- Run heavy work in Slurm rather than directly on the login node.
- Check `scontrol show job` for CPU, RAM, and remaining walltime before substantial work. Set Slurm step CPU count to a value the allocation supports; limit NumPy/BLAS/Numba accordingly.
- Prefer foreground `srun` for short/moderate analyses. Detached `tmux` inside short-lived Slurm steps previously failed to persist in testing. For durable long jobs, use an **approved** `sbatch` workflow with explicit log/output paths.
- Review generated commands before running them; keep source data read-only **by practice and version control**, and consider permission-managed or containerized isolation for higher-risk work.
- The app may stop during laptop sleep; the Slurm allocation continues with `--no-shell`, but that does not automatically make the Codex agent task durable.

## Troubleshooting

| Symptom | Suggested check |
|---|---|
| SSH fails | Test key with `ssh -i` in Mac Terminal; check passphrase agent and Duo |
| CLI missing | Verify `command -v codex` on cluster and SSH login-shell PATH |
| Wrong sandbox mode | Compare global and project `config.toml`, restart/new chat |
| `squeue` socket operation not permitted | Check project `sandbox_workspace_write.network_access = true` |
| `squeue` returns nothing | Check full job name/status with `squeue -u "$USER"`; start allocation first |
| `srun` commands run, but file writes aren't blocked | Expected limitation; ordinary Slurm process isn't inside Codex sandbox |
| Scanpy not installed | Use correct Conda interpreter, not whichever `python` is on PATH |
| Scanpy errors on sparse data | Inspect matrix type, sparse structure, Numba/JIT and thread/cache settings; avoid densifying large datasets |

## References

- [OpenAI: Remote connections](https://learn.chatgpt.com/docs/remote-connections)
- [OpenAI: Codex CLI installer](https://learn.chatgpt.com/docs/cli)
- [OpenAI: Config layering](https://learn.chatgpt.com/docs/config-file/config-basic)
- [OpenAI: Permissions / legacy sandbox precedence](https://learn.chatgpt.com/docs/permissions)
- [Slurm: `salloc --no-shell`](https://slurm.schedmd.com/salloc.html)

> **Reminder:** Documented from one person's working Argo setup. Replace all user-specific paths, project data details, and resource requests before reuse.
