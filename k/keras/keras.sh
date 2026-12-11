
#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : keras
# Version       : v3.10.0
# Source repo   : https://github.com/keras-team/keras
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sahil Phalle <sahil.phalle@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="keras"
PACKAGE_VERSION="${1:-v3.10.0}"
PACKAGE_URL="https://github.com/keras-team/keras"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ python3-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

PPC64LE_WHEEL_INDEX="https://wheels.developerfirst.ibm.com/ppc64le/linux"

# =============================================================================
# TEMPORARY WORKAROUND: Skip auditwheel for pure Python wheels
# =============================================================================
auditwheel() {
    if [[ "$1" == "repair" && "$2" == *-none-any.whl ]]; then
        log_info "Skipping auditwheel for pure Python wheel: $(basename "$2")"
        return 0
    fi

    command auditwheel "$@"
}

# =============================================================================
# CALLBACK: pre_test
# =============================================================================
pre_test() {
    log_info "Installing build backend deps into test venv"
    python -m pip install --upgrade pip setuptools wheel

    log_info "Installing tensorflow, h5py, ml-dtypes and numpy from the ppc64le wheel index"
    python -m pip install --prefer-binary --no-cache-dir \
        --extra-index-url="${PPC64LE_WHEEL_INDEX}" \
        "numpy>=1.26.0,<2.1.0" "tensorflow==2.18.1" h5py ml-dtypes
}

# =============================================================================
# CALLBACK: custom_test_command
# =============================================================================
custom_test_command() {
    log_info "Running keras/src/testing tests"
    (
        cd keras/src/testing
        python -m pytest \
            --import-mode=importlib \
            -o "addopts=" \
            --disable-warnings
    )
}

# =============================================================================
# Execute the build
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
