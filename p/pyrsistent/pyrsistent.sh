#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : pyrsistent
# Version       : v0.18.0
# Source repo   : https://github.com/tobgu/pyrsistent
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Robin Jain <robin.jain1@ibm.com>
#
# Disclaimer    : This script has been tested in root mode on given
# ==========      platform using the mentioned version of the package.
#                 It may not work as expected with newer versions of the
#                 package and/or distribution. In such case, please
#                 contact "Maintainer" of this script.
#
# Notes:
#   - pyrsistent has optional C extensions for performance
#   - Container environment provides: gcc/g++
#   - Repository is pre-cloned with full history for version flexibility
# -----------------------------------------------------------------------------

# Get script directory for template sourcing
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="pyrsistent"
PACKAGE_VERSION="${1:-v0.18.0}"
PACKAGE_URL="https://github.com/tobgu/pyrsistent"

# =============================================================================
# REQUIRED: Dependencies
# System packages needed for building pyrsistent
# Note: gcc/g++ are provided by the container but included for completeness
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ python3-devel python3-pip"
DEB_DEP_PKGS="git gcc g++ python3-dev python3-pip python3-venv"
SLES_DEP_PKGS="git gcc gcc-c++ python3-devel python3-pip"

pre_test_command() {
    log_info "Installing test dependencies..."
    python -m pip install hypothesis typing_extensions
}

# =============================================================================
# CALLBACK: custom_test_command
# =============================================================================
custom_test_command() {
    log_info "Running pytest..."
    pytest --disable-warnings
}

# =============================================================================
# Source the Python template to execute the build workflow
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
