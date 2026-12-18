#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : python-semver
# Version       : 3.0.4
# Source repo   : https://github.com/python-semver/python-semver
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : rcarino <rcarino@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="python-semver"
PACKAGE_VERSION="${1:-3.0.2}"
PACKAGE_URL="https://github.com/python-semver/python-semver"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git python3 python3-pip python3-devel"
DEB_DEP_PKGS="git python3 python3-pip python3-dev"
SLES_DEP_PKGS="git python3 python3-pip python3-devel"

# This is a NoArch (pure Python) wheel
NOARCH="true"

# PyPI package name is different from the GitHub repo name
PYPI_NAME="semver"

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"