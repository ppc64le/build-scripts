#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : tensorflow
# Version       : v2.13.0
# Source repo   : https://github.com/tensorflow/tensorflow
# Tested on     : 9.3
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <sai.kiran.nukala@ibm.com>
# -----------------------------------------------------------------------------
# Auto-migrated (fixed) script - REVIEW REQUIRED
#   - Original: tensorflow_ubi_9.3.sh
#   - Callbacks generated: post_clone 
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="tensorflow"
PACKAGE_VERSION="${1:-v2.13.0}"
PACKAGE_URL="https://github.com/tensorflow/tensorflow"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="atlas-devel autoconf automake freetype-devel gcc-c++ gcc-gfortran git java-11-openjdk-devel libtool patch python3 python3-devel python3-pip python3-setuptools python3-wheel unzip wget zip"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# OPTIONAL: Custom environment variables (from original script)
# =============================================================================
export CC_OPT_FLAGS="-mcpu=power8 -mtune=power8"
export TF_NEED_GCP=1
export TF_NEED_HDFS=1
export TF_NEED_JEMALLOC=1
export TF_ENABLE_XLA=0
export TF_NEED_OPENCL=0
export TF_NEED_CUDA=0
export TF_NEED_MKL=0
export TF_NEED_VERBS=0
export TF_NEED_MPI=0

# =============================================================================
# OPTIONAL: Callback functions for custom logic
# =============================================================================

# Apply patches after cloning (extracted from original script)
# NOTE: post_clone removed - yum/dnf install moved to RH_DEP_PKGS

# Apply workarounds after cloning (extracted from original script)
# TODO: Merge with post_clone if both exist
_apply_workarounds() {
    sed -i 's|sha256 = "9dc53f851107eaf87b391136d13b815df97ec8f76dadb487b58b2fc45e624d2c"|sha256 = "534fa658bd845fd974b50b10f444d392dfd0d93768c4a51b61263fd37d851c40"|' tensorflow/workspace2.bzl
    sed -i 's|strip_prefix = "boringssl-c00d7ca810e93780bd0c8ee4eea28f4f2ea4bcdc"|strip_prefix = "boringssl-b9232f9e27e5668bc0414879dcdedb2a59ea75f2"|' tensorflow/workspace2.bzl
    # sed -i '/system_build_file = \"\/\/third_party\/systemlibs:boringssl.BUILD\",/a \ \ \ \ patch_file = ["//third_party/boringssl:boringssl-for-ppc64le.patch"],' tensorflow/workspace2.bzl
    sed -i 's|https://github.com/google/boringssl/archive/c00d7ca810e93780bd0c8ee4eea28f4f2ea4bcdc.tar.gz|https://github.com/google/boringssl/archive/b9232f9e27e5668bc0414879dcdedb2a59ea75f2.tar.gz|' tensorflow/workspace2.bzl
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"