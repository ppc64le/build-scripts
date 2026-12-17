#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : tensorflow
# Version       : v2.14.1
# Source repo   : https://github.com/tensorflow/tensorflow
# Tested on     : 9.3
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Stuti Wali <Stuti.Wali@ibm.com>
# -----------------------------------------------------------------------------
# Auto-migrated (fixed) script - REVIEW REQUIRED
#   - Original: tensorflow_2.14.1_ubi9.3.sh
#   - Callbacks generated: post_clone 
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="tensorflow"
PACKAGE_VERSION="${1:-v2.14.1}"
PACKAGE_URL="https://github.com/tensorflow/tensorflow"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="atlas-devel autoconf automake bzip2-devel cmake curl-devel freetype-devel gcc-gfortran gcc-toolset-12 gcc-toolset-12-binutils gcc-toolset-12-binutils-devel gcc-toolset-12-gcc-c++ gcc-toolset-12-gcc.ppc64le git java-11-openjdk-devel krb5-devel libffi-devel libjpeg-devel libomp-devel libtool libxcrypt-compat make meson ninja-build openssl-devel patch procps-ng python3.11-devel python3.11-pip rsync sqlite sqlite-devel unzip wget zip zlib zlib-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# OPTIONAL: Custom environment variables (from original script)
# =============================================================================
export CF="${CFLAGS} -Wno-unused-parameter -Wno-old-style-declaration"
export USE_OPENMP=1
export PLATFORM=$(uname -m)
export CC_OPT_FLAGS="-mcpu=${cpu_model} -mtune=${cpu_model}"
export CC_OPT_FLAGS="-mcpu=${cpu_model} -mtune=${cpu_model}"
export TF_PYTHON_VERSION=$(python3.11 --version | awk '{print $2}' | cut -d. -f1,2)
export HERMETIC_PYTHON_VERSION=$(python3.11 --version | awk '{print $2}' | cut -d. -f1,2)
export PYTHON=$(which python3.11)
export SP_DIR=/root/tensorflow/tfenv/lib/python$(python3.11 --version | awk '{print $2}' | cut -d. -f1,2)/site-packages/
export TF_NEED_JEMALLOC=1
export TF_ENABLE_XLA=1
export TF_NEED_OPENCL=0
export TF_NEED_CUDA=0
export TF_NEED_MKL=0
export TF_NEED_VERBS=0
export TF_NEED_MPI=0
export TFCI_WHL_NUMPY_VERSION=1
export CXXFLAGS="$(echo ${CXXFLAGS} | sed -e 's/ -fno-plt//')"
export CFLAGS="$(echo ${CFLAGS} | sed -e 's/ -fno-plt//')"

# =============================================================================
# OPTIONAL: Callback functions for custom logic
# =============================================================================

# Apply patches after cloning (extracted from original script)
post_clone() {
    # TODO: Review and update patch commands from original script
    # yum/dnf install moved to RH_DEP_PKGS
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/tensorflow/tf_2.14.1_fix.patch
    git apply tf_2.14.1_fix.patch
    echo "------------Applied patch successfully---------------------"
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"