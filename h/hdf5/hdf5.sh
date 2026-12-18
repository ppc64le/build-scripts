#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : hdf5
# Version       : hdf5-1_14_3
# Source repo   : https://github.com/HDFGroup/hdf5
# Tested on     : UBI:9.6
# Language      : C/C++/Fortran
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <sai.kiran.nukala@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="hdf5"
PACKAGE_VERSION="${1:-hdf5-1_14_3}"
PACKAGE_URL="https://github.com/HDFGroup/hdf5"

# Normalize a plain version (e.g. 1.12.1) to the upstream tag format:
#   <= 1.14.3 -> hdf5-1_12_1 / hdf5-1_14_3 ; >= 1.14.4 -> hdf5_1.14.6
# Anything else (already a tag) is used unchanged.
if [[ "${PACKAGE_VERSION}" =~ ^[0-9]+\.[0-9]+ ]]; then
    pkg_ver=(${PACKAGE_VERSION//./ })
    if [[ ${pkg_ver[0]} -eq 1 && ( ${pkg_ver[1]} -lt 14 || ( ${pkg_ver[1]} -eq 14 && ${pkg_ver[2]:-0} -le 3 ) ) ]]; then
        PACKAGE_VERSION="hdf5-${PACKAGE_VERSION//./_}"
    else
        PACKAGE_VERSION="hdf5_${PACKAGE_VERSION}"
    fi
fi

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
# Build Configuration
# =============================================================================
SKIP_TESTS=true
LICENSE_SPDX="BSD-3-Clause"

# =============================================================================
# CALLBACK: custom_install — build hdf5 with CMake (threadsafe, C++, Fortran, zlib) into the artifact dir
# =============================================================================
custom_install() {
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}")"

    if [[ ! -f "${ARTIFACT_DIR}/env.sh" ]]; then
        mkdir -p "${ARTIFACT_DIR}" build
        cd build

        log_info "Configuring hdf5 ${PACKAGE_VERSION} with CMake"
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

        log_info "Building hdf5"
        cmake --build . --parallel "$(nproc)"

        log_info "Installing hdf5 to ${ARTIFACT_DIR}"
        cmake --install .
        cd ..

        # Use base.sh helpers for standard post-build tasks
        _cleanup_artifact "${ARTIFACT_DIR}"
        if [[ -f COPYING ]]; then
            cp COPYING "${ARTIFACT_DIR}/LICENSE"
        elif [[ -f LICENSE ]]; then
            cp LICENSE "${ARTIFACT_DIR}/LICENSE"
        fi
        _generate_env_sh "${ARTIFACT_DIR}" "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}"
        generate_artifact_manifest "${ARTIFACT_DIR}" \
            "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}" \
            "${PACKAGE_URL}" "${LICENSE_SPDX}"
    else
        log_info "Artifact already exists at ${ARTIFACT_DIR}"
    fi
}

# =============================================================================
# Execute the build
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/base.sh"

