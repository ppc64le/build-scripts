#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : thinc
# Version       : release-v8.3.6
# Source repo   : https://github.com/explosion/thinc
# Tested on     : UBI:9.6
# Language      : Python, Cython
# Script License: Apache License, Version 2 or later
# Maintainer    : Rushikesh Sathe <Rushikesh.Sathe1@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="thinc"
PACKAGE_VERSION="${1:-release-v8.3.6}"
PACKAGE_URL="https://github.com/explosion/thinc"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git python3 python3-pip python3-devel make gcc-toolset-13"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# CALLBACK: pre_build — install Cython 3.0.x and the Explosion AI build dependencies
# =============================================================================
pre_build() {
    log_info "Installing build dependencies (Cython <3.1, 3.1+ breaks ndarray.data pointer casts)"
    python -m pip install --no-cache-dir 'cython>=3.0,<3.1' numpy
    python -m pip install --no-cache-dir pydantic blis murmurhash cymem preshed
}

# =============================================================================
# CALLBACK: custom_install — build thinc as a wheel with the pinned Cython
# =============================================================================
custom_install() {
    # Installed with build isolation: srsly/msgpack are built from source and
    # need a newer Cython than the 3.0.x pinned in this venv for thinc.
    log_info "Installing runtime dependencies with build isolation"
    python -m pip install --no-cache-dir srsly wasabi catalogue confection packaging

    # --no-build-isolation so the pinned Cython is used; the template picks up
    # dist/*.whl and installs it in the test venv instead of rebuilding there.
    log_info "Building thinc wheel with pinned Cython"
    rm -rf dist
    python -m pip wheel --no-cache-dir --no-deps --no-build-isolation -w dist .
    python -m pip install --no-cache-dir --no-deps dist/*.whl
}

# =============================================================================
# CALLBACK: pre_test — install test, lint and runtime dependencies in the test venv
# =============================================================================
pre_test() {
    log_info "Installing test dependencies"
    python -m pip install --upgrade pip "setuptools<82" wheel
    python -m pip install --no-cache-dir pytest hypothesis pytest-cov \
        srsly wasabi catalogue confection ml_datasets packaging \
        mypy 'flake8>=6.0.0'
}

# =============================================================================
# CALLBACK: custom_test_command — run flake8, mypy (non-critical) then pytest on the installed package
# =============================================================================
custom_test_command() {
    log_info "Running flake8 linting (non-critical)"
    python -m flake8 thinc || log_warn "flake8 checks failed (non-critical)"

    log_info "Running mypy type checks (non-critical)"
    python -m mypy thinc || log_warn "mypy checks failed (non-critical)"

    # Run from outside the source tree: 'python -m pytest' adds the cwd to sys.path, so the
    # uncompiled ./thinc would shadow the installed wheel (missing Cython extensions).
    # pytest runs last so its exit status is the status of this hook.
    log_info "Running pytest on installed thinc.tests (from outside the source tree)"
    (cd "$(mktemp -d)" && python -m pytest --import-mode=importlib -o "addopts=" --disable-warnings -v --pyargs thinc.tests)
}

# =============================================================================
# Source the Python template to execute the build workflow
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
