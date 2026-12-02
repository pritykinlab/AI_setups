# Restrictive Codex setup — Cancer LN example

**Purpose:** Reproduce the *tested* Princeton Argo workflow in which the Codex desktop app SSHes into a login node; Codex CLI runs there with a named filesystem permission profile; and analysis commands enter an existing Slurm allocation **through a second sandbox on the compute node**. This was chosen to protect existing research code and data from accidental writes without duplicating large datasets.

> **This folder contains real example project paths and research context. Replace the identifiers marked below, review `AGENTS.md` before publishing a public repository, and check your HPC/data-use policies. Never commit SSH private keys, tokens, MUNGE keys, clinical data, or `~/.codex/auth.json`.**
>
> **Status of supplied files:** `AGENTS.md`, `.codex/config.toml`, and `config_files/for_home/config.toml` are copies of the provided files. `code/safe_srun.sh` is a **reconstruction** from commands that passed in the earlier tests; the actual helper file was not supplied. Review and test it before relying on it.

![Diagram of the restrictive Codex, login node, compute node, and shared filesystem setup](assets/architecture.svg)

## Contents and where they go

| File in this example | Actual destination | Role |
|---|---|---|
| `AGENTS.md` | `<PROJECT_ROOT>/AGENTS.md` | Research context, HPC etiquette, safe-helper instructions; **behavioral guidance** |
| `.codex/config.toml` | `<PROJECT_ROOT>/.codex/config.toml` | **Installation-ready project configuration**: custom `cancerln-restricted` filesystem / network grants |
| `config_files/for_project/config.toml` | Same contents as `.codex/config.toml` | **Visible copy** of the project configuration, easy to find when your file browser hides `.codex/` |
| `config_files/for_home/config.toml` | Adapted into `~/.codex/config.toml` **on the cluster** | User-level configuration that was needed for the restrictive profile to activate reliably in our tested desktop-app SSH setup |
| `code/safe_srun.sh` | `<PROJECT_ROOT>/code/safe_srun.sh` | Finds a named allocation and launches `codex sandbox` again **inside** the Slurm step |
| `.slurm-codex.conf` | `<PROJECT_ROOT>/.slurm-codex.conf`, generated locally; **not included** | Private copy of cluster Slurm client config with working MUNGE socket path |


**Finding the configs:** Both configurations are provided as files literally named **`config.toml`** under the visible `config_files/` directory. The project configuration is also included in `.codex/config.toml` at the exact path Codex expects; folders starting with a dot may be hidden in some file browsers. The two project copies are identical. **Do not put the home configuration in the project `.codex/` directory, or vice versa.**

This is **not a zero-edit install**. The example is tailored to one account, project, cluster installation, and Codex version. **Both Codex configurations and the helper must be updated and tested for your own environment.** Do not copy the entire user-level config over unrelated active settings without making a backup.

## Diagram: what runs where

```mermaid
flowchart LR
    Mac["Mac laptop<br/>Codex app + SSH key"] -->|SSH| Login["HPC login node<br/>Codex CLI<br/>custom sandbox"]
    Login -->|"safe_srun.sh → srun"| Compute["Allocated Slurm compute node<br/>second Codex sandbox<br/>Python / R analysis"]
    Store[("Shared cluster filesystem<br/>project code, H5AD, AGENTS.md,<br/>.codex config, conda")]
    Login -.read / restricted writes.-> Store
    Compute -.read / restricted writes.-> Store
```

The Codex app is a **client on your Mac**; the Codex CLI is installed **under your user account on the cluster**. The data stay on shared HPC storage. Selecting the project directory in the app does **not** itself establish security isolation.

## 0. Prerequisites and security review

- You have authorized SSH access to Argo, permission to install user software, and permission to use Codex with the particular datasets (especially human / controlled-access data). The remote process exchanges context with model services; cluster-local execution does not imply data stay within the university.
- The desktop app is installed on your Mac; Slurm commands (`salloc`, `squeue`, `srun`) work in your ordinary cluster shell.
- Verify login-node policies, quotas, external network rules, and whether your institution requires Duo / a specific SSH authentication method. Do not attempt to bypass institutional controls.
- The SSH host, account, project path, Conda paths, Slurm path, and time/resource limits below are **examples, not universal defaults**.

