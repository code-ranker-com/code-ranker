# Multi-arch image. Pulls the pre-built binary from the corresponding
# GitHub Release (built by cargo-dist) — avoids re-compiling inside Docker.
#
# Runtime base is `gcr.io/distroless/cc-debian12` (~25 MB) because
# rust-analyzer (the `ra_ap_*` crates that power the semantic stage)
# is officially supported only against glibc. That rules out
# musl-based images (alpine, scratch). Distroless cc gives us glibc +
# libstdc++ + ca-certs with no shell or package manager — small surface,
# easy to scan.
#
# Build:
#   docker buildx build --platform linux/amd64,linux/arm64 \
#     --build-arg VERSION=0.1.0-alpha.8 -t fedoroff/code-ranker .

FROM debian:bookworm-slim@sha256:7b140f374b289a7c2befc338f42ebe6441b7ea838a042bbd5acbfca6ec875818 AS downloader

ARG VERSION
ARG TARGETARCH

RUN apt-get update && \
    apt-get install -y --no-install-recommends curl xz-utils ca-certificates && \
    rm -rf /var/lib/apt/lists/*

RUN case "$TARGETARCH" in \
      amd64) RUST_ARCH=x86_64-unknown-linux-gnu ;; \
      arm64) RUST_ARCH=aarch64-unknown-linux-gnu ;; \
      *) echo "unsupported TARGETARCH=$TARGETARCH" && exit 1 ;; \
    esac && \
    curl -fsSL "https://github.com/code-ranker-com/code-ranker/releases/download/v${VERSION}/code-ranker-${RUST_ARCH}.tar.xz" | tar -xJC /tmp && \
    install -m 0755 "/tmp/code-ranker-${RUST_ARCH}/code-ranker" /usr/local/bin/code-ranker

FROM gcr.io/distroless/cc-debian12:latest@sha256:e8e7ee4b8b106d4c5fde9e422a321b2b8a2d5cca546c97adcce927f3e1d36e36

LABEL org.opencontainers.image.source="https://github.com/code-ranker-com/code-ranker"
LABEL org.opencontainers.image.description="Polyglot structural-analysis platform"
LABEL org.opencontainers.image.licenses="Apache-2.0"

COPY --from=downloader /usr/local/bin/code-ranker /usr/local/bin/code-ranker

ENTRYPOINT ["/usr/local/bin/code-ranker"]
