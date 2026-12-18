#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : cytoolz
# Version       : 1.1.0
# Source repo   : https://github.com/pytoolz/cytoolz
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2.0 or later
# Maintainer    : Shivansh Sharma <Shivansh.S1@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="cytoolz"
PACKAGE_VERSION="${1:-1.1.0}"
PACKAGE_URL="https://github.com/pytoolz/cytoolz"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ python3-devel openssl-devel bzip2-devel libffi-devel zlib-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# CALLBACK: post_clone — ensure clean versioning without dirty suffix
# =============================================================================
post_clone() {
    if [[ -f pyproject.toml ]]; then
        sed -i 's/dirty_template = .*/dirty_template = "{tag}"/' pyproject.toml
    fi

    log_info "Reading setuptools version from pyproject.toml"
    local setuptools_req
    setuptools_req="$(grep -o '"setuptools[[:space:]]*[><=!~][^"]*"' pyproject.toml | head -1 | tr -d '"')"
    if [[ -n "${setuptools_req}" ]]; then
        SETUPTOOLS_VERSION="${setuptools_req#setuptools}"
        SETUPTOOLS_VERSION="${SETUPTOOLS_VERSION//[[:space:]]/}"
        log_info "Using setuptools${SETUPTOOLS_VERSION} (from pyproject.toml)"
    else
        log_info "setuptools not found in pyproject.toml, using template default"
    fi
}

# =============================================================================
# CALLBACK: pre_build — install build dependencies
# =============================================================================
pre_build() {
    log_info "Installing build dependencies"
    python -m pip install --upgrade "setuptools-git-versioning>=2.0"
    python -m pip install cython
}

# =============================================================================
# CALLBACK: pre_test — mirror build dependencies for test venv
# =============================================================================
pre_test() {
    log_info "Installing test dependencies"
    python -m pip install cython toolz
}

# =============================================================================
# CALLBACK: custom_test_command — run pytest on installed package
# =============================================================================
custom_test_command() {
    log_info "Running cytoolz test suite on installed package..."
    # Run from a dir outside the source tree so the installed package is tested
    local SRC_DIR="${PWD}"
    local TEST_DIR
    TEST_DIR="$(mktemp -d)"
    cp -r "${SRC_DIR}/cytoolz/tests" "${TEST_DIR}/"
    cd "${TEST_DIR}"
    python -m pytest \
        -o "addopts=" \
        --disable-warnings \
        tests
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
