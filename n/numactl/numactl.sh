#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : numactl
# Version       : v2.0.19
# Source repo   : https://github.com/numactl/numactl
# Tested on     : UBI:9.3
# Language      : C
# Script License: Apache License, Version 2 or later
# Maintainer    : IBM
#
# Notes:
#   - Tier 0 artifact provider (no native dependencies)
#   - NUMA (Non-Uniform Memory Access) policy control library
#   - Required by vllm for memory/CPU affinity
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="numactl"
PACKAGE_VERSION="${1:-v2.0.19}"
PACKAGE_URL="https://github.com/numactl/numactl"

# =============================================================================
# Artifact Declaration (Tier 0 - no dependencies)
# =============================================================================
PROVIDES_ARTIFACT="numactl"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc make autoconf automake libtool"
DEB_DEP_PKGS="git gcc make autoconf automake libtool"
SLES_DEP_PKGS="git gcc make autoconf automake libtool"

# =============================================================================
# Build Configuration
# base.sh auto-detects autoconf (via autogen.sh)
# =============================================================================
CONFIGURE_OPTS=""
LICENSE_FILE="LICENSE.GPL2"
LICENSE_SPDX="GPL-2.0"
SKIP_TESTS=true

# =============================================================================
# Upstream ships a pre-generated configure but not its auxiliary files
# (config.guess, config.sub, ltmain.sh, install-sh, ...), so regenerate them
# =============================================================================
pre_build() {
    log_info "Running autoreconf to generate missing autotools auxiliary files"
    autoreconf -fiv
}

# =============================================================================
# Execute the build
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/base.sh"
