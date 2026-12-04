#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : torch-c-dlpack-ext
# Version       : v0.1.12
# Source repo   : https://github.com/apache/tvm-ffi
# Tested on     : UBI:9.6
# Language      : Python, C++
# Script License: Apache License, Version 2.0 or later
# Maintainer    : Daniel Schenker <daniel.schenker@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="torch-c-dlpack-ext"
PACKAGE_VERSION="${1:-v0.1.12}"
PACKAGE_URL="https://github.com/apache/tvm-ffi"


BUILD_DEPS=${BUILD_DEPS:-"openblas:v0.3.29 abseil-cpp:20240116.2 libprotobuf:v26.1 pytorch:v2.6.0 apache-tvm-ffi:v0.1.12"}
NOARCH="true"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc-c++ python3-devel make"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# HELPER: install the pure-Python runtime dependencies of the artifacts
install_artifact_runtime_deps() {
    log_info "Installing pure-Python runtime dependencies of the PyTorch / apache-tvm-ffi artifacts"
    python -m pip install \
        "typing-extensions>=4.10.0" \
        filelock \
        "sympy==1.13.1" \
        networkx \
        jinja2 \
        fsspec
}

# HELPER: install PyTorch from artifact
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

# HELPER: install apache-tvm-ffi from artifact
install_apache_tvm_ffi() {
    local python_abi apache_tvm_ffi_wheel=""
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")

    log_info "Looking for apache-tvm-ffi artifact wheel matching Python ABI ${python_abi}"
    if [[ -n "${APACHE_TVM_FFI_PREFIX:-}" ]]; then
        apache_tvm_ffi_wheel=$(find "${APACHE_TVM_FFI_PREFIX}" \( -name "apache_tvm_ffi-*-${python_abi}-${python_abi}-*.whl" -o -name "apache_tvm_ffi-*-${python_abi}-abi3-*.whl" \) -print 2>/dev/null | head -1)
    fi

    if [[ -z "${apache_tvm_ffi_wheel}" ]]; then
        log_warn "No apache-tvm-ffi ${python_abi} wheel found in artifact (APACHE_TVM_FFI_PREFIX=${APACHE_TVM_FFI_PREFIX:-<unset>}) — configuring artifact paths"
        # apache-tvm-ffi env.sh already put the artifact site-packages on PYTHONPATH
        log_info "Verifying apache-tvm-ffi is importable from the sourced artifact environment"
        if ! python -c "import tvm_ffi; print('apache-tvm-ffi version:', tvm_ffi.__version__)"; then
            log_error "apache-tvm-ffi artifact is not importable from ${APACHE_TVM_FFI_PREFIX:-<unset>}"
        fi
    else
        log_info "Installing apache-tvm-ffi wheel from artifact: ${apache_tvm_ffi_wheel}"
        python -m pip install --force-reinstall --no-deps "${apache_tvm_ffi_wheel}"

        local tvm_ffi_artifact_site
        tvm_ffi_artifact_site="${APACHE_TVM_FFI_PREFIX}/lib/python$(python -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")/site-packages"
        log_info "Removing artifact site-packages from PYTHONPATH after wheel install: ${tvm_ffi_artifact_site}"
        while [[ "${PYTHONPATH:-}" == "${tvm_ffi_artifact_site}" || "${PYTHONPATH:-}" == "${tvm_ffi_artifact_site}:"* ]]; do
            if [[ "${PYTHONPATH}" == "${tvm_ffi_artifact_site}" ]]; then
                unset PYTHONPATH
                break
            fi
            export PYTHONPATH="${PYTHONPATH#${tvm_ffi_artifact_site}:}"
        done
        python -c "import tvm_ffi; print('tvm_ffi import path:', tvm_ffi.__file__)"
    fi
}

# =============================================================================
# CALLBACK: pre_build — install apache-tvm-ffi and PyTorch before building
# =============================================================================
pre_build() {
    install_artifact_runtime_deps

    log_info "Installing apache-tvm-ffi from artifact"
    install_apache_tvm_ffi

    log_info "Installing PyTorch from artifact"
    install_pytorch
}

# =============================================================================
# CALLBACK: pre_test — install PyTorch and runtime dependencies for the test venv
# =============================================================================
pre_test() {
    install_artifact_runtime_deps

    log_info "Installing apache-tvm-ffi in test venv"
    install_apache_tvm_ffi

    log_info "Installing PyTorch in test venv"
    install_pytorch

    export PIP_NO_BUILD_ISOLATION=0
}

# =============================================================================
# CALLBACK: custom_test_command — simple import test
# =============================================================================
custom_test_command() {
    log_info "Running import test for torch_c_dlpack_ext"
    python -c "import torch_c_dlpack_ext; print('torch_c_dlpack_ext import test passed')"
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
