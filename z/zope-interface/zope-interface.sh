#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : zope.interface
# Version       : 8.0
# Source repo   : https://github.com/zopefoundation/zope.interface.git
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <sai.kiran.nukala@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="zope.interface"
PACKAGE_VERSION="${1:-8.0}"
PACKAGE_URL="https://github.com/zopefoundation/zope.interface"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="cmake gcc-toolset-13 git libffi libffi-devel make ncurses python3 python3-devel python3-pip python3-pytest"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# OPTIONAL: Build tooling
#   zope.interface 8.7 declares `license = "ZPL-2.1"` (SPDX string, PEP 639) in
#   pyproject.toml. The template's default setuptools<70 rejects it with:
#   "`project.license` must be valid exactly by one definition".
#   setuptools>=77 is required to parse it; <82 keeps the upper bound used by
#   other v2 scripts.
# =============================================================================
SETUPTOOLS_VERSION=">=77,<82"

# =============================================================================
# CALLBACK: pre_test — install test dependencies in the test venv
# =============================================================================
pre_test() {
    log_info "install test dependenies"
    pip install zope.testing
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"