### Values each lab member must replace

| Example value | Replace with |
|---|---|
| `jm4859` | Your Princeton cluster username |
| `argo-comp2.princeton.edu` | The login host / supported SSH alias you actually use |
| `/Genomics/pritykinlab/jonathan/cancer-xenium-analysis` | Your **own** absolute project root |
| `codex-cancerln` | Your own unique **Slurm job name**; use it consistently in `salloc`, the helper, and `AGENTS.md` |
| `cancerln-restricted` | Your own permission-profile name in both configs, helper, and tests |
| `/Genomics/argo/users/jm4859/miniconda3` and `.conda/...` | Your existing Conda paths (`conda env list`) |
| `/Genomics/argo/users/jm4859/.codex/packages/standalone/releases/.../bin/codex` | The **actual remote executable** (`readlink -f "$(command -v codex)"`); this may change when Codex updates |
| `/usr/local/slurm/20.11.3_hwloc2/etc/slurm.conf` | The real site Slurm config (inspect `scontrol show config`) |
| `/run/munge/munge.socket.2`, `/var/lib/sss/pipes/nss` | Real socket locations **only if your site uses the same services** |
| `--cpus-per-task=8 --mem=300G --time=72:00:00` | Appropriate resources under your cluster's limits |

## 1. Create an SSH key on the **Mac**

In **Mac Terminal** (not the cluster shell):

```bash
ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519_princeton
```

**Recommend a passphrase and an SSH agent/Keychain**, rather than an unencrypted key. For macOS, where available:

```bash
ssh-add --apple-use-keychain ~/.ssh/id_ed25519_princeton
```

In the original setup, the app's SSH connection worked only after troubleshooting a passphrase-protected key and eventually removing its passphrase. **That was an environment-specific workaround, not a recommended lab-wide security practice.** If Codex cannot use a passphrase-protected key, verify agent support and ask Research Computing for the approved authentication method before using an unencrypted key. Existing password SSH typically continues to work after adding a key.

Install the **public** key on the cluster (Mac Terminal):

```bash
ssh-copy-id -i ~/.ssh/id_ed25519_princeton.pub YOUR_USERNAME@argo-comp2.princeton.edu
```

`ssh-copy-id` may not be installed on macOS. If unavailable, follow your institution's approved public-key installation instructions (or use an SSH config/authorized_keys procedure approved by admins). Do **not** copy the private key to the cluster or GitHub.

Test:

```bash
ssh -i ~/.ssh/id_ed25519_princeton YOUR_USERNAME@argo-comp2.princeton.edu
```

If a host is configured in `~/.ssh/config`, you can use its alias; keep the required `User` and `IdentityFile` in that config. A successful Terminal SSH login does not guarantee the desktop app can handle extra interactive Duo or key-passphrase prompts.

## 2. Install the **Codex CLI on the cluster** (user-local)

SSH normally, then run these commands **on the login node**, subject to local policy:

```bash
curl -fsSL https://chatgpt.com/codex/install.sh -o ~/install-codex.sh
less ~/install-codex.sh              # Review installer before running
sh ~/install-codex.sh
command -v codex
codex --version
```

No Conda environment, root privileges, or system-wide installation is required for the standalone CLI. Ensure the executable appears in the remote login shell's `PATH`; the app launches a remote Codex process through SSH. Delete the installer when no longer needed. The original tests used standalone CLI `0.161.0`; later versions may behave differently.

## 3. Connect the Codex app to the cluster

In the **Codex app on your Mac**: **Settings → Connections → SSH**, add a host. Example fields: display name `Argo Cluster` (just a nickname), hostname / user matching your SSH login, and **Identity file** pointing to your Mac private key (e.g., `/Users/YOU/.ssh/id_ed25519_princeton`, *not* `.pub`). You may be asked to authenticate Codex remotely.

