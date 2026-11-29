#!/bin/bash
# Download one Hugging Face model snapshot to $FAST, pinned to a revision.
#
# CPU-only job on lrd_all_serial. Login nodes stop any process after 10 minutes
# of CPU time, which a 50 GB download can exceed. For very large transfers,
# CINECA also offers dedicated data-mover nodes (see their storage docs).
#
# Usage:
#   MODEL=Qwen/Qwen3.8-27B REVISION=<commit sha> \
#     sbatch --account=<YOUR_PROJECT> download_model.slurm
#
# Gated models (e.g. Gemma): accept the licence on the Hub, then run
# `hf auth login` once on a login node. The token stays in your private
# ~/.cache/huggingface; never write it into a script or into $FAST.
#SBATCH --job-name=download-model
#SBATCH --partition=lrd_all_serial
#SBATCH --cpus-per-task=4
#SBATCH --mem=24G
#SBATCH --gres=tmpfs:30g
#SBATCH --time=04:00:00
#SBATCH --output=%x-%j.out

set -euo pipefail
stamp() { echo "[$(date -Is)] $*"; }
module purge
module load gcc/12.2.0 python/3.11.7 cuda/12.2

: "${MODEL:?set MODEL=org/name}"
: "${REVISION:?set REVISION to a commit sha from the model page}"
RUNTIME=${RUNTIME:-$FAST/vllm-runtime}
NAME=venv-vllm-0.29.0
DIR="${RUNTIME}/models/${MODEL/\//--}"
LOCAL=${TMPDIR:-/tmp}/${USER}-dl-${SLURM_JOB_ID}
trap 'rm -rf "${LOCAL}"' EXIT

# Borrow the `hf` command from the packed venv (unpacked on node-local disk).
mkdir -p "${LOCAL}" "${RUNTIME}/models"
tar -C "${LOCAL}" -xf "${RUNTIME}/${NAME}.tar"
# Console scripts still point at the interpreter of the build directory.
sed -i "1s|^#!.*|#!${LOCAL}/${NAME}/bin/python|" "${LOCAL}/${NAME}/bin/hf"
HF="${LOCAL}/${NAME}/bin/hf"
export HF_HUB_DISABLE_TELEMETRY=1

stamp "download ${MODEL}@${REVISION} -> ${DIR}"
${HF} download "${MODEL}" --revision "${REVISION}" --local-dir "${DIR}" --max-workers 8
${HF} models info "${MODEL}" --revision "${REVISION}" --format json > "${DIR}.hub-info.json"

# Every shard listed in the index must be there.
"${LOCAL}/${NAME}/bin/python" - "${DIR}" <<'PY'
import json, os, sys
d = sys.argv[1]
idx = os.path.join(d, "model.safetensors.index.json")
files = set(json.load(open(idx))["weight_map"].values()) if os.path.exists(idx) else {"model.safetensors"}
missing = sorted(f for f in files if not os.path.exists(os.path.join(d, f)))
if missing:
    raise SystemExit(f"missing shards: {missing}")
print("all", len(files), "weight shards present")
PY
du -sh "${DIR}"
stamp "done"
