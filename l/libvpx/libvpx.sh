#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : libvpx
# Version       : v1.13.1
# Source repo   : https://github.com/webmproject/libvpx
# Tested on     : UBI:9.6
# Language      : C / Python Wheel
# Script License: Apache License, Version 2 or later
# Maintainer    : IBM
#
# Notes:
#   - Tier 0 artifact provider (no native dependencies)
#   - VP8/VP9 video codec library
#   - Required by ffmpeg for video encoding
#   - Has custom ./configure (not autoconf) with arch-specific options
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="libvpx"
PACKAGE_VERSION="${1:-v1.13.1}"
PACKAGE_URL="https://github.com/webmproject/libvpx"

# =============================================================================
# Artifact Declaration (Tier 0 - no dependencies)
# =============================================================================
PROVIDES_ARTIFACT="libvpx"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ make yasm diffutils python3 python3-devel python3-pip"
DEB_DEP_PKGS="git gcc g++ make yasm diffutils python3 python3-dev python3-pip python3-venv"
SLES_DEP_PKGS="git gcc gcc-c++ make yasm diffutils python3 python3-devel python3-pip"

# =============================================================================
# CALLBACK: custom_install
# libvpx has its own configure (not autoconf) with arch-specific options
# =============================================================================
custom_install() {
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}")"

    if [[ -f "${ARTIFACT_DIR}/env.sh" ]]; then
        log_info "Artifact already exists at ${ARTIFACT_DIR}. Skipping entire build."
        return 0
    fi

    mkdir -p "${ARTIFACT_DIR}"

    local cpu_detect=""
    [[ "$(uname -m)" == "ppc64le" ]] && cpu_detect="--enable-runtime-cpu-detect"

    ./configure \
        --prefix="${ARTIFACT_DIR}" \
        --as=yasm \
        --enable-shared --disable-static \
        --disable-install-docs --disable-install-srcs \
        --enable-vp8 --enable-vp9 --enable-vp9-highbitdepth \
        --enable-postproc --enable-pic --enable-experimental \
        ${cpu_detect}

    make -j"$(nproc)"
    make install

    # Export LD_LIBRARY_PATH so auditwheel can find the compiled shared libraries to repair the wheel
    export LD_LIBRARY_PATH="${ARTIFACT_DIR}/lib:${LD_LIBRARY_PATH:-}"

    # Prepare the python packaging layout
    mkdir -p local/libvpx
    touch local/libvpx/__init__.py
    cp -r "${ARTIFACT_DIR}/lib" local/libvpx/
    cp -r "${ARTIFACT_DIR}/include" local/libvpx/

    # Copy pyproject.toml from the script directory and replace the version placeholder
    log_info "Preparing pyproject.toml..."
    if [[ -f "${SCRIPT_DIR}/pyproject.toml" ]]; then
        sed "s/{PACKAGE_VERSION}/${PACKAGE_VERSION#v}/g" "${SCRIPT_DIR}/pyproject.toml" > pyproject.toml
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
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}")"

    # Use base.sh helpers for standard post-build tasks
    _cleanup_artifact "${ARTIFACT_DIR}"
    _copy_license "${ARTIFACT_DIR}"
    _generate_env_sh "${ARTIFACT_DIR}" "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}"
    generate_artifact_manifest "${ARTIFACT_DIR}" \
        "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}" \
        "${PACKAGE_URL}" "${LICENSE_SPDX}"
}

# =============================================================================
# Build Configuration
# =============================================================================
BUILD_WHEEL="true"
SKIP_TESTS=true
LICENSE_SPDX="BSD-3-Clause"

# =============================================================================
# Source the Python template to execute the build workflow
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
