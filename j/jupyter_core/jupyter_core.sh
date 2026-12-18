#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : jupyter_core
# Version       : v5.8.1
# Source repo   : https://github.com/jupyter/jupyter_core.git
# Tested on     : UBI 9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Anumala Rajesh <Anumala.Rajesh@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="jupyter_core"
PACKAGE_VERSION="${1:-v5.8.1}"
PACKAGE_URL="https://github.com/jupyter/jupyter_core"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="cmake gcc-toolset-13 git make openssl openssl-devel python3 python3-devel python3-pip wget"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# CALLBACK: pre_build
# Install build dependencies
# =============================================================================
pre_build() {
    log_info "Installing build dependencies"
    python -m pip install hatchling
}

# =============================================================================
# CALLBACK: pre_test
# Install test dependencies
# =============================================================================
pre_test() {
    log_info "Installing test dependencies"
    python -m pip install hatchling
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