Then **Add project → Remote**, select the SSH connection, and choose `<PROJECT_ROOT>` as the remote **source folder**. The SSH default home directory is irrelevant: the app should use the selected project folder. Project directory is where `AGENTS.md` goes; `.codex/config.toml` goes one directory below it. If the CLI is detected in a normal terminal but not in the app, check the **remote login shell** `PATH`.

## 4. Set up the **restrictive** filesystem permission profile

1. Create `<PROJECT_ROOT>/code/codex`, `data/codex`, and optionally `notebooks/codex`, `results/codex` as needed. Keep original inputs elsewhere.
2. Edit the supplied `.codex/config.toml`: replace **all absolute paths**, the profile name, and existing Conda locations. Preserve the `read` grant on project root and narrowly scoped `write` grants. The provided example also allows reading Codex's runtime and two Slurm authentication sockets. **Do not put `sandbox_mode = "workspace-write"` in any loaded config while relying on `default_permissions` / `[permissions]`: the legacy sandbox setting takes precedence.**
3. Back up your existing **cluster** `~/.codex/config.toml`. The source file `config_files/for_home/config.toml` shows the *working example* of the user-level file that enabled this profile in the desktop app. Adapt its permissions for your own paths while retaining personal settings (models, plugin settings, trust entries) as needed.
4. In the tested app version, **project `.codex/config.toml` alone did not reliably make the custom profile active**. After restoring the ordinary global config, the app reverted to `workspace-write` / “Approve for me,” and a prohibited write succeeded. The user-level restrictive config was therefore retained. **This is a historical observed workaround, not a guarantee that every Codex version requires duplication.**
5. Restart the desktop app, open a **new chat**, verify that the intended named profile is active, then do **harmless create/read/delete probes**. Never grant a sandbox escape while testing. Old chats may display cached older settings; do not count that as verification.

### Why the `:root` line is commented out

An attempted `":root" = "deny"` caused Bubblewrap to fail to relaunch the standalone Codex binary (`bwrap: execvp .../bin/codex: No such file or directory`), **even though that executable existed**. The standard `:workspace` sandbox launched; the custom profile launched when root-deny was removed. In the working profile, narrow directories were granted and two outside-project read probes were denied. **Do not assume global non-readability merely because those probes passed; verify the actual effective policy.**

## 5. Prepare Slurm authentication inside the restrictive sandbox

The restrictive profile originally prevented `squeue` from connecting. The troubleshooting sequence was:

1. `network.enabled = false` produced `Error creating slurm stream socket: Operation not permitted`. Setting it to `true` allowed socket communication (at the cost of enabling general command-network access without a network proxy).
2. User lookup then failed (`Invalid user for SlurmUser slurm`). Outside the sandbox, `/etc/nsswitch.conf` had `passwd: sss files systemd`; `getent passwd slurm` worked. The profile needed `"/var/lib/sss/pipes/nss" = "read"` to access the SSSD NSS socket.
3. MUNGE then failed because Slurm looked for `/var/run/munge/munge.socket.2`; the sandbox exposed **`/run/munge/munge.socket.2`** but lacked the `/var/run` alias. Granting `"/run/munge/munge.socket.2" = "read"` made that socket accessible, and `munge -n -S /run/munge/munge.socket.2` succeeded.
4. We copied the site's Slurm **client** config and appended an override pointing at the working socket.

In a normal cluster SSH shell (not Codex), from your project root:

```bash
cd /YOUR/PROJECT/ROOT
# Verify this path for your site first; do not blindly use the Princeton example:
SITE_CONF=/usr/local/slurm/20.11.3_hwloc2/etc/slurm.conf

# Inspect possible existing AuthInfo/Include directives BEFORE appending:
grep -niE '^[[:space:]]*(AuthInfo[[:space:]]*=|Include[[:space:]])' "$SITE_CONF"

# Only if there are NO conflicting directives and your administrator allows it:
cp "$SITE_CONF" .slurm-codex.conf
chmod 600 .slurm-codex.conf
printf '\nAuthInfo=socket=/run/munge/munge.socket.2\n' >> .slurm-codex.conf
```

