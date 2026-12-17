#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : SLES
# Version       : 1.2.1
# Source repo   : https://github.com/tensorflow/tensorflow
# Tested on     : SLES 12 SP2
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sandip Giri <sgiri@us.ibm.com>
# -----------------------------------------------------------------------------
# WARNING: Auto-migrated script - REVIEW REQUIRED
#   - Original: tensorflow_1.2.1_sles.sh
#   - Has patch commands
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="SLES"
PACKAGE_VERSION="${1:-1.2.1}"
PACKAGE_URL="https://github.com/tensorflow/tensorflow"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS=""
DEB_DEP_PKGS=""
SLES_DEP_PKGS="&& 2>&1 atlascpp-devel autoconf bazel bazel-bin/tensorflow/tools/pip_package/build_pip_package blas-devel build curl gcc gcc-c++ gcc-fortran gcc48 gcc48-c++ git install java-1_8_0-openjdk-devel libcurl-devel libtool ln make openblas-devel opt patch pip python-curses python-devel python-wheel python2-numpy python2-numpy-devel python2-pip python2-virtualenv rm six sudo swig test touch unzip wget wheel zip"

# =============================================================================
# OPTIONAL: Custom environment variables (from original script)
# =============================================================================
export JRE_HOME=${JAVA_HOME}/jre && \

# =============================================================================
# OPTIONAL: Callback functions for custom logic
# =============================================================================

# Apply patches after cloning (extracted from original script)
post_clone() {
    # TODO: Review and update patch commands from original script
    python2-numpy python2-numpy-devel gcc-fortran openblas-devel python2-virtualenv libcurl-devel patch python-curses && \
    patch -p1 < $wdir/patches/cast_op_test_ppc64le.patch && \
    patch -p1 < $wdir/patches/denormal_test_ppc.patch && \
    patch -p1 < $wdir/patches/larger-tolerence-in-linalg_grad_test.patch && \
    patch -p1 < $wdir/patches/platform_profile_utils_cpu_utils_test_ppc64le.patch && \
}

# REVIEW - following code was not auto-migrated. See PORTING-NOTES.md for details.
# wdir=`pwd`
# git clone --recurse-submodules https://github.com/tensorflow/tensorflow
# cd tensorflow
# git checkout v1.2.1
# export JAVA_HOME=/usr/lib64/jvm/java-1.8.0-openjdk && \
# export JRE_HOME=${JAVA_HOME}/jre && \
# export PATH=${JAVA_HOME}/bin:$PATH
# 	wget https://storage.googleapis.com/golang/go1.8.1.linux-ppc64le.tar.gz && \
# 	sudo tar -C /usr/local -xzf go1.8.1.linux-ppc64le.tar.gz && \
# export PATH=$PATH:/usr/local/go/bin
# cd $wdir
# mkdir bazel && cd bazel && \
# wget https://github.com/bazelbuild/bazel/releases/download/0.4.5/bazel-0.4.5-dist.zip  && \
# 	unzip bazel-0.4.5-dist.zip  && \
# 	chmod -R +w . && \
# 	./compile.sh  && \
# 	export PATH=$PATH:$wdir/bazel/output
# cd $wdir
# 	sudo pip install portpicker scipy py-cpuinfo psutil sklearn
# cd tensorflow
# patch -p1 < $wdir/patches/cast_op_test_ppc64le.patch && \
#         patch -p1 < $wdir/patches/denormal_test_ppc.patch && \
#         patch -p1 < $wdir/patches/larger-tolerence-in-linalg_grad_test.patch && \
#         patch -p1 < $wdir/patches/platform_profile_utils_cpu_utils_test_ppc64le.patch && \
#         patch -p1 < $wdir/patches/sparse_matmul_op_ppc.patch && \
#         patch -p1 < $wdir/patches/update-highwayhash.patch && \
# 	patch -p1 < $wdir/patches/mfcc_test.patch && \
#         patch -p1 < $wdir/patches/Fix_for_summary_image_op_test_on_ppc64le.patch && \
#         cp $wdir/patches/packetmath_altivec.patch  $wdir/tensorflow/third_party/eigen3/ && \
#         patch -p1 < $wdir/patches/need_to_apply_packetmath_altivec.patch && \
#         export CC_OPT_FLAGS="-mcpu=power8 -mtune=power8" && \
#         export GCC_HOST_COMPILER_PATH=/usr/bin/gcc && \
#         export PYTHON_BIN_PATH=/usr/bin/python && \
#         export USE_DEFAULT_PYTHON_LIB_PATH=1 && \
#         export TF_NEED_GCP=1 && \
#         export TF_NEED_HDFS=1 && \
#         export TF_NEED_JEMALLOC=1 && \
#         export TF_ENABLE_XLA=1 && \
#         export TF_NEED_OPENCL=0 && \
#         export TF_NEED_CUDA=0 && \
#         export TF_NEED_MKL=0 && \
# 	export TF_NEED_VERBS=0 && \
# 	export TF_NEED_MPI=0 && \
# 	export TF_CUDA_CLANG=0 && \
#         ./configure && \

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"