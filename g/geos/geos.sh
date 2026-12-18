#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : geos
# Version       : 3.12.1
# Source repo   : https://github.com/libgeos/geos
# Tested on     : UBI:9.6
# Language      : C/C++
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <sai.kiran.nukala@ibm.com>
# -----------------------------------------------------------------------------


SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="geos"
PACKAGE_VERSION="${1:-3.12.1}"
PACKAGE_URL="https://github.com/libgeos/geos"

# =============================================================================
# Artifact Declaration (Tier 0 - no dependencies)
# =============================================================================
PROVIDES_ARTIFACT="geos"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ make cmake"
DEB_DEP_PKGS="git gcc g++ make cmake"
SLES_DEP_PKGS="git gcc gcc-c++ make cmake"

# =============================================================================
# Build Configuration
# =============================================================================
SKIP_TESTS="true"
LICENSE_SPDX="LGPL-2.1-or-later"

# =============================================================================
# CALLBACK: custom_install
# Build and install GEOS to artifact directory
# =============================================================================
custom_install() {
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}")"

    if [[ -f "${ARTIFACT_DIR}/env.sh" ]]; then
        log_info "GEOS artifact already exists at ${ARTIFACT_DIR}. Skipping build."
        return 0
    fi

    log_info "Building GEOS ${PACKAGE_VERSION} to ${ARTIFACT_DIR}..."
    mkdir -p "${ARTIFACT_DIR}" build

    cd build
    cmake .. \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_INSTALL_PREFIX="${ARTIFACT_DIR}" \
        -DCMAKE_INSTALL_LIBDIR=lib
    cmake --build . -j"$(nproc)"
    cmake --install .
    cd ..
}

# =============================================================================
# CALLBACK: post_build
# Generate env.sh, manifest and copy license using base.sh helpers
# =============================================================================
post_build() {
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}")"

    _cleanup_artifact "${ARTIFACT_DIR}"
    _copy_license "${ARTIFACT_DIR}"
    _generate_env_sh "${ARTIFACT_DIR}" "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}"

    generate_artifact_manifest "${ARTIFACT_DIR}" \
        "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}" \
        "${PACKAGE_URL}" "${LICENSE_SPDX}"

    log_info "GEOS artifact ready at ${ARTIFACT_DIR}"
}

# =============================================================================
# Execute the build
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/base.sh"
