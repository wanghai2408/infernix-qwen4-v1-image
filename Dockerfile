# syntax=docker/dockerfile:1
# Multi-stage lean runtime image for Infernix Qwen4-35B-A3B V1.0 (RTX 5090 / sm_120a)
# Models (~44.58 GB) are NOT baked into the image — downloaded independently at boot via 04_download_models.sh.
ARG CUDA_VERSION=13.4.3

FROM docker.io/nvidia/cuda:${CUDA_VERSION}-devel-ubuntu24.04 AS build

ARG DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      cmake \
      libavcodec-dev \
      libavformat-dev \
      libavutil-dev \
      libcurl4-openssl-dev \
      libjpeg-turbo8-dev \
      libswscale-dev \
      ninja-build \
      pkg-config \
    && rm -rf /var/lib/apt/lists/*

# Exact PDFium binary & SHA-256 pinned by upstream Infernix Dockerfile
ADD --checksum=sha256:384ab5c51882408a143a21f9c14dcd2caf1f75280ae41c554d0489b46c3dba9f \
    https://github.com/bblanchon/pdfium-binaries/releases/download/chromium%2F8152/pdfium-linux-x64.tgz /tmp/pdfium.tgz
RUN mkdir -p /opt/pdfium && tar -xzf /tmp/pdfium.tgz -C /opt/pdfium && rm /tmp/pdfium.tgz

WORKDIR /src
COPY infernix-src/ .

ARG INFERNIX_BUILD_ID
RUN test -n "$INFERNIX_BUILD_ID" || { echo "Missing INFERNIX_BUILD_ID" >&2; exit 1; } \
    && cmake -S . -B /build -G Ninja \
        -DCMAKE_BUILD_TYPE=Release \
        -DINFERNIX_BUILD_APPS=ON \
        -DBUILD_TESTING=OFF \
        -DINFERNIX_BUILD_BENCHMARKS=OFF \
        -DPDFIUM_ROOT=/opt/pdfium \
    && cmake --build /build --parallel --target infernix infernix-serve \
    && grep -qaF -- "$INFERNIX_BUILD_ID" /build/apps/infernix \
    && grep -qaF -- "$INFERNIX_BUILD_ID" /build/apps/infernix-serve

FROM docker.io/nvidia/cuda:${CUDA_VERSION}-runtime-ubuntu24.04

ARG DEBIAN_FRONTEND=noninteractive
ARG INFERNIX_BUILD_ID
LABEL org.opencontainers.image.title="infernix-qwen4-v1-runtime" \
      org.opencontainers.image.revision="$INFERNIX_BUILD_ID" \
      org.opencontainers.image.source="https://github.com/Wallawalla47/Infernix"

RUN apt-get update && apt-get install -y --no-install-recommends \
      aria2 \
      ca-certificates \
      curl \
      libavcodec60 \
      libavformat60 \
      libavutil58 \
      libcurl4t64 \
      libjpeg-turbo8 \
      libswscale7 \
      python3 \
    && rm -rf /var/lib/apt/lists/*

COPY --from=build /build/apps/infernix /usr/local/bin/infernix
COPY --from=build /build/apps/infernix-serve /usr/local/bin/infernix-serve
COPY --from=build /opt/pdfium/lib/libpdfium.so /usr/local/lib/libpdfium.so
COPY --from=build /opt/pdfium/LICENSE /usr/local/share/doc/pdfium/pdfium-binaries-LICENSE.txt
COPY --from=build /opt/pdfium/licenses /usr/local/share/doc/pdfium
COPY scripts/ /usr/local/bin/
COPY versions_lock.json /etc/infernix/versions_lock.json
RUN chmod +x /usr/local/bin/infernix /usr/local/bin/infernix-serve /usr/local/bin/*.sh \
    && ldconfig

WORKDIR /workspace
EXPOSE 8080
STOPSIGNAL SIGTERM

CMD ["sleep", "infinity"]
