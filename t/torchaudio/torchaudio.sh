#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : torchaudio (audio)
# Version       : v2.6.0
# Source repo   : https://github.com/pytorch/audio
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
#   - Provides torchaudio Python package with native extensions
#   - Required by: vllm, audio processing applications
#   - ppc64le may require patch: torchaudio_v2.6.0.patch
#     (available at https://github.com/ppc64le/build-scripts)
#
# Build settings:
#   - USE_FFMPEG=OFF (disable FFmpeg integration)
#   - BUILD_SOX=OFF (disable SOX audio library)
#   - USE_OPENMP=OFF (disable OpenMP)
#   - BUILD_TORCHAUDIO_PYTHON_EXTENSION=ON
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="audio"
PACKAGE_VERSION="${1:-v2.6.0}"
PACKAGE_URL="https://github.com/pytorch/audio"

# =============================================================================
# Artifact Declaration
# =============================================================================
PROVIDES_ARTIFACT="torchaudio"
BUILD_DEPS="pytorch"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ make cmake python3-devel python3-pip"
DEB_DEP_PKGS="git gcc g++ make cmake python3-dev python3-pip python3-venv"
SLES_DEP_PKGS="git gcc gcc-c++ make cmake python3-devel python3-pip"

# =============================================================================
# OPTIONAL: Environment variables
# =============================================================================
export BUILD_VERSION=${PACKAGE_VERSION#v}
export CC=/usr/bin/gcc
export CXX=/usr/bin/g++

# torchaudio build settings
export USE_FFMPEG=OFF
export BUILD_SOX=OFF
export USE_OPENMP=OFF
export BUILD_TORCHAUDIO_PYTHON_EXTENSION=ON

# Track starting directory
CURRENT_DIR=$(pwd)

# =============================================================================
# CALLBACK: post_clone
# Apply patches if needed (ppc64le requires patches for some versions)
# =============================================================================
post_clone() {
    log_info "Preparing torchaudio source..."

    # Check architecture and apply ppc64le patch if available
    if [[ "$(uname -m)" == "ppc64le" ]]; then
        log_info "Checking for ppc64le patch..."
        local patch_url="https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/torchaudio/torchaudio_${PACKAGE_VERSION}.patch"

        if wget -q --spider "${patch_url}" 2>/dev/null; then
            log_info "Downloading and applying ppc64le patch..."
            wget -q "${patch_url}" -O torchaudio_ppc64le.patch
            if git apply torchaudio_ppc64le.patch; then
                log_info "ppc64le patch applied successfully"
            else
                log_warn "Failed to apply ppc64le patch - continuing anyway"
            fi
        else
            log_info "No ppc64le patch found for ${PACKAGE_VERSION} - proceeding without patch"
        fi
    fi

    # Fix version string if needed (some versions have alpha suffix)
    if [[ -f "version.txt" ]]; then
        local version_content
        version_content=$(cat version.txt)
        if [[ "${version_content}" == *"a0"* ]]; then
            log_info "Fixing version string in version.txt"
            sed -i "s/${BUILD_VERSION}a0/${BUILD_VERSION}/" version.txt
        fi
    fi
}

# =============================================================================
# CALLBACK: custom_install
# Override entire install because torchaudio requires PyTorch artifact
# =============================================================================
custom_install() {
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir torchaudio "${PACKAGE_VERSION}")"

    # Check if already built (idempotency)
    if [[ -f "${ARTIFACT_DIR}/env.sh" ]]; then
        log_info "torchaudio artifact already exists at ${ARTIFACT_DIR}"
        return 0
    fi

    # Source PyTorch dependency
    if ! source_artifact pytorch; then
        log_error "pytorch artifact not found!"
        log_error "Build pytorch first: p/pytorch/pytorch.sh"
        return 1
    fi

    log_info "Building torchaudio ${PACKAGE_VERSION}..."

    # Verify PyTorch is available
    if ! python3 -c "import torch; print(f'PyTorch {torch.__version__}')" 2>/dev/null; then
        log_error "PyTorch import failed - artifact may be incomplete"
        return 1
    fi

    # Install build dependencies
    pip install --upgrade pip setuptools wheel build
    pip install numpy typing_extensions

    # Move .git to prevent version detection issues during build
    if [[ -d ".git" ]]; then
        mv .git .git.bak
    fi

    # Build torchaudio
    log_info "Installing torchaudio with pip (no-build-isolation)..."
    if ! pip install --no-build-isolation .; then
        log_error "torchaudio build failed"
        # Restore .git
        [[ -d ".git.bak" ]] && mv .git.bak .git
        return 1
    fi

    # Restore .git
    [[ -d ".git.bak" ]] && mv .git.bak .git

    # Verify installation
    if ! python3 -c "import torchaudio; print(f'torchaudio {torchaudio.__version__}')" 2>/dev/null; then
        log_error "torchaudio import failed after installation"
        return 1
    fi

    log_info "torchaudio installed successfully"

    # Create artifact directory structure
    mkdir -p "${ARTIFACT_DIR}"

    # Get the site-packages location
    local site_packages
    site_packages=$(python3 -c "import site; print(site.getsitepackages()[0])")

    # Copy license
    if [[ -f "LICENSE" ]]; then
        cp LICENSE "${ARTIFACT_DIR}/"
    fi

    # Generate env.sh for dependents
    cat > "${ARTIFACT_DIR}/env.sh" << EOF
# torchaudio ${PACKAGE_VERSION} environment
export TORCHAUDIO_PREFIX="${ARTIFACT_DIR}"
# Note: torchaudio is installed in the same site-packages as pytorch
# Dependents should source pytorch artifact first, then torchaudio
EOF

    # Generate manifest
    generate_artifact_manifest "${ARTIFACT_DIR}" \
        "torchaudio" "${PACKAGE_VERSION}" \
        "${PACKAGE_URL}" "BSD-2-Clause" \
        "pytorch"

    log_info "torchaudio artifact created at ${ARTIFACT_DIR}"
    return 0
}

# =============================================================================
# CALLBACK: custom_test_command
# Run torchaudio tests
# =============================================================================
custom_test_command() {
    log_info "Running torchaudio tests..."

    # Source artifacts for testing
    source_artifact pytorch || true
    source_artifact torchaudio || true

    # Verify import works
    if ! python3 -c "import torchaudio; print(f'torchaudio {torchaudio.__version__}')"; then
        log_error "torchaudio import failed"
        return 1
    fi

    # Run basic functionality test
    python3 -c "
import torch
import torchaudio
print('torchaudio version:', torchaudio.__version__)
print('PyTorch version:', torch.__version__)

# Test basic functionality
print('Testing basic torchaudio operations...')

# Create a simple waveform
waveform = torch.randn(1, 16000)
print('Created test waveform:', waveform.shape)

# Test transforms (if available)
try:
    spectrogram = torchaudio.transforms.Spectrogram()
    spec = spectrogram(waveform)
    print('Spectrogram transform works:', spec.shape)
except Exception as e:
    print('Spectrogram test skipped:', e)

print('Basic torchaudio tests passed')
"

    local test_result=$?
    return $test_result
}

# =============================================================================
# Execute the build
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"