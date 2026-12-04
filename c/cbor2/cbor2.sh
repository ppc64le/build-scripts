#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : cbor2
# Version       : 6.1.4
# Source repo   : https://github.com/agronholm/cbor2
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <sai.kiran.nukala@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="cbor2"
PACKAGE_VERSION="${1:-6.1.4}"
PACKAGE_URL="https://github.com/agronholm/cbor2"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git"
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
# CALLBACK: pre_build — Rust toolchain and build-system deps
# cbor2 6.x ships a Rust (PyO3, edition 2024) extension built via
# setuptools-rust; version comes from git tags via setuptools_scm.
# =============================================================================
pre_build() {
    log_info "Updating Rust toolchain to stable..."
    rustup default stable
    rustup update stable

    log_info "Installing build-system requirements (setuptools-rust, setuptools_scm)"
    python -m pip install setuptools-rust "setuptools_scm[toml]>=6.4"
}

# =============================================================================
# CALLBACK: pre_test — mirror toolchain and install test dependencies
# =============================================================================
pre_test() {
    log_info "Ensuring stable Rust toolchain is active in test environment..."
    rustup default stable

    log_info "Installing build backend and test dependencies into test venv"
    python -m pip install setuptools-rust "setuptools_scm[toml]>=6.4" hypothesis
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
