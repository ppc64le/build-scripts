FROM registry.access.redhat.com/ubi9/ubi:9.8 AS builder

ARG PACKAGE_VERSION=v1.111.0
ARG PACKAGE_URL=https://github.com/BerriAI/litellm
ARG IBM_WHEEL_INDEX=https://wheels.developerfirst.ibm.com/ppc64le/linux

RUN dnf update -y && \
    dnf upgrade -y && \
    dnf install -y --allowerasing --nodocs --setopt=install_weak_deps=0 \
        git gcc gcc-c++ gcc-toolset-13 make cmake \
        python3.12 python3.12-pip python3.12-devel \
        libsndfile openssl openssl-devel libffi libffi-devel \
        sqlite sqlite-devel pkgconf-pkg-config wget curl && \
    dnf clean all

# Rust toolchain (required by litellm Rust extension and C-extension deps)
RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal
ENV PATH="/root/.cargo/bin:${PATH}"

# maturin==1.15.0 is the exact version pinned in pyproject.toml [build-system]
RUN source /opt/rh/gcc-toolset-13/enable && \
    python3.12 -m pip install --upgrade pip && \
    python3.12 -m venv /opt/venv && \
    /opt/venv/bin/pip install --upgrade pip setuptools wheel build cffi "maturin==1.15.0" setuptools-rust
ENV PATH="/opt/venv/bin:${PATH}"
ENV VIRTUAL_ENV="/opt/venv"

# Clone (shallow), apply patch, build wheel, install ppc64le extras
COPY litellm_v1.111.0_ubi_9.8.patch /tmp/litellm.patch
RUN git clone --depth 1 --branch "${PACKAGE_VERSION}" "${PACKAGE_URL}" /build/litellm && \
    git -C /build/litellm submodule update --init --depth 1 && \
    git -C /build/litellm apply /tmp/litellm.patch && \
    rm -rf /build/litellm/.git /tmp/litellm.patch

RUN source /opt/rh/gcc-toolset-13/enable && \
    cd /build/litellm && pip install . --no-build-isolation && \
    # ppc64le-specific binary wheels (unavailable on PyPI for ppc64le)
    # polars-runtime-32 omitted — polars is not imported at proxy startup (optional analytics dep)
    pip install numpy pynacl uvloop orjson \
        --index-url "${IBM_WHEEL_INDEX}" \
        --extra-index-url https://pypi.org/simple && \
    pip install "litellm[proxy]"

# Strip build artefacts — keep *.dist-info (required by importlib.metadata and entry points)
RUN find /opt/venv -type d -name "__pycache__" -exec rm -rf {} + 2>/dev/null || true && \
    find /opt/venv -type f \( -name "*.pyo" -o -name "*.pyc" \) -delete && \
    find /opt/venv -type f -name "*.h" -delete && \
    find /opt/venv -type f -name "*.a" -delete && \
    # polars is an optional analytics dep — not imported at proxy startup; drop it and its 1.5GB native runtime
    pip uninstall -y polars polars-runtime-32 2>/dev/null || true && \
    rm -rf /opt/venv/lib/python3.12/site-packages/_polars_runtime_32 \
            /opt/venv/lib/python3.12/site-packages/polars \
            /opt/venv/lib/python3.12/site-packages/polars-*.dist-info && \
    # remove pip, setuptools, node_modules — not needed at runtime
    pip uninstall -y pip setuptools 2>/dev/null || true && \
    rm -rf /opt/venv/lib/python3.12/site-packages/node_modules && \
    rm -rf /root/.cargo /root/.rustup /build /tmp/* /root/.cache

FROM registry.access.redhat.com/ubi9/ubi-minimal

LABEL name="litellm" \
      version="v1.111.0" \
      maintainer="amit.kumar282@ibm.com" \
      summary="LiteLLM - call 100+ LLMs using the OpenAI format." \
      description="LiteLLM is a lightweight proxy and SDK that lets you call Anthropic, OpenAI, Cohere, Hugging Face, Replicate and many other providers using a single OpenAI-compatible interface."

RUN microdnf update -y && \
    microdnf install -y --nodocs --setopt=install_weak_deps=0 \
        python3.12 libsndfile openssl libffi sqlite ca-certificates shadow-utils && \
    microdnf clean all

RUN groupadd --gid 1000 litellm && \
    adduser --uid 1000 --system -g litellm litellm && \
    usermod -a -G root litellm

COPY --from=builder /opt/venv /opt/venv

ENV PATH="/opt/venv/bin:${PATH}"
ENV VIRTUAL_ENV="/opt/venv"

RUN mkdir -p /app/config /app/logs && \
    chown -R litellm:litellm /app && \
    chgrp -R 0 /app && chmod -R g+rwX /app

WORKDIR /app

EXPOSE 4000

# Sanity check
RUN /opt/venv/bin/python -c "import importlib.metadata; print('litellm version:', importlib.metadata.version('litellm'))"

HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:4000/health/liveliness')" || exit 1

USER litellm

ENTRYPOINT ["litellm"]
CMD ["--port", "4000", "--telemetry", "False"]
