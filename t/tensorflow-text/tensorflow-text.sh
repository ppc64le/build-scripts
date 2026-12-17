#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : tensorflow-text
# Version       : v2.18.1
# Source repo   : https://github.com/tensorflow/text
# Tested on     : UBI:9.3
# Language      : C++/Python (Bazel build system)
# Script License: Apache License, Version 2 or later
# Maintainer    : IBM
#
# Disclaimer    : This script has been tested in root mode on given
# ==========      platform using the mentioned version of the package.
#                 It may not work as expected with newer versions of the
#                 package and/or distribution. In such case, please
#                 contact "Maintainer" of this script.
#
# BLOCKED: Bazel build system + TensorFlow dependency
#   - Uses Bazel, not python -m build
#   - Requires TensorFlow built from source first
#   - 15+ packages must be built from source
#   - 124KB patch file for build fixes
#
# This script validates the environment and fails when Bazel is invoked.
# Legacy scripts: build-scripts/t/tensorflow-text/tensorflow_text_*.sh
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="text"
PACKAGE_VERSION="${1:-v2.18.1}"
PACKAGE_URL="https://github.com/tensorflow/text"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ python3-devel python3-pip"
DEB_DEP_PKGS="git gcc g++ python3-dev python3-pip python3-venv"
SLES_DEP_PKGS="git gcc gcc-c++ python3-devel python3-pip"

# =============================================================================
# CALLBACK: pre_clone
# tensorflow-text uses Bazel build system
# =============================================================================
pre_clone() {
    log_warn "tensorflow-text uses Bazel build system"
    log_warn "This is a blocked package - requires TensorFlow built from source"

    # Stub bazel - tensorflow-text build requires it
    stub_unsupported_tool "bazel" "Bazel build system (TensorFlow ecosystem)"
    stub_unsupported_tool "bazelisk" "Bazel launcher"
}

# =============================================================================
# CALLBACK: pre_build
# Check for tensorflow dependency
# =============================================================================
pre_build() {
    log_info "Checking TensorFlow dependency..."

    # Try to import tensorflow - will fail without custom build
    if ! python -c "import tensorflow" 2>/dev/null; then
        log_error "======================================================="
        log_error "BLOCKED: TensorFlow not available"
        log_error "======================================================="
        log_error "tensorflow-text requires TensorFlow built from source."
        log_error ""
        log_error "TensorFlow build requirements:"
        log_error "  - Bazel build system"
        log_error "  - ~1000 lines of build orchestration"
        log_error "  - Many C++ dependencies (protobuf, grpc, etc.)"
        log_error ""
        log_error "Use legacy script: build-scripts/t/tensorflow-text/"
        log_error "======================================================="
        return 1
    fi
}

# =============================================================================
# Execute the build
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"