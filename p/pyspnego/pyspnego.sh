#!/bin/bash -e
# -----------------------------------------------------------------------------
#
# Package          : pyspnego
# Version          : v0.10.2
# Source repo      : https://github.com/jborean93/pyspnego
# Tested on        : UBI:9.6
# Language         : Python
# CI Check         : True
# Script License   : Apache License, Version 2.0 or later
#
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="pyspnego"
PACKAGE_VERSION=${1:-v0.10.2}
PACKAGE_URL="https://github.com/jborean93/pyspnego"

NOARCH=true
PYPI_VERSION=${PACKAGE_VERSION#v}

RH_DEP_PKGS="git krb5-devel krb5-workstation"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# CALLBACK: pre_test — Install test dependencies before running the test suite
# =============================================================================
pre_test() {
    log_info "Installing test dependencies for pyspnego"
    python -m pip install -r requirements-test.txt
}

# =============================================================================
# CALLBACK: custom_test_command — Run pytest, skipping Kerberos tests when kdb5_util is unavailable
# =============================================================================
custom_test_command() {
    if [ ! -f /usr/sbin/kdb5_util ]; then
        log_info "kdb5_util not found. Skipping Kerberos-specific tests."

        python -m pytest -v \
            --ignore=tests/test_auth.py \
            --ignore=tests/test_gss.py \
            --ignore=tests/test_auth_dce.py
    else
        log_info "Running full pytest suite for pyspnego"
        python -m pytest -v
    fi
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"