#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : textstat
# Version       : 0.7.7
# Source repo   : https://github.com/textstat/textstat
# Tested on     : UBI: 9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Haritha Nagothu <haritha.nagothu2@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="textstat"
PACKAGE_VERSION="${1:-0.7.7}"
PACKAGE_URL="https://github.com/textstat/textstat"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="gcc-toolset-13 git python3 python3-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

pre_test() {
    log_info "Installing compatible test dependencies"
    pip install "cmudict==1.0.33" "pyphen==0.17.2"
}

NOARCH="true"

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
