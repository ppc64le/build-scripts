#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : RHEL
# Version       : 1.3.1
# Source repo   : https://github.com/tensorflow/tensorflow
# Tested on     : rhel_7.4
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sandip Giri <sgiri@us.ibm.com>
# -----------------------------------------------------------------------------
# WARNING: Auto-migrated script - REVIEW REQUIRED
#   - Original: tensorflow_1.3.1_gpu_rhel_7.4.sh
#   - Has patch commands
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="RHEL"
PACKAGE_VERSION="${1:-1.3.1}"
PACKAGE_URL="https://github.com/tensorflow/tensorflow"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="&& atlas autoconf blas curl gcc-c++ git h5py hdf5-devel.ppc64le install java-1.8.0-openjdk-devel.ppc64le lapack libcurl-devel.ppc64le libtool make numpy openblas-devel.ppc64le pandas patch pip portpicker python-devel.ppc64le python-pip python-virtualenv.noarch python-wheel scikit-learn scipy six sudo swig touch unzip wget wheel which zip"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# OPTIONAL: Custom environment variables (from original script)
# =============================================================================
export JRE_HOME=${JAVA_HOME}/jre

# =============================================================================
# OPTIONAL: Callback functions for custom logic
# =============================================================================

# Apply patches after cloning (extracted from original script)
post_clone() {
    # TODO: Review and update patch commands from original script
    numpy openblas-devel.ppc64le python-virtualenv.noarch libcurl-devel.ppc64le patch hdf5-devel.ppc64le && \
    patch -p1 < $wdir/patches_rhel74/denormal_test_ppc_TF1.3.1.patch && \
    patch -p1 < $wdir/patches_rhel74/sparse_matmul_op_ppc_TF1.3.1.patch && \
    patch -p1 < $wdir/patches_rhel74/update-highwayhash_TF1.3.1.patch && \
    patch -p1 < $wdir/patches_rhel74/denormal_test_ppc_TF1.3.1.patch && \
}

# REVIEW - following code was not auto-migrated. See PORTING-NOTES.md for details.
# export JAVA_HOME=/usr/lib/jvm/java-1.8.0-openjdk
# export JRE_HOME=${JAVA_HOME}/jre
# export PATH=${JAVA_HOME}/bin:$PATH
# wdir=`pwd`
# 	wget https://storage.googleapis.com/golang/go1.8.1.linux-ppc64le.tar.gz && \
# 	sudo tar -C /usr/local -xzf go1.8.1.linux-ppc64le.tar.gz && \
# export PATH=$PATH:/usr/local/go/bin
# cd $wdir
# mkdir bazel && cd bazel &&
# wget https://github.com/bazelbuild/bazel/releases/download/0.5.4/bazel-0.5.4-dist.zip  && \
# 	 unzip bazel-0.5.4-dist.zip  && \
#   	 chmod -R +w . && \
# 	 ./compile.sh && \
# 	 export PATH=$PATH:$wdir/bazel/output
# cd $wdir
# wget https://dl.fedoraproject.org/pub/epel/epel-release-latest-7.noarch.rpm && \
#         sudo rpm -ivh epel-release-latest-7.noarch.rpm && \
# git clone --recurse-submodules https://github.com/tensorflow/tensorflow && \
#         cd tensorflow && \
#         git checkout v1.3.1 && \
# 	patch -p1 < $wdir/patches_rhel74/denormal_test_ppc_TF1.3.1.patch && \
#         patch -p1 < $wdir/patches_rhel74/sparse_matmul_op_ppc_TF1.3.1.patch && \
#         patch -p1 < $wdir/patches_rhel74/update-highwayhash_TF1.3.1.patch && \
#         export CC_OPT_FLAGS="-mcpu=power8 -mtune=power8" && \
#         export GCC_HOST_COMPILER_PATH=/usr/bin/gcc && \
#         export PYTHON_BIN_PATH=/usr/bin/python && \
#         export USE_DEFAULT_PYTHON_LIB_PATH=1 && \
#         export TF_NEED_GCP=1 && \
#         export TF_NEED_HDFS=1 && \
#         export TF_NEED_JEMALLOC=1 && \
#         export TF_ENABLE_XLA=1 && \
#         export TF_NEED_OPENCL=0 && \
#         export TF_NEED_CUDA=1 && \
#  	export TF_CUDA_VERSION=8.0 && \
# 	export CUDA_TOOLKIT_PATH=/usr/local/cuda-8.0 && \
# 	export TF_CUDA_COMPUTE_CAPABILITIES=3.5,3.7,5.2,6.0 && \
# 	export CUDNN_INSTALL_PATH=/usr/local/cuda-8.0 && \
# 	export TF_CUDNN_VERSION=6 && \
# 	export TF_NEED_MKL=0 && \
# 	export TF_NEED_VERBS=0 && \
# 	export TF_NEED_MPI=0 && \
# 	export TF_CUDA_CLANG=0 && \
#         ./configure && \
#         bazel build --config=opt --config=cuda //tensorflow/tools/pip_package:build_pip_package --local_resources=32000,8,1.0 && \
#         sudo bazel-bin/tensorflow/tools/pip_package/build_pip_package /tmp/tensorflow_pkg && \
#         sudo pip install /tmp/tensorflow_pkg/tensorflow-1.3.1*

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"