Do **not** edit system-wide `slurm.conf`, restart daemons, copy MUNGE secret keys, or commit `.slurm-codex.conf` to GitHub. A copied site config can become stale when admins update Slurm settings; regenerate/check it after changes. The example was on a Princeton-specific Slurm install. `AuthInfo=socket=...` is a **line inside the copied configuration**, not a terminal command. `SLURM_CONF=<PROJECT_ROOT>/.slurm-codex.conf` is an **environment variable**, set by the helper below.

## 6. Request an allocation that survives laptop sleep

From a **regular cluster SSH terminal** (not from Codex):

```bash
salloc --no-shell --job-name=codex-cancerln \
  --nodes=1 --ntasks=1 --cpus-per-task=8 \
  --mem=300G --time=72:00:00
squeue -u "$USER" -n codex-cancerln
```

`--no-shell` lets the allocation remain active without keeping an interactive `salloc` shell open; the scheduler chooses a **new numeric job ID each time**. `--job-name=...` is the stable name you put in your helper / `AGENTS.md`. An allocation is subject to local resource / QoS limits, walltime, and cancellation. Release unneeded resources with `scancel <JOB_ID>` after checking the correct job.

**CPU/memory:** `--cpus-per-task=8` with `--mem=300G` means 8 CPUs share the job's total memory; it is **not** 300/8 GB per core. Resource needs vary by analysis; do not reserve large resources unnecessarily.

## 7. Install the `safe_srun.sh` helper

Review and edit [`code/safe_srun.sh`](code/safe_srun.sh). Required edits are `ROOT`, `JOB_NAME`, `PROFILE`, `CODEX_BIN` and the 1-CPU step setting `STEP_CPUS`. **The original helper was not part of the uploaded files; this one is reconstructed to match the previously successful tested commands** and must be verified in each installation.

The helper:

1. Sets `SLURM_CONF` to your private copied Slurm config.
2. Finds exactly one running allocation with the chosen **job name**, under your account.
3. Runs `srun` against its numeric ID.
4. Starts **`codex sandbox -P <profile>` on the allocated compute node**, then executes the requested program inside that sandbox.

This last step is crucial. A normal `srun python ...` **did not inherit** the login-node sandbox, and a harmless prohibited write succeeded. `srun ... codex sandbox -P cancerln-restricted ... python ...` **did** block writes to original `code/` and `data/processed/` while permitting the `codex/` output directories.

In your cluster shell:

```bash
chmod u+x /YOUR/PROJECT/ROOT/code/safe_srun.sh
cd /YOUR/PROJECT/ROOT
code/safe_srun.sh hostname
code/safe_srun.sh python3 -B -c 'print(2 + 2)'
```

From the **Codex app**, repeat these two commands without adding custom `PATH` overrides. The tested app's shell could not resolve `codex` on `PATH`, which is why the helper pins the **absolute executable path**. Updating the CLI may change that path.

The helper requests **one CPU for each Slurm step** even if the allocation reserves eight. Raise `STEP_CPUS` only if the allocation allows it and recheck threading (NumPy/Numba/BLAS) and concurrent job usage. The `--mem=0` step option uses the allocation's memory semantics; consult site policy.

## 8. Verify read/write protection on **both** nodes

Only test with unique, harmless files. On the login node and again by running commands **through the helper** on the compute node, verify:

| Check | Expected |
|---|---|
| `hostname` via helper | Compute-node hostname, not login node |
| `python3 -B -c 'print(2+2)'` via helper | `4` |
| Create/delete unique small file under `code/codex/` and `data/codex/` | Allowed |
| Exclusive-create unique new file directly under `code/` or `data/processed/` | **`EROFS` / `EACCES`**; if it succeeds, delete only that new file and STOP |
| Read a harmless *pre-created* outside-project test file | Denied if the restrictive profile is supposed to hide that path |
| Existing conda interpreter `.../envs/cancerln/bin/python --version` | Runs without writing package files |

During original testing, the helper-based compute-node protected writes failed with `OSError(30, 'Read-only file system')`, and permitted writes worked. **Do not test destructive operations on real files.** Codex must not ask to escape the sandbox during tests.

## 9. Day-to-day use and limitations

