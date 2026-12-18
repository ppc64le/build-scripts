#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : tree-sitter-c
# Version       : v0.24.1
# Source repo   : https://github.com/tree-sitter/tree-sitter-c
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sahil Phalle (sahil.phalle@ibm.com)
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="tree-sitter-c"
PACKAGE_VERSION="${1:-v0.24.1}"
PACKAGE_URL="https://github.com/tree-sitter/tree-sitter-c"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git python3-devel gcc gcc-c++ make"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# tree-sitter-c v0.24.x compiles to language ABI version 15.
# tree-sitter 0.24.x only accepts ABI 13-14 -> ValueError: Incompatible Language version 15.
# tree-sitter 0.25.x accepts ABI 14-15, so the core library is pinned to 0.25.0.
TREE_SITTER_CORE_VERSION="0.25.0"

# =============================================================================
# CALLBACK: pre_test — install tree-sitter core into the test venv
# =============================================================================
pre_test() {
    log_info "Installing tree-sitter==${TREE_SITTER_CORE_VERSION} into test venv"
    python -m pip install "tree-sitter==${TREE_SITTER_CORE_VERSION}"
}

# =============================================================================
# CALLBACK: custom_test_command — run the Python binding tests
# =============================================================================
custom_test_command() {
    log_info "Running pytest on Python binding tests"
    python -m pytest bindings/python/tests/ \
        --import-mode=importlib \
        -o "addopts=" \
        --disable-warnings
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
