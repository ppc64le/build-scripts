#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : torchvision
# Version       : v0.21.0
# Source repo   : https://github.com/pytorch/vision
# Tested on     : UBI:9.3
# Language      : Python, C++
# Script License: Apache License, Version 2 or later
# Maintainer    : IBM
#
# Disclaimer    : This script has been tested in root mode on given
# ==========      platform using the mentioned version of the package.
#                 It may not work as expected with newer versions of the
#                 package and/or distribution. In such case, please
#                 contact "Maintainer" of this script.
#
# Notes:
#   - Tier 3 artifact provider (depends on: pytorch)
#   - PyTorch vision library with native C++ extensions
#   - Required by: vllm, and other vision-related ML packages
#   - Finds torch automatically if pytorch env.sh is sourced
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="torchvision"
PACKAGE_VERSION="${1:-v0.21.0}"
PACKAGE_URL="https://github.com/pytorch/vision"

# =============================================================================
# Artifact Declaration
# =============================================================================
PROVIDES_ARTIFACT="torchvision"
BUILD_DEPS="pytorch"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ cmake make python3-devel python3-pip pkg-config libjpeg-devel libpng-devel"
DEB_DEP_PKGS="git gcc g++ cmake make python3-dev python3-pip python3-venv pkg-config libjpeg-dev libpng-dev"
SLES_DEP_PKGS="git gcc gcc-c++ cmake make python3-devel python3-pip pkg-config libjpeg-devel libpng-devel"

# =============================================================================
# CALLBACK: post_clone
# Apply commercial license exclusion patch (SWAG models CC-BY-NC-4.0)
# Patches are version-specific: 0001-Exclude-..._v0.21.0.patch
# =============================================================================
post_clone() {
    local PATCH_FILE="${SCRIPT_DIR}/0001-Exclude-source-that-has-commercial-license_${PACKAGE_VERSION}.patch"

    if [[ -f "${PATCH_FILE}" ]]; then
        log_info "Applying commercial license exclusion patch for ${PACKAGE_VERSION}..."
        git apply "${PATCH_FILE}" || {
            log_warn "Patch may have already been applied or doesn't apply cleanly"
        }
    else
        log_warn "No commercial license patch found for ${PACKAGE_VERSION}"
        log_warn "Expected: ${PATCH_FILE}"
        log_warn "Models using SWAG license (CC-BY-NC-4.0) may be included"
    fi
}

# =============================================================================
# CALLBACK: custom_install
# Build torchvision with native extensions
# =============================================================================
custom_install() {
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir torchvision "${PACKAGE_VERSION}")"

    # Check if already built (idempotency)
    if [[ -f "${ARTIFACT_DIR}/env.sh" ]]; then
        log_info "torchvision artifact already exists at ${ARTIFACT_DIR}"
        return 0
    fi

    # Source pytorch dependency
    if ! source_artifact pytorch; then
        log_error "pytorch artifact not found!"
        log_error "Build pytorch first: p/pytorch/pytorch.sh"
        return 1
    fi

    log_info "Building torchvision ${PACKAGE_VERSION} to ${ARTIFACT_DIR}"
    mkdir -p "${ARTIFACT_DIR}"

    # Create build venv
    log_info "Creating build virtual environment"
    ${PYTHON_VERSION:-python3} -m venv .venv-build
    source .venv-build/bin/activate

    pip install --upgrade pip setuptools wheel

    # Install build dependencies
    log_info "Installing build dependencies..."
    pip install numpy pillow

    # Set environment for build
    export MAX_JOBS="${MAX_JOBS:-$(nproc)}"
    export BUILD_VERSION="${PACKAGE_VERSION#v}"

    # Build and install torchvision
    log_info "Building torchvision with --no-build-isolation..."
    if ! pip install -v -e . --no-build-isolation; then
        deactivate
        log_error "torchvision build failed"
        return 1
    fi

    # Get site-packages path for this venv
    local SITE_PACKAGES
    SITE_PACKAGES=$(python -c "import site; print(site.getsitepackages()[0])")

    # Copy installed package to artifact directory
    log_info "Installing torchvision to artifact directory..."
    mkdir -p "${ARTIFACT_DIR}/lib/${PYTHON_VERSION}/site-packages"
    cp -r "${SITE_PACKAGES}/torchvision" "${ARTIFACT_DIR}/lib/${PYTHON_VERSION}/site-packages/"
    cp -r "${SITE_PACKAGES}/torchvision"*.egg-info "${ARTIFACT_DIR}/lib/${PYTHON_VERSION}/site-packages/" 2>/dev/null || true
    cp -r "${SITE_PACKAGES}/torchvision"*.dist-info "${ARTIFACT_DIR}/lib/${PYTHON_VERSION}/site-packages/" 2>/dev/null || true

    # Copy any native libraries
    if [[ -d "build" ]]; then
        mkdir -p "${ARTIFACT_DIR}/lib"
        find build -name "*.so" -exec cp {} "${ARTIFACT_DIR}/lib/" \; 2>/dev/null || true
    fi

    deactivate

    # Remove unnecessary files (man pages, docs)
    _cleanup_artifact "${ARTIFACT_DIR}"

    # Copy license
    if [[ -f LICENSE ]]; then
        cp LICENSE "${ARTIFACT_DIR}/"
    fi

    # Generate env.sh
    cat > "${ARTIFACT_DIR}/env.sh" << EOF
# torchvision ${PACKAGE_VERSION} environment
export TORCHVISION_PREFIX="${ARTIFACT_DIR}"
export PYTHONPATH="${ARTIFACT_DIR}/lib/${PYTHON_VERSION}/site-packages:\${PYTHONPATH:-}"
export LD_LIBRARY_PATH="${ARTIFACT_DIR}/lib:\${LD_LIBRARY_PATH:-}"
EOF

    # Generate manifest
    generate_artifact_manifest "${ARTIFACT_DIR}" \
        "torchvision" "${PACKAGE_VERSION}" \
        "${PACKAGE_URL}" "BSD-3-Clause" \
        "pytorch"

    log_info "torchvision installed to ${ARTIFACT_DIR}"
}

# =============================================================================
# CALLBACK: custom_test_command
# Verify torchvision installation
# =============================================================================
custom_test_command() {
    log_info "Verifying torchvision installation..."

    # Source pytorch first
    if ! source_artifact pytorch; then
        log_error "pytorch artifact not found for testing"
        return 1
    fi

    # Source torchvision
    if ! source_artifact torchvision "${PACKAGE_VERSION}"; then
        log_error "torchvision artifact not found"
        return 1
    fi

    # Install torchvision in test venv
    pip install -e . --no-build-isolation

    # Run basic import test
    python -c "
import torch
import torchvision
print(f'PyTorch version: {torch.__version__}')
print(f'torchvision version: {torchvision.__version__}')

# Test basic functionality
from torchvision import transforms
t = transforms.ToTensor()
print('transforms module loaded successfully')

# Test models module
from torchvision import models
print('models module loaded successfully')

# Test datasets module
from torchvision import datasets
print('datasets module loaded successfully')

print('All torchvision modules imported successfully')
"
}

# =============================================================================
# Execute the build
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"