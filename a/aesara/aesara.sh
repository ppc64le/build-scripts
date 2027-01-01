#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : aesara
# Version       : rel-2.9.4
# Source repo   : https://github.com/aesara-devs/aesara
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Tanishka Khatke <tanishka.khatke@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="aesara"
PACKAGE_VERSION="${1:-rel-2.9.4}"
PACKAGE_URL="https://github.com/aesara-devs/aesara"

# =============================================================================
# Artifact Declaration - Consumer only
#   llvmlite 0.44.x requires LLVM 15; both artifacts are built by their own scripts
#   (l/llvmlite/llvmlite.sh, l/llvm/llvm.sh) and auto-sourced by the template.
# =============================================================================
BUILD_DEPS="llvmlite:v0.44.0rc1 llvm:llvmorg-15.0.7"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ make openblas-devel python3-devel python3-pip"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# Preprocess marks aesara NOARCH (its PyPI wheel is py3-none-any) and exports NOARCH=true,
# which would skip this source build and pip install "aesara==rel-2.9.4" from PyPI (invalid
# version). Force a source build so the numba/llvmlite stack below is used.
NOARCH="false"

# Location where the numba wheel built in pre_build is kept for reuse in pre_test
NUMBA_WHEEL_DIR="${TMPDIR:-/tmp}/aesara-numba-wheels"

# =============================================================================
# CALLBACK: post_clone — drop dev requirements.txt and pin the SCM version
#   requirements.txt contains "-e ./", jax and numba<0.58, and the template would
#   pip install it during build and test, breaking the pinned numpy/numba stack.
#   Removing it dirties the tree, so pin the hatch-vcs version explicitly.
# =============================================================================
post_clone() {
    log_info "Removing dev requirements.txt that conflicts with the pinned numpy/numba stack"
    rm -f requirements.txt

    log_info "Ignoring template venvs so the hatchling sdist does not include them"
    printf '.venv-build/\n.venv-test/\n' >> .gitignore
    export SETUPTOOLS_SCM_PRETEND_VERSION="${PACKAGE_VERSION#rel-}"
    log_info "Set SETUPTOOLS_SCM_PRETEND_VERSION=${SETUPTOOLS_SCM_PRETEND_VERSION}"
}

# =============================================================================
# CALLBACK: pre_build — install llvmlite artifact, build numba, and hatch build deps
# =============================================================================
pre_build() {
    log_info "Pre-pinning numpy and scipy to avoid pip backtracking"
    python -m pip install numpy==1.26.4 "scipy<=1.12.0"

    log_info "Installing llvmlite from artifact wheel in ${LLVMLITE_PREFIX}/wheels"
    ls "${LLVMLITE_PREFIX}"/wheels/llvmlite-*.whl
    python -m pip install "${LLVMLITE_PREFIX}"/wheels/llvmlite-*.whl

    log_info "Building numba wheel against llvmlite"
    python -m pip wheel --no-build-isolation --no-deps "numba>=0.61,<0.62" -w "${NUMBA_WHEEL_DIR}"
    python -m pip install --no-deps "${NUMBA_WHEEL_DIR}"/numba-*.whl

    log_info "Installing hatchling and hatch-vcs build backend (pinned as in pyproject.toml)"
    python -m pip install "hatchling>=1.11.1,<2.0.0" "hatch-vcs>=0.3.0,<0.4.0"
}

# =============================================================================
# CALLBACK: pre_test — mirror llvmlite/numba/numpy/scipy into the test venv
# =============================================================================
pre_test() {
    log_info "Upgrading pip and wheel in test venv"
    python -m pip install --upgrade pip wheel

    log_info "Pre-pinning numpy and scipy to avoid pip backtracking"
    python -m pip install numpy==1.26.4 "scipy<=1.12.0"

    log_info "Installing llvmlite and numba wheels into test venv"
    python -m pip install --no-deps "${LLVMLITE_PREFIX}"/wheels/llvmlite-*.whl "${NUMBA_WHEEL_DIR}"/numba-*.whl
}

# =============================================================================
# CALLBACK: custom_test_command — run aesara tests, skipping suites ignored by upstream CI
# =============================================================================
custom_test_command() {
    log_info "Running aesara tests"
    # Ignored paths mirror aesara's own CI exclusions, plus tests/link/jax:
    # jax is not installed (requirements.txt removed) so the suite cannot be collected
    python -m pytest \
        --import-mode=importlib \
        -o "addopts=" \
        --disable-warnings \
        --ignore=tests/link/jax \
        --ignore=tests/link/numba \
        --ignore=tests/test_printing.py \
        --ignore=tests/compile/test_mode.py \
        --ignore=tests/link/test_vm.py \
        --ignore=tests/link/c/test_op.py \
        --ignore=tests/tensor/nnet \
        --ignore=tests/tensor/rewriting/test_shape.py \
        --ignore=tests/tensor/signal \
        --ignore=tests/tensor/random \
        --ignore=tests/scan/
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"