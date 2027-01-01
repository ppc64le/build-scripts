#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : ibm_db
# Version       : v3.2.3
# Source repo   : https://github.com/ibmdb/python-ibmdb
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Stuti.Wali@ibm.com
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="ibm_db"
PACKAGE_VERSION="${1:-v3.2.3}"
PACKAGE_URL="https://github.com/ibmdb/python-ibmdb"

# Clone directory differs from package name
CLONE_DIR="python-ibmdb"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="python3-devel libxcrypt-compat numactl-libs"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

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
# CALLBACK: pre_build — configure library path for clidriver before compilation
# =============================================================================
pre_build() {
    log_info "Setting up environment for clidriver..."
    export LD_LIBRARY_PATH="${PWD}/clidriver/lib:${LD_LIBRARY_PATH:-}"
    log_info "LD_LIBRARY_PATH set to: ${LD_LIBRARY_PATH}"
}

# =============================================================================
# CALLBACK: pre_test — install build backend dependencies and configure library path
# =============================================================================
pre_test() {
    log_info "Installing setuptools, wheel, and pip into test venv"
    python -m pip install --upgrade pip setuptools wheel
    export LD_LIBRARY_PATH="${PWD}/clidriver/lib:${LD_LIBRARY_PATH:-}"
}

# =============================================================================
# CALLBACK: custom_test_command — run import-based smoke tests (full test suite requires DB2 connection)
# =============================================================================
custom_test_command() {
    log_info "Setting up test environment and verifying imports..."
    export LD_LIBRARY_PATH="${PWD}/clidriver/lib:${LD_LIBRARY_PATH:-}"

    log_info "Testing import of ibm_db..."
    python -c "import ibm_db; print('ibm_db version:', getattr(ibm_db, '__version__', 'loaded successfully'))"

    log_info "Testing import of ibm_db_dbi..."
    python -c "import ibm_db_dbi; print('ibm_db_dbi loaded successfully')"

    log_info "Import tests passed successfully"
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
