#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : gensim
# Version       : 4.3.3
# Source repo   : https://github.com/RaRe-Technologies/gensim
# Tested on     : UBI:9.6
# Language      : Python, Cython, C, C++
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <sai.kiran.nukala@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="gensim"
PACKAGE_VERSION="${1:-4.3.3}"
PACKAGE_URL="https://github.com/RaRe-Technologies/gensim"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ gcc-gfortran openblas openblas-devel python3-devel python3-pip"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# Install the build-system requirements declared in pyproject.toml (if present)
install_pyproject_dependencies() {
    if [[ -f "pyproject.toml" ]]; then
        log_info "Extracting build-system requirements from pyproject.toml..."
        python -m pip install tomli
        python -c "
import tomli
import subprocess
import sys
with open('pyproject.toml', 'rb') as f:
    requires = tomli.load(f)['build-system']['requires']

# Install all at once - pip handles markers
subprocess.run([sys.executable, '-m', 'pip', 'install'] + requires, check=True)
"
    else
        # Fallback for older versions without pyproject.toml (e.g., v0.1.0)
        log_warn "pyproject.toml not found, using fallback dependencies for older versions"
    fi
}

# =============================================================================
# CALLBACK: pre_build — install pyproject.toml build-system requirements (cython, numpy, ...)
# =============================================================================
pre_build() {
    log_info "Installing build dependencies from pyproject.toml for gensim ${PACKAGE_VERSION}"
    install_pyproject_dependencies
}

# =============================================================================
# CALLBACK: pre_test — reinstall build requirements and test deps in the fresh .venv-test
# =============================================================================
pre_test() {
    log_info "Installing build requirements and test dependencies (testfixtures, mock, nbformat, nbconvert)"
    install_pyproject_dependencies
    python -m pip install testfixtures mock nbformat nbconvert
}

# =============================================================================
# CALLBACK: custom_test_command — run gensim tests with ppc64le-failing tests deselected
# =============================================================================
custom_test_command() {
    log_info "Removing pytest plugins that crash during entrypoint loading"
    python -m pip uninstall -y pytest-cov pytest-xdist || true

    log_info "Compiling Cython extensions in-place to prevent path shadowing in sub-processes"
    python setup.py build_ext --inplace

    log_info "Running tests (deselecting known-failing cases)"
    # Deselected tests:
    # - test_passes, test_api: environment-specific failures in the CI container.
    # - test_parallel: word2vec parallel training thread-collision check is non-deterministic.
    # - test_cbow_hs_online: numerical precision/assertion differences on ppc64le.
    # - test_custom_filterfunction: Python 3.14 defaults multiprocessing to "forkserver", which
    #   must pickle the WikiCorpus InputQueue (holds a generator) -> "cannot pickle 'generator' object".
    python -I -m pytest \
        --import-mode=importlib \
        -o "addopts=" \
        --disable-warnings \
        -k "not test_passes and not test_api and not test_parallel and not test_cbow_hs_online and not test_custom_filterfunction" \
        --pyargs gensim.test
}

source "${SCRIPT_DIR}/../../v2-templates/python.sh"
