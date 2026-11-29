#!/bin/bash
# Start one vLLM server for Qwen3.8-27B on half a Leonardo Booster node
# (2 x A100 64 GB, tensor parallel 2), wait until it answers, send one test
# request, then run your own client against it.
#
#   1. The venv is unpacked from ONE tar on $FAST into /dev/shm (RAM): ~7 s.
#   2. Python imports then read RAM, not Lustre: seconds instead of minutes.
#   3. Weights are read from $FAST in large sequential chunks (eager loading).
#   4. The torch.compile cache lives on $FAST and is reused by later jobs.
#
# Usage:  sbatch --account=<YOUR_PROJECT> serve_vllm.slurm
# Built with: build_venv.slurm, download_model.slurm
#SBATCH --job-name=vllm-qwen
#SBATCH --partition=boost_usr_prod
#SBATCH --qos=boost_qos_dbg
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=16
#SBATCH --gres=gpu:2
#SBATCH --mem=240G
#SBATCH --time=00:30:00
#SBATCH --output=%x-%j.out

set -euo pipefail
T0=$(date +%s)
stamp() { echo "[$(date -Is)] +$(( $(date +%s) - T0 ))s $*"; }

module purge
module load gcc/12.2.0 python/3.11.7 cuda/12.2

RUNTIME=${RUNTIME:-$FAST/vllm-runtime}
NAME=venv-vllm-0.29.0
LOCAL=/dev/shm/${USER}-${SLURM_JOB_ID}       # per-job folder in RAM
VENV=${LOCAL}/${NAME}
MODEL_DIR=${RUNTIME}/models/Qwen--Qwen3.8-27B
PORT=${PORT:-18000}
SERVER_LOG=vllm-${SLURM_JOB_ID}.log

# /dev/shm is shared by every job on the node and survives the job if you do
# not clean it: always remove your folder, whatever happens.
cleanup() {
  [[ -n "${SERVER_PID:-}" ]] && kill "${SERVER_PID}" 2>/dev/null && wait "${SERVER_PID}" 2>/dev/null
  rm -rf "${LOCAL}"
}
trap cleanup EXIT TERM INT

stamp "unpack venv into ${LOCAL}"
mkdir -p "${LOCAL}"
tar -C "${LOCAL}" -xf "${RUNTIME}/${NAME}.tar"
# Console scripts (hf, ninja, ...) still point at the build directory's
# interpreter. Not needed for `python -m vllm`, but harmless and cheap.
for f in "${VENV}"/bin/*; do
  [[ -f "${f}" ]] && head -c 200 "${f}" | head -1 | grep -q "^#!.*/${NAME}/bin/python" \
    && sed -i "1s|^#!.*|#!${VENV}/bin/python|" "${f}"
done || true   # grep returns 1 on no match; without this, set -e ends the job
export VIRTUAL_ENV="${VENV}" PATH="${VENV}/bin:${PATH}"
stamp "venv ready"

export HF_HOME=${RUNTIME}/hf-cache HF_HUB_OFFLINE=1 TRANSFORMERS_OFFLINE=1
export VLLM_CACHE_ROOT=${RUNTIME}/cache/vllm XDG_CACHE_HOME=${RUNTIME}/cache
export VLLM_USE_FLASHINFER_SAMPLER=0      # its JIT needs nvcc 12.9; the module is 12.2
export VLLM_ENGINE_READY_TIMEOUT_S=1500   # default 600 s is tight for big jobs
export TOKENIZERS_PARALLELISM=false PYTHONUNBUFFERED=1 OMP_NUM_THREADS=8
mkdir -p "${HF_HOME}" "${VLLM_CACHE_ROOT}"

stamp "launch vLLM"
python -m vllm.entrypoints.openai.api_server \
  --model "${MODEL_DIR}" \
  --served-model-name Qwen/Qwen3.8-27B \
  --host 127.0.0.1 --port "${PORT}" \
  --dtype bfloat16 \
  --tensor-parallel-size 2 \
  --max-model-len 65536 \
  --max-num-seqs 48 \
  --gpu-memory-utilization 0.90 \
  --reasoning-parser qwen3 \
  --default-chat-template-kwargs '{"enable_thinking":true}' \
  --limit-mm-per-prompt '{"image":0,"video":0,"audio":0}' \
  --safetensors-load-strategy eager \
  > "${SERVER_LOG}" 2>&1 &
SERVER_PID=$!

until curl --silent --fail "http://127.0.0.1:${PORT}/v1/models" >/dev/null; do
  if ! kill -0 "${SERVER_PID}" 2>/dev/null; then
    stamp "vLLM exited during start-up"; tail -40 "${SERVER_LOG}"; exit 1
  fi
  sleep 5
done
stamp "server ready"

curl --silent --show-error --max-time 300 "http://127.0.0.1:${PORT}/v1/chat/completions" \
  -H 'Content-Type: application/json' \
  -d '{"model":"Qwen/Qwen3.8-27B","messages":[{"role":"user","content":"What is the capital of Italy? Answer in one word."}],"max_tokens":32,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}'
echo
stamp "test request done"

# Your work goes here, for example:
#   python my_client.py --base-url "http://127.0.0.1:${PORT}/v1"
# When this script ends, the trap stops the server and empties /dev/shm.
