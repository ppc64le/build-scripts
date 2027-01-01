#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : airflow
# Version       : 3.0.2
# Source repo   : https://github.com/apache/airflow
# Tested on     : UBI:9.3
# Language      : Python
# Ci-Check      : True
# Script License: Apache License, Version 2 or later
# Maintainer    : Archana Shinde <Archana.Shinde2@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="airflow"
PACKAGE_VERSION="${1:-3.0.2}"
PACKAGE_URL="https://github.com/apache/airflow"

# apache-airflow is installed from PyPI (with all its dependencies) in the test
# phase. Only grpcio has no ppc64le wheel on PyPI, so it comes from BUILD_DEPS.
NOARCH="true"
PYPI_NAME="apache-airflow"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="bzip2-devel cmake gcc gcc-c++ git krb5-devel libffi-devel libpq-devel libxml2-devel libxslt-devel make openldap-devel openssl-devel python3 python3-devel python3-pip sqlite-devel xz-devel zlib-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# REQUIRED: Build dependencies (artifacts, auto-sourced by python.sh)
#   grpcio - prebuilt grpcio wheel (no ppc64le wheel on PyPI)
# =============================================================================
BUILD_DEPS=${BUILD_DEPS:-"grpcio:v1.82.1"}

# =============================================================================
# HELPER: Install grpcio wheel from artifact into the test environment
# =============================================================================
_install_grpcio_wheel() {
    : "${GRPCIO_PREFIX:?grpcio artifact not found - build g/grpcio/grpcio.sh first}"

    local python_abi="cp$(python -c 'import sys; print(f"{sys.version_info.major}{sys.version_info.minor}")')"
    local search_dir="${GRPCIO_PREFIX}/wheels"
    [[ -d "${search_dir}" ]] || search_dir="${GRPCIO_PREFIX}"

    local grpcio_wheel
    grpcio_wheel=$(find "${search_dir}" -name "grpcio-*-${python_abi}-${python_abi}-*.whl" 2>/dev/null | head -1)
    [[ -n "${grpcio_wheel}" ]] || grpcio_wheel=$(find "${search_dir}" -name "grpcio-*-${python_abi}-*.whl" 2>/dev/null | head -1)

    if [[ -z "${grpcio_wheel}" ]]; then
        log_error "No ABI-matched grpcio wheel found in ${search_dir}"
        return 1
    fi
    log_info "Installing grpcio wheel from artifact: ${grpcio_wheel}"
    python -m pip install "${grpcio_wheel}"
}

# =============================================================================
# CALLBACK: pre_test — install Rust (for any dependency built from sdist) and the
#   grpcio wheel, before apache-airflow is installed from PyPI
# =============================================================================
pre_test() {
    log_info "Installing Rust stable toolchain"
    rustup install stable

    _install_grpcio_wheel
}

# =============================================================================
# CALLBACK: custom_test_command — verify package version and run import smoke test
#   (airflow's own tests need a fully initialized metadata DB and environment,
#   which are not supported in this context)
# =============================================================================
custom_test_command() {
    log_info "Running airflow version check..."
    (cd /tmp && python -c "import importlib.metadata; print('version:', importlib.metadata.version('apache-airflow'))")

    log_info "Running airflow import smoke test..."
    (cd /tmp && python -c "import grpc, airflow; print('grpcio', grpc.__version__); print('airflow', airflow.__version__)")
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
