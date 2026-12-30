#!/usr/bin/env bash
set -euo pipefail

MODEL_DIR=/workspace/models
BIN=/workspace/build/apps/infernix-serve
LOG=/workspace/infernix_serve.log

# Generate API key if not already present (NEVER expose unauthenticated)
if [ ! -f /workspace/.infernix_api_key ]; then
  python3 -c 'import secrets; print("sk-inf-" + secrets.token_hex(24))' > /workspace/.infernix_api_key
  chmod 600 /workspace/.infernix_api_key
fi
API_KEY="$(cat /workspace/.infernix_api_key)"

# Detect exact API key flag supported by this Infernix revision
HELP="$("$BIN" --help 2>&1 || true)"
AUTH_ARGS=""
if echo "$HELP" | grep -q -- "--api-key"; then
  AUTH_ARGS="--api-key $API_KEY"
  echo "Using --api-key authentication"
else
  echo "WARNING: --api-key flag not found in infernix-serve --help; relying on Meshive locked HTTPS port + checking env vars"
fi

# Stop any previous instance cleanly (exact binary name so pkill never kills this shell!)
pkill -x infernix-serve 2>/dev/null || true
sleep 2

# Launch locked V1.0 configuration
nohup "$BIN" \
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
  $AUTH_ARGS \
  > "$LOG" 2>&1 &

PID=$!
echo "$PID" > /workspace/infernix_serve.pid
echo "Started infernix-serve PID=$PID, waiting for /v1/models..."

for i in $(seq 1 90); do
  if ! kill -0 "$PID" 2>/dev/null; then
    echo "FAILED: infernix-serve exited early!"
    tail -n 80 "$LOG"
    exit 1
  fi
  CODE="$(curl -sS -o /dev/null -w "%{http_code}" -H "Authorization: Bearer $API_KEY" http://127.0.0.1:8080/v1/models || echo 000)"
  if [ "$CODE" = "200" ]; then
    echo "READY after $((i*3))s! (HTTP 200)"
    tail -n 45 "$LOG"
    exit 0
  fi
  sleep 3
done

echo "TIMEOUT waiting for server!"
tail -n 80 "$LOG"
exit 2
