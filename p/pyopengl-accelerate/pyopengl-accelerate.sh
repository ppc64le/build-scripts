#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : pyopengl-accelerate
# Version       : 3.1.10
# Source repo   : https://github.com/mcfletch/pyopengl
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <sai.kiran.nukala@ibm.com>


SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="pyopengl"
PACKAGE_VERSION="${1:-3.1.10}"
PACKAGE_URL="https://github.com/mcfletch/pyopengl"
BUILD_DEPS=${BUILD_DEPS:-"numpy:v2.2.5"}

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git python3 python3-devel python3-pip mesa-libGL"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# CALLBACK: post_clone — save the repo root for the test step, then cd to accelerate/
# =============================================================================
post_clone() {
    log_info "Changing into the accelerate/ sub-package directory"
    export PYOPENGL_REPO_ROOT="${PWD}"
    cd accelerate
}

# =============================================================================
# CALLBACK: pre_build — install Cython (numpy comes from the BUILD_DEPS artifact)
# =============================================================================
pre_build() {
    log_info "Installing Cython for the .pyx extensions"
    python -m pip install cython
}

# =============================================================================
# CALLBACK: pre_test — install the artifact numpy wheel, pytest and the main PyOpenGL package
# =============================================================================
pre_test() {
    local python_abi numpy_wheel
    python_abi="$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")"
    numpy_wheel="$(find "${NUMPY_PREFIX}/wheels" -name "numpy-*-${python_abi}-${python_abi}-*.whl" -print | head -1)"

    if [[ -z "${numpy_wheel}" ]]; then
        log_error "No ${python_abi} numpy wheel found in ${NUMPY_PREFIX}/wheels"
        false
    else
        log_info "Installing setuptools and wheel into the test venv"
        python -m pip install --upgrade pip setuptools wheel && \
        log_info "Installing numpy wheel from artifact: ${numpy_wheel}" && \
        python -m pip install --force-reinstall --no-deps "${numpy_wheel}" && \
        log_info "Installing the main PyOpenGL package" && \
        python -m pip install "${PYOPENGL_REPO_ROOT}"
    fi
}

# =============================================================================
# CALLBACK: custom_test_command — run accelerate/tests with pytest (tox needs pygame, which is not used by the tests)
# =============================================================================
custom_test_command() {
    log_info "Running pyopengl-accelerate tests"
    # -I keeps the cwd off sys.path: the source tree's OpenGL_accelerate/ has no
    # compiled .so files and would otherwise shadow the installed wheel
    python -I -m pytest tests \
        --import-mode=importlib \
        -o "addopts=" \
        --disable-warnings
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
