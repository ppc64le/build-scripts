#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : Ubuntu
# Version       : master(1.9.0-rc0)
# Source repo   : https://github.com/tensorflow/tensorflow
# Tested on     : Ubuntu_16.04
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sandip Giri <sgiri@us.ibm.com>
# -----------------------------------------------------------------------------
# WARNING: Auto-migrated script - REVIEW REQUIRED
#   - Original: tensorflow_1.9.0_cpu_ubuntu_16.04.sh
#   - Has patch commands
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="Ubuntu"
PACKAGE_VERSION="${1:-master(1.9.0-rc0)}"
PACKAGE_URL="https://github.com/tensorflow/tensorflow"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS=""
DEB_DEP_PKGS="curl g++ git libatlas-dev libcurl3-dev libfreetype6-dev libhdf5-dev libopenblas-dev libzmq3-dev openjdk-8-jdk patch python-dev python-numpy python-pip rsync swig unzip wget zip"
SLES_DEP_PKGS=""

# =============================================================================
# OPTIONAL: Custom environment variables (from original script)
# =============================================================================
export JRE_HOME=${JAVA_HOME}/jre 
export CC_OPT_FLAGS="-mcpu=power8 -mtune=power8" 
export GCC_HOST_COMPILER_PATH=/usr/bin/gcc 
export PYTHON_BIN_PATH=/usr/bin/python 
export USE_DEFAULT_PYTHON_LIB_PATH=1 
export TF_NEED_GCP=1 
export TF_NEED_HDFS=1 
export TF_NEED_JEMALLOC=1 
export TF_ENABLE_XLA=0 
export TF_NEED_OPENCL=0 
export TF_NEED_CUDA=0
export TF_NEED_MKL=0 
export TF_NEED_VERBS=0 
export TF_NEED_MPI=0 
export TF_CUDA_CLANG=0

# =============================================================================
# OPTIONAL: Callback functions for custom logic
# =============================================================================

# Apply patches after cloning (extracted from original script)
post_clone() {
    # TODO: Review and update patch commands from original script
    patch \
}

# REVIEW - following code was not auto-migrated. See PORTING-NOTES.md for details.
# export JAVA_HOME=/usr/lib/jvm/java-1.8.0-openjdk-ppc64el
# export JRE_HOME=${JAVA_HOME}/jre
# export PATH=${JAVA_HOME}/bin:$PATH
# wdir=`pwd`
# mkdir bazel
# cd bazel
# wget https://github.com/bazelbuild/bazel/releases/download/0.11.1/bazel-0.11.1-dist.zip
# unzip bazel-0.11.1-dist.zip
# chmod -R +w .
# ./compile.sh
# cd $wdir
# export PATH=$PATH:$wdir/bazel/output
# sudo -H pip install --upgrade pip
# sudo -H pip install -U setuptools mock
# sudo -H pip --no-cache-dir install \
# six \
# numpy==1.12.0 \
# wheel \
# portpicker \
# pandas \
# scipy \
# jupyter \
# scikit-learn \
# enum34
# sudo touch /usr/include/stropts.h
# git clone https://github.com/tensorflow/tensorflow.git
# cd tensorflow
# export CC_OPT_FLAGS="-mcpu=power8 -mtune=power8"
# export GCC_HOST_COMPILER_PATH=/usr/bin/gcc
# export PYTHON_BIN_PATH=/usr/bin/python
# export USE_DEFAULT_PYTHON_LIB_PATH=1
# export TF_NEED_GCP=1
# export TF_NEED_HDFS=1
# export TF_NEED_JEMALLOC=1
# export TF_ENABLE_XLA=0
# export TF_NEED_OPENCL=0
# export TF_NEED_CUDA=0
# export TF_NEED_MKL=0
# export TF_NEED_VERBS=0
# export TF_NEED_MPI=0
# export TF_CUDA_CLANG=0
# yes n | ./configure
# bazel build -c opt //tensorflow/tools/pip_package:build_pip_package --local_resources=32000,8,1.0
# sudo bazel-bin/tensorflow/tools/pip_package/build_pip_package /tmp/tensorflow_pkg
# sudo -H pip install /tmp/tensorflow_pkg/tensorflow-*

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"