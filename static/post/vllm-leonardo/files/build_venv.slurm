#!/bin/bash
# Build the vLLM virtual environment once and store it on $FAST as ONE tar file.
#
# CPU-only job on lrd_all_serial (no GPU budget). The venv is built on the
# node's local disk, so its ~84,000 small files never touch Lustre; only the
# finished tar is written to $FAST. GPU jobs then unpack it into /dev/shm
# (see serve_vllm.slurm).
#
# Usage (from the folder holding requirements-vllm-0.29.0.txt):
#         sbatch --account=<YOUR_PROJECT> build_venv.slurm
#         DEST=/some/other/dir sbatch --account=<YOUR_PROJECT> build_venv.slurm
#SBATCH --job-name=build-vllm-venv
#SBATCH --partition=lrd_all_serial
#SBATCH --cpus-per-task=4
#SBATCH --mem=30G
#SBATCH --gres=tmpfs:30g
#SBATCH --time=02:00:00
#SBATCH --output=%x-%j.out

set -euo pipefail
T0=$(date +%s)
stamp() { echo "[$(date -Is)] +$(( $(date +%s) - T0 ))s $*"; }

# The venv's bin/python is a symlink to this module's interpreter, so every
# job that uses the venv must load the same three modules.
module purge
module load gcc/12.2.0 python/3.11.7 cuda/12.2

NAME=venv-vllm-0.29.0
DEST=${DEST:-$FAST/vllm-runtime}           # where the tar is stored
# Node-local disk; --gres=tmpfs above raises it from the default 10 GB.
BUILD=${TMPDIR:-/tmp}/${USER}-build-${SLURM_JOB_ID}
mkdir -p "${BUILD}" "${DEST}"
trap 'rm -rf "${BUILD}"' EXIT

stamp "create venv in ${BUILD}"
python -m venv "${BUILD}/${NAME}"
PY="${BUILD}/${NAME}/bin/python"

# Install the exact package set that was verified on Leonardo's GPUs
# (requirements-vllm-0.29.0.txt, a `pip freeze`). It pins the CUDA 12.9 build
# of vLLM by URL and checksum: a plain `pip install vllm==0.29.0` pulls the
# CUDA 13 variant, which does not run on Leonardo's GPU driver.
REQS=${REQS:-${SLURM_SUBMIT_DIR}/requirements-vllm-0.29.0.txt}
stamp "install $(basename "${REQS}")"
"${PY}" -m pip install --quiet -r "${REQS}" \
  --extra-index-url "https://download.pytorch.org/whl/cu129"

stamp "import check"
"${PY}" -c "import torch, vllm; print('vllm', vllm.__version__, 'torch', torch.__version__)"
"${PY}" -m pip freeze > "${DEST}/${NAME}.freeze.txt"

stamp "pack $(find "${BUILD}/${NAME}" | wc -l) entries, $(du -sh "${BUILD}/${NAME}" | cut -f1)"
tar -C "${BUILD}" -cf "${DEST}/${NAME}.tar.partial" "${NAME}"
mv "${DEST}/${NAME}.tar.partial" "${DEST}/${NAME}.tar"
ls -lh "${DEST}/${NAME}.tar"
stamp "done"
