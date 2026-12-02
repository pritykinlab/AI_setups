#!/usr/bin/env bash
# RECONSTRUCTED EXAMPLE, not a byte-for-byte copy of the original helper.
# Edit ROOT, JOB_NAME, PROFILE, CODEX_BIN, and STEP_CPUS for your own cluster.
# Use only after verifying that the compute-node Codex sandbox enforces permissions.
set -euo pipefail

ROOT="/Genomics/pritykinlab/jonathan/cancer-xenium-analysis"
JOB_NAME="codex-cancerln"
PROFILE="cancerln-restricted"
CODEX_BIN="/Genomics/argo/users/jm4859/.codex/packages/standalone/releases/0.161.0-x86_64-unknown-linux-musl/bin/codex"
STEP_CPUS=1  # Proven lightweight step. Raise only within a suitably sized allocation.
export SLURM_CONF="$ROOT/.slurm-codex.conf"

if (( $# == 0 )); then
  echo "Usage: $0 COMMAND [ARGS...]" >&2
  exit 2
fi
if [[ ! -x "$CODEX_BIN" ]]; then
  echo "Codex executable not found at: $CODEX_BIN" >&2
  exit 1
fi
if [[ ! -r "$SLURM_CONF" ]]; then
  echo "Slurm client config not readable: $SLURM_CONF" >&2
  exit 1
fi

# Exactly one matching RUNNING allocation for this user.
JOB_ID="$(squeue -h -u "$USER" -n "$JOB_NAME" -t R -o '%i')"
if [[ ! "$JOB_ID" =~ ^[0-9]+$ ]]; then
  echo "Expected exactly one running allocation '$JOB_NAME', got: $JOB_ID" >&2
  exit 1
fi

# Critically, start a SECOND filesystem sandbox on the compute node.
exec srun --jobid="$JOB_ID" --overlap --gres=none --mem=0 \
  --cpus-per-task="$STEP_CPUS" -N1 -n1 \
  "$CODEX_BIN" sandbox -P "$PROFILE" -C "$ROOT" -- "$@"
