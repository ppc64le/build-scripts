#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : lame
# Version       : RELEASE__3_100
# Source repo   : https://github.com/enzo1982/lame
# Tested on     : UBI:9.6
# Language      : C / Python Wheel
# Script License: Apache License, Version 2 or later
# Maintainer    : IBM
#
# Notes:
#   - Tier 0 artifact provider (no native dependencies)
#   - MP3 audio encoder library
#   - Required by ffmpeg for MP3 encoding
#   - Tags use format RELEASE__3_100 (double underscore)
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="lame"
PACKAGE_VERSION="${1:-RELEASE__3_100}"
PACKAGE_URL="https://github.com/enzo1982/lame"

# =============================================================================
# Artifact Declaration (Tier 0 - no dependencies)
# =============================================================================
PROVIDES_ARTIFACT="lame"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ make autoconf automake libtool python3 python3-devel python3-pip"
DEB_DEP_PKGS="git gcc g++ make autoconf automake libtool python3 python3-dev python3-pip python3-venv"
SLES_DEP_PKGS="git gcc gcc-c++ make autoconf automake libtool python3 python3-devel python3-pip"

# =============================================================================
# CALLBACK: custom_install
# lame has non-standard version tags (RELEASE__3_100 -> 3.100 for artifact)
# =============================================================================
custom_install() {
    # Parse version: RELEASE__3_100 -> 3.100
    local artifact_version="${PACKAGE_VERSION#RELEASE__}"
    artifact_version="${artifact_version//_/.}"

    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${artifact_version}")"

    if [[ -f "${ARTIFACT_DIR}/env.sh" ]]; then
        log_info "Artifact already exists at ${ARTIFACT_DIR}. Skipping entire build."
        return 0
    fi

    mkdir -p "${ARTIFACT_DIR}"

    ./configure \
        --prefix="${ARTIFACT_DIR}" \
        --disable-dependency-tracking --disable-debug \
        --enable-shared --enable-static --enable-nasm

    make -j"$(nproc)"
    make install

    # Export LD_LIBRARY_PATH so auditwheel can find the compiled shared libraries to repair the wheel
    export LD_LIBRARY_PATH="${ARTIFACT_DIR}/lib:${LD_LIBRARY_PATH:-}"

    # Prepare the python packaging layout
    mkdir -p local/lame
    touch local/lame/__init__.py
    cp -r "${ARTIFACT_DIR}/lib" local/lame/
    cp -r "${ARTIFACT_DIR}/include" local/lame/

    # Copy pyproject.toml from the script directory and replace the version placeholder
    log_info "Preparing pyproject.toml..."
    if [[ -f "${SCRIPT_DIR}/pyproject.toml" ]]; then
        sed "s/{PACKAGE_VERSION}/${artifact_version}/g" "${SCRIPT_DIR}/pyproject.toml" > pyproject.toml
    else
        log_error "Static pyproject.toml template not found in ${SCRIPT_DIR}"
        return 1
    fi
}

# =============================================================================
# CALLBACK: post_build
# Packages the artifact environment and manifest
# =============================================================================
post_build() {
    # Parse version: RELEASE__3_100 -> 3.100
    local artifact_version="${PACKAGE_VERSION#RELEASE__}"
    artifact_version="${artifact_version//_/.}"

    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${artifact_version}")"

    # Use base.sh helpers for standard post-build tasks
    _cleanup_artifact "${ARTIFACT_DIR}"
    _copy_license "${ARTIFACT_DIR}"
    _generate_env_sh "${ARTIFACT_DIR}" "${PROVIDES_ARTIFACT}" "${artifact_version}"
    generate_artifact_manifest "${ARTIFACT_DIR}" \
        "${PROVIDES_ARTIFACT}" "${artifact_version}" \
        "${PACKAGE_URL}" "${LICENSE_SPDX}"
}

# =============================================================================
# Build Configuration
# =============================================================================
BUILD_WHEEL="true"
SKIP_TESTS=true
LICENSE_SPDX="LGPL-2.0-or-later"

# =============================================================================
# Source the Python template to execute the build workflow
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
