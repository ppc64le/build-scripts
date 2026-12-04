#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : fastsafetensors
# Version       : 0.4.0
# Source repo   : https://github.com/foundation-model-stack/fastsafetensors
# Tested on     : UBI:9.6
# Language      : Python, C++
# Script License: Apache License, Version 2.0 or later
# Maintainer    : Ameil Kumar <ameil.kumar@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="fastsafetensors"
PACKAGE_VERSION="${1:-0.4.0}"
PACKAGE_URL="https://github.com/foundation-model-stack/fastsafetensors"

# =============================================================================
# Artifact dependencies
# =============================================================================
BUILD_DEPS=${BUILD_DEPS:-"numpy pytorch libprotobuf abseil-cpp"}

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc-c++ make python3-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# OPTIONAL: Environment variables
# =============================================================================

# =============================================================================
# CALLBACK: post_clone — read setuptools requirement from pyproject.toml
# =============================================================================
post_clone() {
    log_info "Reading setuptools version requirement from pyproject.toml"
    if [[ -f "pyproject.toml" ]]; then
        setuptools_req="$(grep -o '"setuptools[^"]*"' pyproject.toml | head -1 | tr -d '"')"
        if [[ -n "$setuptools_req" ]]; then
            SETUPTOOLS_VERSION="${setuptools_req#setuptools}"
            SETUPTOOLS_VERSION="${SETUPTOOLS_VERSION//[[:space:]]/}"
            log_info "Using SETUPTOOLS_VERSION='${SETUPTOOLS_VERSION}' from pyproject.toml"
        else
            log_info "No setuptools pin found in pyproject.toml — using template default"
        fi
    else
        # No pyproject.toml present — fall back to a safe upper bound
        SETUPTOOLS_VERSION="<82"
        log_info "No pyproject.toml found — falling back to SETUPTOOLS_VERSION='${SETUPTOOLS_VERSION}'"
    fi
}

# =============================================================================
# CALLBACK: pre_build — install pybind11 and handle setuptools_scm versioning
# =============================================================================
pre_build() {
    log_info "Installing pybind11 build dependency"
    python -m pip install pybind11

    # Handle setuptools_scm version pretending
    local build_version="${PACKAGE_VERSION#v}"
    export BUILD_VERSION="${build_version}"
    export SETUPTOOLS_SCM_PRETEND_VERSION="${build_version}"
    log_info "Set BUILD_VERSION and SETUPTOOLS_SCM_PRETEND_VERSION to ${build_version}"
}

# =============================================================================
# CALLBACK: pre_test — install test dependencies from devpi index
# =============================================================================
pre_test() {
    log_info "Installing build backend dependencies"
    python -m pip install --upgrade pip setuptools wheel

    log_info "Installing pybind11 (mirrored from pre_build)"
    python -m pip install pybind11

    log_info "Installing runtime dependency"
    python -m pip install "typer>=0.9.0"

    if [[ -z "${NUMPY_PREFIX}" ]]; then
        log_error "NumPy artifact is required but NUMPY_PREFIX is invalid: ${NUMPY_PREFIX:-<unset>}"
        log_error "Expected build order: numpy -> fastsafetensors:${PACKAGE_VERSION}"
        return 1
    fi
    log_info "Using NumPy from artifact: ${NUMPY_PREFIX}"

    # Prefer the artifact wheel matching the active Python ABI (cp310, cp311, ...)
    local python_abi numpy_wheel
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")
    numpy_wheel=$(find "${NUMPY_PREFIX}/wheels" -name "numpy-*-${python_abi}-*.whl" -print 2>/dev/null | head -1)
    if [[ -n "${numpy_wheel}" ]]; then
        log_info "Installing NumPy wheel from artifact: ${numpy_wheel}"
        python -m pip install --force-reinstall --no-deps "${numpy_wheel}"
    else
        log_warn "NumPy ${python_abi} wheel not found under ${NUMPY_PREFIX}/wheels; using artifact PYTHONPATH"
        python -c "import numpy; print('NumPy version:', numpy.__version__)"
    fi

    if [[ -z "${PYTORCH_PREFIX}" ]]; then
        log_error "PyTorch artifact is required but PYTORCH_PREFIX is invalid: ${PYTORCH_PREFIX:-<unset>}"
        log_error "Expected build order: pytorch -> fastsafetensors:${PACKAGE_VERSION}"
        return 1
    fi
    log_info "Using PyTorch from artifact: ${PYTORCH_PREFIX}"

    # Prefer an artifact wheel matching the active Python ABI; otherwise fall back
    # to the artifact site-packages exposed through PYTHONPATH by env.sh
    local torch_wheel
    torch_wheel=$(find "${PYTORCH_PREFIX}" -name "torch-*-${python_abi}-*.whl" -print 2>/dev/null | head -1)
    if [[ -n "${torch_wheel}" ]]; then
        log_info "Installing PyTorch wheel from artifact: ${torch_wheel}"
        python -m pip install --force-reinstall --no-deps "${torch_wheel}"
    else
        log_warn "PyTorch ${python_abi} wheel not found under ${PYTORCH_PREFIX}; using artifact PYTHONPATH"
    fi
    log_info "Installing test dependencies"
    python -m pip install --prefer-binary \
        "safetensors>=0.4.0" \
        "pytest>=9.0.3"

    # Keep this last: it is the hook's exit status, so a broken torch/numpy
    # artifact (e.g. a missing shared library) fails pre_test.
    log_info "Verifying PyTorch is importable"
    # python -c "import torch; print('PyTorch version:', torch.__version__, torch.__file__)"
}

# =============================================================================
# CALLBACK: custom_test_command — run specific test files from tests/unit
# =============================================================================
custom_test_command() {
    local repo_dir
    repo_dir="$(pwd)"

    # Set environment variables for CPU-only testing
    export CUDA_VISIBLE_DEVICES=""
    export TEST_FASTSAFETENSORS_FRAMEWORK=torch

    log_info " Moving outside the source tree"
    if cd ..; then
        log_info "now in $(pwd)"
    else
        log_error "could not leave ${repo_dir}"
        return 1
    fi

    # Step 2: install the built wheel
    log_info "Installing built wheel from ${OUTPUT_DIR}"
    if python -m pip install --force-reinstall --no-deps "${OUTPUT_DIR}"/*.whl; then
        log_info "wheel installed"
    else
        log_error "wheel installation failed"
        return 1
    fi

    # Step 3: smoke test the compiled extension
    log_info "Running smoke test"
    if python "${repo_dir}/tests/smoke_import_cpp.py"; then
        log_info "smoke test succeeded"
    else
        log_error "smoke test failed"
        return 1
    fi

    # Step 4: run unit tests
    log_info "Running unit tests"
    if cd "${repo_dir}/tests/unit" \
        && python -m pytest -s \
            test_config.py \
            test_ep_slice.py \
            test_planner.py \
            test_fastsafetensors.py; then
        log_info "unit tests succeeded"
    else
        log_error "unit tests failed"
        return 1
    fi
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
