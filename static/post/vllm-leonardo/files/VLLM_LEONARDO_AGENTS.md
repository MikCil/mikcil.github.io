# Running vLLM on CINECA Leonardo Booster: instructions for coding agents

Give this file to a coding agent (Claude Code, Codex, Cursor, ...) that writes or
runs vLLM jobs on Leonardo. It describes a verified set-up (vLLM 0.29.0,
Qwen3.8-27B, November 2026) and the rules the agent must follow. Source:
https://mikcil.github.io (post "Fast vLLM servers on Leonardo").

## Ask the user first

- Before submitting any GPU job: it spends the project's budget. Say which
  partition, QoS, nodes, GPUs and wall time, and the GPU-hours this reserves.
- Before deleting anything on `$FAST` or `$WORK` (shared by the whole project).
- Which project account to charge (`--account=...`). Never guess it.

## Hard rules

1. **Login nodes are for editing, submitting and small copies only.** Every
   process there is killed after 10 minutes of CPU time. Never create a venv,
   `pip install`, download weights or start vLLM on a login node. Use
   `lrd_all_serial` jobs (CPU only, up to 4 h, not charged to the GPU budget)
   or CINECA's data-mover nodes for large transfers.
2. **No unpacked Python environments on Lustre** (`$HOME`, `$WORK`, `$FAST`,
   `$SCRATCH` are all Lustre). A vLLM venv has ~84,000 files; importing from
   it takes minutes and loads the shared metadata servers. Store the venv as
   ONE uncompressed tar on `$FAST` and unpack it into `/dev/shm` inside the job.
3. **`/dev/shm` is RAM shared by every job on the node.** Use a per-job folder
   (`/dev/shm/$USER-$SLURM_JOB_ID`), delete it in a `trap ... EXIT TERM INT`,
   and request enough `--mem`: the 11 GB venv and each server's ~45 GB of
   process memory (Qwen3.8-27B) count against the job's limit. Half node:
   `--mem=240G`; full node: `--mem=480G`. Never `--mem=32G` for vLLM.
4. **Serve on `--host 127.0.0.1` only.** Clients run inside the same job. Do
   not expose ports or run services for other users.
5. **Secrets.** Never write a Hugging Face token into a script, a log or
   `$FAST`. Gated models: the user runs `hf auth login` on a login node; the
   token stays in `~/.cache/huggingface`.
6. **Quota.** `$FAST` is 1 TB per project, fixed, no backup. Check with
   `lfs quota -h -p $(lfs project -d $FAST | awk '{print $1}') $FAST` before
   staging models. `$SCRATCH` files unused for 40 days are deleted; never
   `touch` files to dodge the purge (CINECA monitors this).
7. **Release GPUs.** End the job when the client is done. Do not keep an idle
   server alive "just in case".

## Layout (default `RUNTIME=$FAST/vllm-runtime`)

```
$RUNTIME/venv-vllm-0.29.0.tar          one file, 11 GB (built by build_venv.slurm)
$RUNTIME/models/<org>--<name>/         HF snapshot at a pinned revision (download_model.slurm)
$RUNTIME/cache/vllm/                   VLLM_CACHE_ROOT (torch.compile cache)
$RUNTIME/hf-cache/                     HF_HOME for offline jobs
```

## Steps

1. `sbatch --account=<P> build_venv.slurm` (from the folder that holds
   `requirements-vllm-0.29.0.txt`). Builds on node-local disk, writes the tar.
   About 5 minutes.
2. `MODEL=org/name REVISION=<sha> sbatch --account=<P> download_model.slurm`.
3. Start from `serve_vllm.slurm` for GPU jobs. Required pieces:
   - `module purge; module load gcc/12.2.0 python/3.11.7 cuda/12.2` (the venv's
     `bin/python` is a symlink to this module's interpreter);
   - `tar -C /dev/shm/$USER-$SLURM_JOB_ID -xf $RUNTIME/venv-vllm-0.29.0.tar`,
     then `export PATH=<venv>/bin:$PATH` and call `python -m vllm...`;
   - `--safetensors-load-strategy eager` (the default lazy mmap does random
     reads over Lustre: 42-619 s measured, against 85 s eager);
   - `HF_HUB_OFFLINE=1 TRANSFORMERS_OFFLINE=1`, `VLLM_CACHE_ROOT` and
     `XDG_CACHE_HOME` on `$RUNTIME`, `VLLM_USE_FLASHINFER_SAMPLER=0`,
     `VLLM_ENGINE_READY_TIMEOUT_S=1500`;
   - poll `http://127.0.0.1:<port>/v1/models` until it answers, and fail fast
     if the server process exits.
4. Full node: unpack once, start one server per GPU group with its own
   `CUDA_VISIBLE_DEVICES` and port (TP=2: GPUs `0,1` and `2,3`). Multi-node:
   `srun --ntasks-per-node=1 bash node.sh`, one unpack per node.

## Queues on the Booster (`--partition=boost_usr_prod`)

| QoS | Limits | Use for |
|---|---|---|
| `boost_qos_dbg` | 30 min, max 8 nodes, 2 jobs per user | tests, short runs; `sbatch --test-only` works |
| `normal` (no `--qos`) | 24 h, max 64 nodes | medium jobs (long single-node jobs can queue for days) |
| `boost_qos_bprod` | 24 h, 65 to 256 full nodes | large sharded runs; `--test-only` does not work |

## Expected numbers (Qwen3.8-27B, TP=2, half node)

- Unpack: ~7 s. `import torch, vllm`: ~3 s. First vLLM log line: <30 s after launch.
- Weights: ~80-85 s. torch.compile: ~50 s. Ready: ~4.5-5 min after job start.
- If the first vLLM log line takes minutes, something is importing from Lustre.

## Gotchas

- `set -euo pipefail` plus a `grep` that finds nothing exits the job silently.
  Guard such loops with `|| true`.
- Console scripts in the venv (`hf`, `ninja`, ...) keep the build path in their
  shebang; rewrite line 1 with `sed` after unpacking if you call them by name.
- The plain PyPI `vllm` wheel targets CUDA 13 and fails on Leonardo's driver;
  use the `+cu129` wheel pinned in `requirements-vllm-0.29.0.txt`.
- The compile cache key includes the model path: moving the model forces a
  recompile (~50 s).
- `lrd_all_serial` gives 10 GB of local `$TMPDIR` by default; request
  `--gres=tmpfs:30g` to unpack or build the venv there.
- `find`/`grep` across a venv on Lustre takes minutes; inspect the tar listing.
