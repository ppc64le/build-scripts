#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : hdf5
# Version       : hdf5-1_14_3
# Source repo   : https://github.com/HDFGroup/hdf5
# Tested on     : UBI:9.3
# Language      : C/C++/Fortran
# Script License: Apache License, Version 2 or later
# Maintainer    : IBM
#
# Notes:
#   - Tier 0 artifact provider (no native dependencies)
#   - Hierarchical Data Format 5 library
#   - Required by h5py and many scientific packages
#   - Tags use format hdf5-1_14_3 (underscores)
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="hdf5"
PACKAGE_VERSION="${1:-hdf5-1_14_3}"
PACKAGE_URL="https://github.com/HDFGroup/hdf5"

# =============================================================================
# Artifact Declaration (Tier 0 - no dependencies)
# =============================================================================
PROVIDES_ARTIFACT="hdf5"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ gcc-gfortran make cmake zlib-devel openssl-devel"
DEB_DEP_PKGS="git gcc g++ gfortran make cmake zlib1g-dev libssl-dev"
SLES_DEP_PKGS="git gcc gcc-c++ gcc-fortran make cmake zlib-devel libopenssl-devel"

# =============================================================================
# CALLBACK: post_clone
# =============================================================================
post_clone() {
    git submodule update --init
}

# =============================================================================
# CALLBACK: custom_install
# hdf5 needs specific cmake options for thread-safe builds
# =============================================================================
custom_install() {
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}")"

    if [[ -f "${ARTIFACT_DIR}/env.sh" ]]; then
        log_info "Artifact already exists at ${ARTIFACT_DIR}"
        return 0
    fi

    mkdir -p "${ARTIFACT_DIR}" build
    cd build

    cmake .. \
        -DCMAKE_INSTALL_PREFIX="${ARTIFACT_DIR}" \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_INSTALL_LIBDIR=lib \
        -DHDF5_ENABLE_Z_LIB_SUPPORT=ON \
        -DHDF5_BUILD_CPP_LIB=ON \
        -DHDF5_BUILD_FORTRAN=ON \
        -DHDF5_ENABLE_THREADSAFE=ON \
        -DALLOW_UNSUPPORTED=ON \
        -DHDF5_BUILD_EXAMPLES=OFF \
        -DBUILD_TESTING=OFF

    cmake --build . --parallel "$(nproc)"
    cmake --install .
    cd ..

    # Use base.sh helpers for standard post-build tasks
    _cleanup_artifact "${ARTIFACT_DIR}"
    cp COPYING "${ARTIFACT_DIR}/LICENSE"  # Non-standard license filename
    _generate_env_sh "${ARTIFACT_DIR}" "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}"
    generate_artifact_manifest "${ARTIFACT_DIR}" \
        "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}" \
        "${PACKAGE_URL}" "${LICENSE_SPDX}"
}

# =============================================================================
# Build Configuration
# =============================================================================
SKIP_TESTS=true
LICENSE_SPDX="BSD-3-Clause"

# =============================================================================
# Execute the build
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/base.sh"