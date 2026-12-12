FROM python:3.14.11-alpine3.24@sha256:b2b27d69687bdc7f560d17c3dd9b588d944aea91d665389bd8ca80d2dd11d6fa AS base
RUN apk add --no-cache \
        busybox=1.37.0-r32 \
        busybox-binsh=1.37.0-r32 \
        ssl_client=1.37.0-r32 \
        libcrypto3=3.5.10-r0 \
        libssl3=3.5.10-r0

FROM base AS builder
WORKDIR /app
RUN python -m venv .venv && .venv/bin/pip install --no-cache-dir pip==26.3.1
COPY        pyproject.toml /app/
COPY        src/ /app/src/
# A C toolchain is enough for dependencies without a wheel for the target
# platform (e.g. PyYAML); no Rust/C++ dependency is left since kubernetes 35.
RUN apk add --no-cache \
        gcc=15.2.0-r5 \
        musl-dev=1.2.6-r3 && \
    .venv/bin/pip install --no-cache-dir . && \
    find /app/.venv \( -type d -a -name test -o -name tests \) -o \( -type f -a -name '*.pyc' -o -name '*.pyo' \) -exec rm -rf '{}' \+


FROM base
LABEL org.opencontainers.image.source=https://github.com/kiwigrid/k8s-sidecar
LABEL org.opencontainers.image.description="K8s sidecar image to collect configmaps and secrets as files"
LABEL org.opencontainers.image.licenses=MIT
ENV         PYTHONUNBUFFERED=1
WORKDIR /app
COPY --from=builder /app/.venv ./.venv
ENV PATH="/app/.venv/bin:$PATH"
# Use the nobody user's numeric UID/GID to satisfy MustRunAsNonRoot PodSecurityPolicies
# https://kubernetes.io/docs/concepts/policy/pod-security-policy/#users-and-groups
USER        65534:65534
ENTRYPOINT  [ "python", "-u", "-m", "sidecar" ]
