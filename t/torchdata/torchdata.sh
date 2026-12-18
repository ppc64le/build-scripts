#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : torchdata
# Version       : v0.7.1
# Source repo   : https://github.com/pytorch/data
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2.0 or later
# Maintainer    : Vinod K <Vinod.K1@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="torchdata"
PACKAGE_VERSION="${1:-v0.7.1}"
PACKAGE_URL="https://github.com/pytorch/data"

# Pure Python package - install from PyPI wheel (py3-none-any)
NOARCH="true"

# =============================================================================
# Artifact dependencies (torch and sentencepiece have no ppc64le wheels on PyPI)
# =============================================================================
BUILD_DEPS=${BUILD_DEPS:-"openblas:v0.3.29 abseil-cpp:20240116.2 libprotobuf:v26.1 pytorch:v2.6.0 sentencepiece:v0.2.1"}

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# HELPER: install the pure-Python runtime dependencies of the artifacts
# =============================================================================
install_artifact_runtime_deps() {
    log_info "Installing pure-Python runtime dependencies of the PyTorch artifact"
    python -m pip install \
        "typing-extensions>=4.10.0" \
        filelock \
        "sympy==1.13.1" \
        networkx \
        jinja2 \
        fsspec
}

# =============================================================================
# HELPER: install PyTorch from artifact
# =============================================================================
install_pytorch() {
    local python_abi pytorch_wheel=""
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")

    log_info "Looking for PyTorch artifact wheel matching Python ABI ${python_abi}"
    if [[ -n "${PYTORCH_PREFIX:-}" ]]; then
        pytorch_wheel=$(find "${PYTORCH_PREFIX}" -name "torch-*-${python_abi}-${python_abi}-*.whl" -print 2>/dev/null | head -1)
    fi

    if [[ -z "${pytorch_wheel}" ]]; then
        log_warn "No PyTorch ${python_abi} wheel found in artifact (PYTORCH_PREFIX=${PYTORCH_PREFIX:-<unset>}) — configuring artifact paths"
        # pytorch env.sh already put the artifact site-packages on PYTHONPATH
        log_info "Verifying PyTorch is importable from the sourced artifact environment"
        if ! python -c "import torch; print('PyTorch version:', torch.__version__)"; then
            log_error "PyTorch artifact is not importable from ${PYTORCH_PREFIX:-<unset>}"
        fi
    else
        log_info "Installing PyTorch wheel from artifact: ${pytorch_wheel}"
        python -m pip install --force-reinstall --no-deps "${pytorch_wheel}"

        local pytorch_artifact_site
        pytorch_artifact_site="${PYTORCH_PREFIX}/lib/python$(python -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")/site-packages"
        log_info "Removing artifact site-packages from PYTHONPATH after wheel install: ${pytorch_artifact_site}"
        while [[ "${PYTHONPATH:-}" == "${pytorch_artifact_site}" || "${PYTHONPATH:-}" == "${pytorch_artifact_site}:"* ]]; do
            if [[ "${PYTHONPATH}" == "${pytorch_artifact_site}" ]]; then
                unset PYTHONPATH
                break
            fi
            export PYTHONPATH="${PYTHONPATH#${pytorch_artifact_site}:}"
        done
        python -c "import torch; print('PyTorch import path:', torch.__file__)"
    fi
}

# =============================================================================
# CALLBACK: pre_test — install runtime (artifact) and test dependencies
# =============================================================================
pre_test() {
    local python_abi
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")

    # PyTorch from artifact (torchdata requires torch>=2)
    install_artifact_runtime_deps
    install_pytorch

    # sentencepiece from artifact
    if [[ -z "${SENTENCEPIECE_PREFIX:-}" || ! -d "${SENTENCEPIECE_PREFIX}" ]]; then
        log_error "sentencepiece artifact is required but SENTENCEPIECE_PREFIX is invalid: ${SENTENCEPIECE_PREFIX:-<unset>}"
        log_error "Expected build order: sentencepiece -> torchdata:${PACKAGE_VERSION}"
        return 1
    fi
    log_info "Using sentencepiece from artifact: ${SENTENCEPIECE_PREFIX}"
    local spm_wheel
    spm_wheel=$(find "${SENTENCEPIECE_PREFIX}/wheels" -name "sentencepiece-*-${python_abi}-${python_abi}-*.whl" -print 2>/dev/null | head -1)
    if [[ -n "${spm_wheel}" ]]; then
        log_info "Installing sentencepiece wheel from artifact: ${spm_wheel}"
        python -m pip install --force-reinstall --no-deps "${spm_wheel}"
    else
        log_warn "sentencepiece ${python_abi} wheel not found under ${SENTENCEPIECE_PREFIX}/wheels; using artifact PYTHONPATH"
    fi
    python -c "import sentencepiece; print('sentencepiece:', sentencepiece.__file__)" || return 1

    log_info "Installing test dependencies"
    # Install test-specific dependencies
    python -m pip install pytest pytest-mock pytest-xdist pytest-timeout torchtext pyyaml expecttest portalocker
}

# =============================================================================
# CALLBACK: custom_test_command — run pytest with specific ignores
# =============================================================================
# Ignored test files (same as upstream CI, except test_s3io.py):
#   test_audio_examples.py - needs torchaudio (no ppc64le wheel); only test is already skipped upstream
#   test_text_examples.py  - needs torchtext datasets downloaded over the network
#   test_period.py         - live Google Drive/online URL tests (network-dependent, upstream runs only with ciflow/period)
#   test_s3io.py           - patches torchdata._torchdata (C++ extension, needs BUILD_S3=1); not present in pure-Python wheel
custom_test_command() {
    log_info "Running tests with specific file ignores"

    cd test
    python -m pytest \
        --ignore=test_audio_examples.py \
        --ignore=test_text_examples.py \
        --ignore=test_period.py \
        --ignore=test_s3io.py
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
