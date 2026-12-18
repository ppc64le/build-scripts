#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : ibm-cos-sdk-s3transfer
# Version       : 2.16.2
# Source repo   : https://github.com/ibm/ibm-cos-sdk-python-s3transfer
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <sai.kiran.nukala@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="ibm-cos-sdk-s3transfer"
PACKAGE_VERSION="${1:-2.16.2}"
PACKAGE_URL="https://github.com/ibm/ibm-cos-sdk-python-s3transfer"

NOARCH="true"
PYPI_NAME="ibm-cos-sdk-s3transfer"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS=""
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# CALLBACK: post_clone — requirements-test.txt pins ibm-cos-sdk-core to a
# git:// URL (master), which is unreachable in CI. Drop only that line; the
# PyPI install of ibm-cos-sdk-s3transfer pulls in the matching core release.
# =============================================================================
post_clone() {
    log_info "Removing git:// ibm-cos-sdk-core entry from requirements-test.txt"
    sed -i '/ibm-cos-sdk-python-core/d' requirements-test.txt
}

# =============================================================================
# CALLBACK: custom_test_command — smoke-import only; the upstream test suite is
# skipped in parity with Intel (missing requirements-dev-lock.txt, see
# https://github.com/IBM/ibm-cos-sdk-python-core/issues/25).
# =============================================================================
custom_test_command() {
    log_info "Running import smoke test for ${PACKAGE_NAME}"
    python -c "import ibm_s3transfer; print('ibm_s3transfer version:', ibm_s3transfer.__version__)"
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"

