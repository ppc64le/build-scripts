#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : azure-mgmt-loganalytics
# Version       : azure-mgmt-loganalytics_13.0.0b7
# Source repo   : https://github.com/Azure/azure-sdk-for-python
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Vinod.K1 <Vinod.K1@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="azure-mgmt-loganalytics"
PACKAGE_VERSION="${1:-azure-mgmt-loganalytics_13.0.0b7}"
PACKAGE_URL="https://github.com/Azure/azure-sdk-for-python"
PACKAGE_DIR="sdk/loganalytics/azure-mgmt-loganalytics"
PYPI_VERSION="13.0.0b7"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="gcc-toolset-13 git libffi libffi-devel make openssl openssl-devel python3 python3-devel python3-pip rust-toolset wget"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""
NOARCH="true"


post_clone() {
    cd $PACKAGE_DIR
}

pre_test() {
    log_info "Installing required dependencies"
    python -m pip install dotenv six
    python -m pip install -r dev_requirements.txt
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
