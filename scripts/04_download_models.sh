#!/usr/bin/env bash
set -euo pipefail

# Pinned V1.0 downloads (DO NOT run until Infernix build + kernel check passes!)
MODEL_DIR=/workspace/models
mkdir -p "$MODEL_DIR/omp-v3-lora" "$MODEL_DIR/abliterated-lora" "$MODEL_DIR/gate-v1"

# Download helper: fast multi-connection aria2c with resume support
dl() {
  local url="$1"
  local dir="$2"
  local out="$3"
  echo ">>> Downloading $out from $url"
  date -u
  aria2c -x 16 -s 16 -k 16M --file-allocation=none --continue=true --allow-overwrite=false --auto-file-renaming=false \
    --max-tries=10 --retry-wait=5 --summary-interval=15 --console-log-level=warn \
    -d "$dir" -o "$out" "$url"
  ls -lh "$dir/$out"
}

T0=$(date +%s)

# 1. Main model (24.02 GB) — rev aaebd8a4c321395bd7e29e81e9b246f59fbeae51
dl "https://huggingface.co/wallawalla47/Qwen4-35B-A3B-NVIDIA-NVFP4-Dense8-Infernix/resolve/aaebd8a4c321395bd7e29e81e9b246f59fbeae51/Qwen4-35B-A3B-NVIDIA-NVFP4-Dense8-Infernix.infernix" \
   "$MODEL_DIR" "Qwen4-35B-A3B-NVIDIA-NVFP4-Dense8-Infernix.infernix"

# 2. FP8 PLE n-gram volume (20.48 GB) — rev 40ea24699d6778475087e9242069c6f2396bf50d
dl "https://huggingface.co/wallawalla47/Qwen4-35B-A3B-NVFP4-Dense8-Infernix/resolve/40ea24699d6778475087e9242069c6f2396bf50d/Qwen4-35B-A3B-NVFP4-Infernix.ngram" \
   "$MODEL_DIR" "Qwen4-35B-A3B-NVFP4-Infernix.ngram"

# 3. NVIDIA Dense8 corresponding dynamic ablation gate — rev aaebd8a4c321395bd7e29e81e9b246f59fbeae51
dl "https://huggingface.co/wallawalla47/Qwen4-35B-A3B-NVIDIA-NVFP4-Dense8-Infernix/resolve/aaebd8a4c321395bd7e29e81e9b246f59fbeae51/ablation/gate-v1/gate.safetensors" \
   "$MODEL_DIR/gate-v1" "gate.safetensors"

# 4. OMP V3 coding LoRA (PEFT) — rev 06c6afa80e7f9954ed7d77d15aad0127a3293833
dl "https://huggingface.co/wolfiesch/Qwen4-35B-A3B-omp-v3-lora/resolve/06c6afa80e7f9954ed7d77d15aad0127a3293833/adapter_config.json" \
   "$MODEL_DIR/omp-v3-lora" "adapter_config.json"
dl "https://huggingface.co/wolfiesch/Qwen4-35B-A3B-omp-v3-lora/resolve/06c6afa80e7f9954ed7d77d15aad0127a3293833/adapter_model.safetensors" \
   "$MODEL_DIR/omp-v3-lora" "adapter_model.safetensors"

# 5. Abliterated LoRA (Rank 2, PEFT) — rev e0c63afc5012c659a1ddd3170a775c9b87c9adaa
dl "https://huggingface.co/JoseCarlosGarcia95/Qwen4-35B-A3B-Abliterated-LoRA/resolve/e0c63afc5012c659a1ddd3170a775c9b87c9adaa/adapter_config.json" \
   "$MODEL_DIR/abliterated-lora" "adapter_config.json"
dl "https://huggingface.co/JoseCarlosGarcia95/Qwen4-35B-A3B-Abliterated-LoRA/resolve/e0c63afc5012c659a1ddd3170a775c9b87c9adaa/adapter_model.safetensors" \
   "$MODEL_DIR/abliterated-lora" "adapter_model.safetensors"
dl "https://huggingface.co/JoseCarlosGarcia95/Qwen4-35B-A3B-Abliterated-LoRA/resolve/e0c63afc5012c659a1ddd3170a775c9b87c9adaa/abliteration_meta.json" \
   "$MODEL_DIR/abliterated-lora" "abliteration_meta.json" || true

T1=$(date +%s)
echo "=== DOWNLOAD COMPLETE in $((T1-T0))s ==="
du -sh "$MODEL_DIR" "$MODEL_DIR"/*
df -h /workspace
echo "=== CHECK ADAPTER CONFIGS ==="
cat "$MODEL_DIR/omp-v3-lora/adapter_config.json"
echo "---"
cat "$MODEL_DIR/abliterated-lora/adapter_config.json"
