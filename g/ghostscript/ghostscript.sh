#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : ghostscript
# Version       : 10.03.1
# Source repo   : https://github.com/ArtifexSoftware/ghostpdl
# Tested on     : UBI 9.6
# Language      : C
# Script License: Apache License, Version 2.0
# Maintainer    : Sanket-Kumbhar <Sanket.Kumbhar@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# Package metadata
# =============================================================================
PACKAGE_NAME="ghostpdl"
PACKAGE_VERSION="${1:-ghostpdl-10.03.1}"
PACKAGE_URL="https://github.com/ArtifexSoftware/ghostpdl"

# =============================================================================
# Artifact Declaration (Tier 0 - no dependencies)
# =============================================================================
PROVIDES_ARTIFACT="ghostscript"

# =============================================================================
# Build dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ make autoconf automake libtool wget tar gzip which \
libjpeg-turbo-devel libpng-devel libtiff-devel zlib-devel freetype-devel \
fontconfig-devel lcms2-devel libxml2-devel openjpeg2-devel"

DEB_DEP_PKGS=""

SLES_DEP_PKGS=""

# =============================================================================
# CALLBACK: post_build 
# =============================================================================
post_build() {
    log_info "Running post build"
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${ARTIFACT_VERSION}")"
    echo "export CMAKE_PREFIX_PATH=\"\${GHOSTSCRIPT_PREFIX}:\${CMAKE_PREFIX_PATH:-}\"" >> "${ARTIFACT_DIR}/env.sh"
}

# =============================================================================
# Build Configuration
# =============================================================================
CMAKE_OPTS="--disable-gtk --without-cups"
LICENSE_SPDX="AGPL-3.0-or-later"
SKIP_TESTS=true


# =============================================================================
# Execute template
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/base.sh"