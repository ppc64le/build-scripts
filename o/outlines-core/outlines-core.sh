#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : outlines-core
# Version       : 0.1.26
# Source repo   : https://github.com/dottxt-ai/outlines-core
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Ramnath Nayak <Ramnath.Nayak@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="outlines-core"
PACKAGE_VERSION="${1:-0.1.26}"
PACKAGE_URL="https://github.com/dottxt-ai/outlines-core"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git openssl-devel python3-devel gcc"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# CALLBACK: post_clone — set Cargo.toml version to the release version (maturin reads it; upstream leaves 0.0.0)
# =============================================================================
post_clone() {
    if grep -q 'build-backend = "maturin"' pyproject.toml; then
        pkg_version="${GITHUB_PACKAGE_VERSION:-${PACKAGE_VERSION}}"
        pkg_version="${pkg_version#v}"
        log_info "Patching Cargo.toml version 0.0.0 -> ${pkg_version} to fix wheel version mismatch"
        sed -i "0,/^version = \"0.0.0\"/s//version = \"${pkg_version}\"/" Cargo.toml
    fi
}

# =============================================================================
# CALLBACK: pre_build — install build-system.requires from pyproject.toml (maturin for 0.2.x, setuptools-rust for 0.1.x) since build runs with --no-isolation
# =============================================================================
pre_build() {
    log_info "Setting Rust toolchain to stable"
    rustup default stable

    log_info "Installing tomli to parse pyproject.toml"
    python -m pip install tomli

    log_info "Installing build-system requires from pyproject.toml to fix 'Cannot import maturin' / 'No module named setuptools_rust'"
    python -c "
import subprocess, sys, tomli
with open('pyproject.toml', 'rb') as f:
    requires = tomli.load(f).get('build-system', {}).get('requires', [])
print('build-system requires:', requires)
if requires:
    subprocess.run([sys.executable, '-m', 'pip', 'install'] + requires, check=True)
"
}

# =============================================================================
# CALLBACK: pre_test — mirror Rust toolchain and install test-only deps
# =============================================================================
pre_test() {
    log_info "Setting Rust toolchain to stable for test environment"
    rustup default stable

    log_info "Installing build backend deps into test venv"
    python -m pip install --upgrade pip setuptools wheel

    log_info "Installing pytest-mock and pydantic test dependencies"
    python -m pip install pytest-mock pydantic
}

# =============================================================================
# CALLBACK: custom_test_command — skip tests needing torch/transformers/datasets/scipy and HuggingFace downloads
# =============================================================================
custom_test_command() {
    log_info "Running tests"
    # -I isolates python from the source tree so the repo's outlines_core/ dir does not shadow the
    # installed wheel containing the compiled extension (fixes "No module named outlines_core.outlines_core")
    # 0.1.x: tests/fsm/test_guide.py imports torch at module level (via outlines_core/fsm/guide.py)
    # 0.1.x: tests/fsm/test_regex.py, test_serialization.py import torch/datasets/transformers and download HF tokenizers
    # 0.1.x: tests/fsm/test_statistical.py requires scipy and numpy
    # 0.2.x: tests/test_kernels.py, tests/test_statistical.py require numpy (optional test dependency)
    # 0.2.x: test_write_mask_into* in tests/test_guide.py import torch (optional test dependency)
    python -I -m pytest \
        --import-mode=importlib \
        -o "addopts=" \
        --disable-warnings \
        --ignore=tests/fsm/test_guide.py \
        --ignore=tests/fsm/test_regex.py \
        --ignore=tests/fsm/test_serialization.py \
        --ignore=tests/fsm/test_statistical.py \
        --ignore=tests/test_kernels.py \
        --ignore=tests/test_statistical.py \
        --deselect tests/test_guide.py::test_write_mask_into \
        --deselect tests/test_guide.py::test_write_mask_into_interface \
        tests
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
