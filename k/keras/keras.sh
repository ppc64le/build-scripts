#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : PACKAGE_NAME
# Version       : v1.0.0
# Source repo   : https://github.com/org/repo
# Tested on     : ubuntu_16.04
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Snehlata Mohite <smohite@us.ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="PACKAGE_NAME"
PACKAGE_VERSION="${1:-v1.0.0}"
PACKAGE_URL="https://github.com/org/repo"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# OPTIONAL: Custom environment variables (from original script)
# =============================================================================
export CC_OPT_FLAGS="-mcpu=power8 -mtune=power8"
export TF_NEED_GCP=1
export TF_NEED_HDFS=1
export TF_NEED_JEMALLOC=1
export TF_ENABLE_XLA=1
export TF_NEED_OPENCL=0
export TF_NEED_CUDA=0
export TF_NEED_VERBS=0
export TF_NEED_MKL=0
export KERAS_BACKEND=tensorflow
export TEST_MODE=PEP8
export TEST_MODE=INTEGRATION_TESTS
export KERAS_BACKEND=theano
export THEANO_FLAGS=optimizer=fast_compile

# Custom test command (extracted from original script)
custom_test_command() {
    # TODO: Review and update test commands
    pytest-cov pytest-cache execnet pytest-forked coverage apipkg portpicker
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"