#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : traceloop-sdk
# Version       : v0.60.0
# Source repo   : https://github.com/traceloop/openllmetry
# Tested on     : UBI:9.6
# Language      : Python
# Ci-Check      : True
# Script License: Apache License, Version 2.0 or later
# Maintainer    : Varsha Kumar <varsha.kumar@ibm.com>
# -----------------------------------------------------------------------------


SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="traceloop-sdk"
PACKAGE_VERSION="${1:-v0.60.0}"
PACKAGE_URL="https://github.com/traceloop/openllmetry"

RH_DEP_PKGS="gcc gcc-c++ git python3-devel openssl-devel zlib-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

NOARCH="true"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
BUILD_DEPS=${BUILD_DEPS:-"grpcio:v1.82.1"}

# =============================================================================
# HELPER: Install grpcio wheel from artifact into the test environment
# =============================================================================
_install_grpcio_wheel() {
    if [[ -z "${GRPCIO_PREFIX:-}" ]]; then
        log_warn "GRPCIO_PREFIX not set - grpcio will be built from PyPI source"
        return 0
    fi

    local python_abi="cp$(python -c 'import sys; print(f"{sys.version_info.major}{sys.version_info.minor}")')"
    local search_dir="${GRPCIO_PREFIX}/wheels"
    [[ -d "${search_dir}" ]] || search_dir="${GRPCIO_PREFIX}"

    local grpcio_wheel
    grpcio_wheel=$(find "${search_dir}" -name "grpcio-*-${python_abi}-${python_abi}-*.whl" 2>/dev/null | head -1)
    [[ -n "${grpcio_wheel}" ]] || grpcio_wheel=$(find "${search_dir}" -name "grpcio-*-${python_abi}-*.whl" 2>/dev/null | head -1)

    if [[ -n "${grpcio_wheel}" ]]; then
        log_info "Installing grpcio wheel from artifact: ${grpcio_wheel}"
        python -m pip install "${grpcio_wheel}"
    else
        log_warn "No ABI-matched grpcio wheel found in ${search_dir}"
    fi
}

# =============================================================================
# CALLBACK: pre_test — install grpcio wheel artifact and extra test dependencies
# =============================================================================
# traceloop-sdk==0.60.0 imports `LogExporter` from `opentelemetry.sdk._logs.export`
# (traceloop/sdk/__init__.py) and only caps `opentelemetry-sdk<2,>=1.38.0`.
# opentelemetry-sdk>=1.46.0 removed the deprecated `LogExporter` alias (replaced by
# `LogRecordExporter`), causing an ImportError when pip resolves the latest 1.46.x release.
# Because NOARCH="true" runs `pip install traceloop-sdk==0.60.0` after pre_test(),
# PIP_CONSTRAINT forces pip to resolve opentelemetry-sdk<1.46.0 along with compatible
# transitive opentelemetry-* packages.
pre_test() {
    _install_grpcio_wheel
    log_info "Installing extra test dependencies"
    python -m pip install httpx

    printf 'opentelemetry-sdk<1.46.0\n' > /tmp/traceloop-constraints.txt
    export PIP_CONSTRAINT="/tmp/traceloop-constraints.txt"
}

# =============================================================================
# CALLBACK: custom_test_command — verify package version and run import smoke test
# =============================================================================
custom_test_command() {
    log_info "Running traceloop-sdk version check..."
    python -c "import importlib.metadata; print('version:', importlib.metadata.version('traceloop-sdk'))"

    log_info "Running traceloop-sdk import smoke test..."
    python - <<'PY_EOF'
from traceloop.sdk import Traceloop
print("traceloop.sdk import: OK")

from traceloop.sdk.decorators import task, workflow, agent
print("traceloop.sdk.decorators import: OK")
PY_EOF
}

# =============================================================================
# CALLBACK: post_test — clean up temporary pip constraint after test phase
# =============================================================================
post_test() {
    unset PIP_CONSTRAINT
    rm -f /tmp/traceloop-constraints.txt
}


# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
