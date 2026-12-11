#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : mysql-connector-python
# Version       : 26.7.0
# Source repo   : https://github.com/mysql/mysql-connector-python
# Tested on     : UBI:9.6
# Language      : Python, C
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <sai.kiran.nukala@ibm.com>


SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="mysql-connector-python"
PACKAGE_VERSION="${1:-26.7.0}"
PACKAGE_URL="https://github.com/mysql/mysql-connector-python"

# python.sh auto-sources this artifact (sets MYSQL_CAPI, LD_LIBRARY_PATH, ...)
# before any callback runs.
BUILD_DEPS=${BUILD_DEPS:-"mysql-server:mysql-8.4.4"}

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ make openssl openssl-devel python3 python3-devel python3-pip"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# CALLBACK: post_clone — move into the sub-directory that contains pyproject.toml / setup.py
# =============================================================================
post_clone() {
    log_info "Changing into the mysql-connector-python sub-package directory"
    cd mysql-connector-python
}

# =============================================================================
# CALLBACK: pre_build — verify the mysql-server artifact exposes MYSQL_CAPI for cpydist
# =============================================================================
pre_build() {
    log_info "Verifying MYSQL_CAPI from the mysql-server artifact"
    if [[ -z "${MYSQL_CAPI:-}" || ! -f "${MYSQL_CAPI}/bin/mysql_config" ]]; then
        log_error "MYSQL_CAPI not set or invalid (is the mysql-server artifact built?): '${MYSQL_CAPI:-}'"
        false
    else
        log_info "Using MySQL C API: ${MYSQL_CAPI}"
    fi
}

# =============================================================================
# CALLBACK: pre_test — re-source mysql-server artifact so libmysqlclient is found at import time
# =============================================================================
pre_test() {
    log_info "Re-sourcing mysql-server artifact for the test environment"
    source_artifact mysql-server
}

# =============================================================================
# CALLBACK: custom_test_command — run unit tests that do not need a live MySQL server
# =============================================================================
custom_test_command() {
    log_info "Running unit tests that do not require a MySQL server"
    # Deselected via -k:
    #   MySQLConverter*IntegrationTests / MySQLConverterStrFallbackTests: require a running mysqld
    #   RefreshOptionTests::test_deprecated: asserts an old deprecation message string that changed in 9.7.0
    python -m pytest \
        --import-mode=importlib \
        -o "addopts=" \
        --disable-warnings \
        tests/test_constants.py tests/test_conversion.py tests/test_errorcode.py \
        tests/test_errors.py tests/test_locales.py tests/test_utils.py \
        tests/test_protocol.py \
        -k "not (MySQLConverterIntegrationTests or MySQLConverterAioIntegrationTests or MySQLConverterStrFallbackTests or (RefreshOptionTests and test_deprecated))"
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