- Put `AGENTS.md` at `<PROJECT_ROOT>/AGENTS.md`, not under `.codex/`. It guides behavior; **the config/sandbox provides OS-level boundaries only for processes actually inside it**.
- Use `safe_srun.sh` for **every compute-node command** in the restrictive setup. Raw `srun` may bypass the nested sandbox. The helper and `AGENTS.md` make safe execution convenient, **not mandatory at an OS level**. Codex could still launch a raw `srun` command; stronger prevention requires administrator-enforced controls or a separately restricted Unix account.
- Keep existing Conda environments unchanged and point Python/R at the correct interpreter. Direct cache and temporary writes under `data/codex/` as needed.
- Ordinary code failures can be debugged autonomously; **infrastructure failures / permission denials should stop rather than trigger sandbox bypass**.
- Avoid detached `tmux` servers launched in short-lived `srun` steps: we observed a server disappear when the step ended. Run foreground commands for ordinary work; ask before using a durable `sbatch` script that explicitly launches the sandbox.
- The Codex app SSH connection may close when your Mac sleeps; **`salloc --no-shell` survives** until walltime, but an active app-orchestrated agent workflow need not continue. For truly durable work, design and review a Slurm batch job.
- Keep `config_files/for_home/config.toml` as a **reference**, not an automatic universal global config. In the tested app version, changing the home config while leaving only project config caused the restrictive profile to disappear in new chats. If you work on multiple projects, backing up/restoring the right global config and restarting the app worked more predictably than assuming auto-selection; verify each new chat.

## What was tested vs what is not guaranteed

| Tested successfully | Not established / limitations |
|---|---|
| Remote SSH and Codex CLI recognized | Compatibility with every Codex desktop/CLI release |
| Named restrictive profile active in app **with matching home config** | Project-only config reliably selects it in app |
| Slurm `squeue` after SSSD/MUNGE/network overrides | Other clusters use the same socket paths |
| `srun hostname` and simple Python on compute node | Automatic propagation of login sandbox through raw `srun` (it **did not**) |
| Nested sandbox blocked specific prohibited writes on compute node | An instruction/helper makes bypass impossible (it **does not**) |

## Troubleshooting cheatsheet

| Symptom | Likely next check |
|---|---|
| SSH fails | Key / agent / Duo / approved institutional authentication; `ssh -i ...` in Mac Terminal |
| "Codex CLI not installed" | `command -v codex` on cluster; remote login-shell PATH |
| Wrong permission profile / prohibited write succeeds | Active desktop app permission mode; loaded home and project configs; conflicting `sandbox_mode`; restart new chat |
| `bwrap: execvp .../codex: No such file or directory` | Custom `:root = "deny"` rule and actual runtime visibility |
| `Error creating slurm stream socket: Operation not permitted` | Command network access blocked |
| `Invalid user for SlurmUser slurm` | SSSD NSS socket (`/var/lib/sss/pipes/nss`) |
| `Munge encode failed` | MUNGE socket visibility and private `.slurm-codex.conf` `AuthInfo` path |
| No job from `squeue -n ...` | Job has expired, is pending, or has a different **full** name; use `squeue -u "$USER"` and `squeue -j <ID> -o '%j'` |
| `safe_srun.sh` cannot find `codex` | Update helper's absolute Codex binary path |
| `tmux` disappears | Use foreground `srun` or approved `sbatch`, not detached tmux in a transient job step |

## References

- [OpenAI: Remote connections](https://learn.chatgpt.com/docs/remote-connections)
- [OpenAI: CLI / standalone installer](https://learn.chatgpt.com/docs/cli)
- [OpenAI: Permissions](https://learn.chatgpt.com/docs/permissions) (custom profiles are beta)
- [OpenAI: Configuration basics](https://learn.chatgpt.com/docs/config-file/config-basic)
- [Slurm: salloc, including `--no-shell`](https://slurm.schedmd.com/salloc.html)
- [Slurm: `AuthInfo` and MUNGE socket](https://slurm.schedmd.com/slurm.conf.html)

> **Reminder:** These are operational notes about one tested Princeton environment, not an institution-approved security policy or a turnkey lab-wide deployment.
