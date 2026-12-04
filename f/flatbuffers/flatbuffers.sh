#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : flatbuffers
# Version       : v2.0.0
# Source repo   : https://github.com/google/flatbuffers
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Haritha Nagothu <haritha.nagothu2@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="flatbuffers"
PACKAGE_VERSION="${1:-v2.0.0}"
PACKAGE_URL="https://github.com/google/flatbuffers"
NOARCH="true"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="cmake git make python3-devel python3-pip"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# CALLBACK: pre_test — patch removed 'imp'/np.bool usage and build flatc for PythonTest.sh
# =============================================================================
pre_test() {
    log_info "Installing numpy<2 (required by flatbuffers python tests)"
    python -m pip install "numpy<2"

    # v2.0.0 uses the 'imp' module (removed in Python 3.12); no-op for newer versions
    log_info "Patching removed 'imp' module usage for Python 3.12+"
    sed -i -e '/^import imp$/d' -e "s/imp\.find_module('numpy')/__import__('numpy')/" \
        python/flatbuffers/compat.py tests/py_test.py
    # np.bool alias was removed in newer numpy; no-op for newer versions
    log_info "Patching removed np.bool alias"
    sed -i 's/dtype=np\.bool)/dtype=np.bool_)/' tests/py_test.py

    # Build flatc compiler from source
    log_info "Building flatc compiler..."
    cmake -G "Unix Makefiles" -DCMAKE_BUILD_TYPE=Release -DFLATBUFFERS_BUILD_TESTS=OFF -DFLATBUFFERS_STRICT_MODE=OFF -DFLATBUFFERS_CXX_FLAGS="-Wno-error" .
    make -j$(nproc) flatc
}

# =============================================================================
# CALLBACK: custom_test_command — run upstream tests/PythonTest.sh against the locally built flatc
# =============================================================================
custom_test_command() {
    log_info "Running upstream tests/PythonTest.sh (compiles schemas and runs python tests)"
    ./tests/PythonTest.sh
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
