#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : torchtext (text)
# Version       : v0.15.2
# Source repo   : https://github.com/pytorch/text
# Tested on     : UBI:9.3
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Ramnath Nayak <Ramnath.Nayak@ibm.com>
#
# Disclaimer    : This script has been tested in root mode on given
# ==========      platform using the mentioned version of the package.
#                 It may not work as expected with newer versions of the
#                 package and/or distribution. In such case, please
#                 contact "Maintainer" of this script.
#
# Notes:
#   - torchtext requires PyTorch built from source (v2.5.0)
#   - Uses custom_install() due to complex PyTorch dependency
#   - Container environment provides: rust, gcc/g++, cmake
#   - Repository is pre-cloned with full history for version flexibility
#
# PORTING NOTES:
#   - This is a Level 4 (custom_install) package due to PyTorch dependency
#   - PyTorch must be built from source before torchtext can be built
#   - Standard python -m build cannot be used; requires setup.py install
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="text"
PACKAGE_VERSION="${1:-v0.15.2}"
PACKAGE_URL="https://github.com/pytorch/text"

# =============================================================================
# REQUIRED: Dependencies
# System packages needed for building torchtext and PyTorch
# Note: rust/cargo, gcc/g++ are provided by the container
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ make cmake wget openssl-devel python-devel python-pip bzip2-devel libffi-devel zlib-devel meson ninja-build gcc-gfortran openblas-devel libjpeg-devel libtiff-devel freetype-devel libomp-devel zip unzip sqlite-devel"
DEB_DEP_PKGS="git gcc g++ make cmake wget libssl-dev python3-dev python3-pip python3-venv libbz2-dev libffi-dev zlib1g-dev meson ninja-build gfortran libopenblas-dev libjpeg-dev libtiff-dev libfreetype6-dev libomp-dev zip unzip libsqlite3-dev"
SLES_DEP_PKGS="git gcc gcc-c++ make cmake wget libopenssl-devel python3-devel python3-pip libbz2-devel libffi-devel zlib-devel meson ninja-build gcc-fortran openblas-devel libjpeg-devel libtiff-devel freetype-devel zip unzip sqlite3-devel"

# =============================================================================
# OPTIONAL: Environment variables
# =============================================================================
export BUILD_VERSION=${PACKAGE_VERSION#v}
export BLIS_ARCH=generic
export CC=/usr/bin/gcc
export CXX=/usr/bin/g++

# Track starting directory
CURRENT_DIR=$(pwd)

# =============================================================================
# CALLBACK: custom_install
# Override entire install because torchtext requires PyTorch from source
# =============================================================================
custom_install() {
    log_info "Building PyTorch from source (required dependency)..."

    # Clone and build PyTorch
    if [[ ! -d "pytorch" ]]; then
        git clone --recursive https://github.com/pytorch/pytorch.git
    fi

    cd pytorch
    git checkout v2.5.0
    git submodule update --init --recursive

    log_info "Installing PyTorch requirements..."
    pip install -r requirements.txt

    log_info "Building PyTorch with setup.py..."
    if ! python3 setup.py install; then
        log_error "Failed to build PyTorch"
        return 1
    fi

    cd "${CURRENT_DIR}"

    # Set library paths for PyTorch
    export LD_LIBRARY_PATH="${CURRENT_DIR}/pytorch/build/lib/:${LD_LIBRARY_PATH}"

    # Install runtime dependencies
    log_info "Installing torchtext runtime dependencies..."
    pip install torchdata==0.7.1
    pip install numpy pytest regex nltk sacremoses parameterized portalocker expecttest pytest-timeout

    # Install spacy with BLIS
    pip install blis spacy

    # Verify PyTorch installation
    python3 -c "import torch; print('PyTorch version:', torch.__version__)"
    python3 -c "import torchdata; print('torchdata version:', torchdata.__version__)"

    # Download spacy model
    python3 -m spacy download en_core_web_sm

    # Now build torchtext
    log_info "Building torchtext..."
    cd "${PACKAGE_NAME}"

    # Set library path for torchtext build
    export LD_LIBRARY_PATH="${CURRENT_DIR}/${PACKAGE_NAME}/build/lib.linux-ppc64le-cpython-312/torchtext/lib/:${LD_LIBRARY_PATH}"

    if ! python3 setup.py install; then
        log_error "Failed to build torchtext"
        return 1
    fi

    cd "${CURRENT_DIR}"
    return 0
}

# =============================================================================
# CALLBACK: custom_test_command
# Run tests with known-failing tests deselected
# =============================================================================
custom_test_command() {
    log_info "Running torchtext tests..."

    # Set library paths for testing
    export LD_LIBRARY_PATH="${CURRENT_DIR}/pytorch/build/lib/:${LD_LIBRARY_PATH}"
    export LD_LIBRARY_PATH="${CURRENT_DIR}/${PACKAGE_NAME}/build/lib.linux-ppc64le-cpython-312/torchtext/lib/:${LD_LIBRARY_PATH}"

    cd "${PACKAGE_NAME}"

    # These tests require network access or external assets and are skipped:
    # - test_with_asset: requires downloading test assets
    # - test_download_glove_vectors: requires network access to download GloVe
    # - test_vectors_get_vecs: requires pre-downloaded vectors
    pytest test/torchtext_unittest \
        -k "not test_with_asset and not test_download_glove_vectors and not test_vectors_get_vecs" \
        --disable-warnings

    local test_result=$?
    cd "${CURRENT_DIR}"
    return $test_result
}

# =============================================================================
# Source the Python template to execute the build workflow
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"