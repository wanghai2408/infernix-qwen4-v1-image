# Infernix Qwen4-35B-A3B V1.0 — Precompiled Runtime Image (GHCR)

Builds a lean `nvidia/cuda:13.4.3-runtime-ubuntu24.04` image containing the precompiled `infernix` and `infernix-serve` binaries (pinned to commit `c70e33a13d8ff14451d28b6f1a4618362e97e6ae`), `libpdfium.so`, and deployment scripts — **without baking the 44.58 GB model weights into the image**.

## How to Build (Zero GPU Cost via GitHub Actions)

1. Create an empty GitHub repository (e.g. `infernix-qwen4-v1-image`). Public repo = **unlimited free Actions minutes + free public GHCR pulls** from Meshive/Vast.ai without registry credentials.
2. Push this directory to `main`:
   ```bash
   cd /Users/catalina/Documents/MetalPro/infernix_v1_deploy/ghcr_build
   git init -b main
   git add .
   git commit -m "Add CUDA 13.4 Infernix V1.0 GHCR build"
   git remote add origin https://github.com/<YOUR_USER>/<YOUR_REPO>.git
   git push -u origin main
   ```
3. Wait for the `Build & Push Infernix V1.0 Runtime Image (CUDA 13.4)` workflow to finish (GitHub Actions tab).
   - Output image: `ghcr.io/<your_user>/<your_repo>:cu134`
   - Optional: Also download the bare binary tarball (`infernix-v1-c70e33a1-linux-x64-cu134.tar.gz`) from the Actions run **Artifacts** section.
   - Make sure Package visibility in GitHub Packages is set to **Public** if you want Meshive / Vast.ai to pull it without adding a Docker login token.

## How to Run on Any RTX 5090 (Zero Recompilation)

- **Meshive**: create a custom template with image `ghcr.io/<your_user>/<your_repo>:cu134`, `min_cuda: "13.4"`, port `8080` locked, `semantic_paths: ["/workspace"]`. Inside the pod run:
  ```bash
  00_fast_boot.sh
  ```
- **Vast.ai**:
  ```bash
  vastai create instance <OFFER_ID> --image ghcr.io/<your_user>/<your_repo>:cu134 --disk 150 --ssh --direct
  ```
  Then run `00_fast_boot.sh`.
