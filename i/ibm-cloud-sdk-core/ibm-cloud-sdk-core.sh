#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : ibm-cloud-sdk-core
# Version       : v3.16.7
# Source repo   : https://github.com/IBM/python-sdk-core
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Ramnath Nayak <Ramnath.Nayak@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="ibm-cloud-sdk-core"
PACKAGE_VERSION="${1:-v3.22.1}"  # PACKAGE_VERSION updated based on pypi_versions.json input file
PACKAGE_URL="https://github.com/IBM/python-sdk-core"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="bzip2-devel gcc gcc-c++ git libffi-devel make openssl-devel python3-devel python3-pip sudo wget zlib-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

NOARCH="true"

pre_test() {
    # Install test dependencies
    echo "Installing test dependencies..."
    pip install responses pylint
    
    # Define pytest options
    PYTEST_OPTS="--ignore=test_integration/"
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
