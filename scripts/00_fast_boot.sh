#!/usr/bin/env bash
set -euo pipefail
# Fast boot on any RTX 5090 using the precompiled Infernix runtime image or tarball.
# Downloads only the locked 44.58GB model + PLE + dual LoRAs + NVIDIA Dense8 gate (~2.5 min on 2.4 Gbps).
BIN_DIR=/usr/local/bin
MODEL_DIR=/workspace/models
LOG=/workspace/infernix_serve.log

if [ ! -x "$BIN_DIR/infernix-serve" ] && [ -f /workspace/infernix-v1-linux-x64-cu134.tar.zst ]; then
  apt-get update -qq && apt-get install -y -qq zstd aria2 curl libavcodec60 libavformat60 libavutil58 libswscale7 libcurl4t64 libjpeg-turbo8
  tar --zstd -xf /workspace/infernix-v1-linux-x64-cu134.tar.zst -C /tmp/inf_pkg
  cp /tmp/inf_pkg/infernix /tmp/inf_pkg/infernix-serve /usr/local/bin/
  [ -f /tmp/inf_pkg/libpdfium.so ] && cp /tmp/inf_pkg/libpdfium.so /usr/local/lib/ && ldconfig
  chmod +x /usr/local/bin/infernix /usr/local/bin/infernix-serve
  rm -rf /tmp/inf_pkg
fi

nvidia-smi --query-gpu=name,driver_version,memory.total,power.limit,pcie.link.gen.max,pcie.link.width.max --format=csv
ldd "$BIN_DIR/infernix-serve" | grep "not found" && { echo "MISSING SHARED LIB!"; exit 1; } || echo "ldd OK"

if [ ! -f "$MODEL_DIR/Qwen4-35B-A3B-NVIDIA-NVFP4-Dense8-Infernix.infernix" ]; then
  bash /usr/local/bin/04_download_models.sh
fi

if [ ! -f /workspace/.infernix_api_key ]; then
  python3 -c 'import secrets; print("sk-inf-" + secrets.token_hex(24))' > /workspace/.infernix_api_key
  chmod 600 /workspace/.infernix_api_key
fi
API_KEY="$(cat /workspace/.infernix_api_key)"

exec "$BIN_DIR/infernix-serve" \
  "$MODEL_DIR/Qwen4-35B-A3B-NVIDIA-NVFP4-Dense8-Infernix.infernix" \
  --ngram-volume "$MODEL_DIR/Qwen4-35B-A3B-NVFP4-Infernix.ngram" \
  --lora "$MODEL_DIR/omp-v3-lora" \
  --dynamic-lora "$MODEL_DIR/abliterated-lora" \
  --ablation-gate "$MODEL_DIR/gate-v1/gate.safetensors" \
  --host 0.0.0.0 --port 8080 \
  --max-context auto --max-concurrency 8 \
  --kv-dtype int8 \
  --spec dflash2 --draft-tokens auto --lm-head-draft --ngram-draft-tokens auto \
  --preserve-thinking --tolerant-tool-calls on \
  --api-key "$API_KEY"
