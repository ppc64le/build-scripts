#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : tesseract
# Version       : 5.5.1
# Source repo   : https://github.com/tesseract-ocr/tesseract
# Tested on     : UBI:9.6
# Language      : C++
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <sai.kiran.nukala@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="tesseract"
PACKAGE_VERSION="${1:-5.5.1}"
PACKAGE_URL="https://github.com/tesseract-ocr/tesseract"

# =============================================================================
# Artifact Declaration
# =============================================================================
PROVIDES_ARTIFACT="tesseract"
BUILD_DEPS="${BUILD_DEPS:-leptonica:1.85.0}"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
# libtiff/libjpeg/libpng/zlib are shared-library deps of the leptonica artifact;
# they must be present here so tesseract can link against libleptonica.so.
RH_DEP_PKGS="git cmake make zlib-devel libjpeg-turbo-devel libpng-devel libtiff-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# Build Configuration
# CMAKE_INSTALL_RPATH_USE_LINK_PATH records the leptonica artifact lib dir in
# libtesseract's RPATH so it resolves without extra LD_LIBRARY_PATH entries.
# =============================================================================
BUILD_SYSTEM="cmake"
CMAKE_OPTS="-DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_INSTALL_RPATH_USE_LINK_PATH=ON -DOPENMP_BUILD=OFF -DBUILD_TRAINING_TOOLS=OFF"
LICENSE_SPDX="Apache-2.0"
SKIP_TESTS=true  # upstream tests need googletest and tessdata, which the artifact build does not provide

# =============================================================================
# CALLBACK: custom_install — build and install with capped parallelism to prevent OOM
# =============================================================================
custom_install() {
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${ARTIFACT_VERSION}")"
    mkdir -p "${ARTIFACT_DIR}"

    log_info "Configuring tesseract with cmake to ${ARTIFACT_DIR}"
    mkdir -p build && cd build
    cmake .. \
        -DCMAKE_INSTALL_PREFIX="${ARTIFACT_DIR}" \
        -DCMAKE_BUILD_TYPE=Release \
        -DBUILD_SHARED_LIBS=ON \
        -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
        ${CMAKE_OPTS}

    local _nproc; _nproc=$(nproc 2>/dev/null || echo 4)
    local jobs=$(( _nproc > 4 ? 4 : _nproc ))
    log_info "Building tesseract with ${jobs} parallel jobs"
    cmake --build . --parallel "${jobs}"

    log_info "Installing tesseract to ${ARTIFACT_DIR}"
    cmake --install .
    cd ..

    _cleanup_artifact "${ARTIFACT_DIR}"
    _copy_license "${ARTIFACT_DIR}"
    _generate_env_sh "${ARTIFACT_DIR}" "${PROVIDES_ARTIFACT}" "${ARTIFACT_VERSION}"

    local deps_array=()
    if [[ -n "${BUILD_DEPS:-}" ]]; then
        for dep in ${BUILD_DEPS}; do
            deps_array+=("${dep}")
        done
    fi

    generate_artifact_manifest "${ARTIFACT_DIR}" \
        "${PROVIDES_ARTIFACT}" "${ARTIFACT_VERSION}" \
        "${PACKAGE_URL}" "${LICENSE_SPDX}" \
        "${deps_array[@]}"

    log_info "Build complete: ${ARTIFACT_DIR}"
}

# =============================================================================
# Execute the build
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/base.sh"


