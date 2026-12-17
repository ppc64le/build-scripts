#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : TF_1.8.0
# Version       : 1.8.0
# Source repo   : https://github.com/tensorflow/tensorflow
# Tested on     : RHEL 8.3, UBI 8.3
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Priya Seth <sethp@us.ibm.com>
# -----------------------------------------------------------------------------
# WARNING: Auto-migrated script - REVIEW REQUIRED
#   - Original: tensorflow_1.8.0_cpu_rhel_8.3.sh
#   - Has patch commands
#   - Has workaround commands
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="TF_1.8.0"
PACKAGE_VERSION="${1:-1.8.0}"
PACKAGE_URL="https://github.com/tensorflow/tensorflow"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="atlas-devel autoconf automake blas-devel centos-gpg-keys centos-stream-repos curl epel-release-latest-8.noarch.rpm freetype-devel gcc-c++ gcc-gfortran git hdf5-devel java-1.8.0-openjdk-devel lapack-devel libtool patch python3 python3-devel python3-setuptools python3-virtualenv python3-wheel swig unzip wget zip"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# OPTIONAL: Custom environment variables (from original script)
# =============================================================================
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
    git apply $wdir/tensorflow_1.8.0_png.patch
    git apply $wdir/tensorflow_1.8.0_png.patch
}

# Apply workarounds after cloning (extracted from original script)
# TODO: Merge with post_clone if both exist
_apply_workarounds() {
    sed -i '123s/$/ | echo 0/' ./scripts/bootstrap/compile.sh
}

# REVIEW - following code was not auto-migrated. See PORTING-NOTES.md for details.
# wdir=`pwd`
# wget https://dl.fedoraproject.org/pub/epel/epel-release-latest-8.noarch.rpm
# rm -f epel-release-latest-8.noarch.rpm
# ln -s /usr/bin/python3 /usr/bin/python
# export JAVA_HOME=$(dirname $(dirname $(dirname $(readlink -f $(which java)))))
# mkdir bazel
# cd bazel
# wget https://github.com/bazelbuild/bazel/releases/download/0.10.0/bazel-0.10.0-dist.zip
# unzip bazel-0.10.0-dist.zip
# chmod -R +w .
# sed -i '123s/$/ | echo 0/' ./scripts/bootstrap/compile.sh
# ./compile.sh
# cd $wdir
# export PATH=$PATH:$wdir/bazel/output
# wget -q https://bootstrap.pypa.io/get-pip.py
# python3 get-pip.py
# rm -f get-pip.py
# pip3 install --upgrade setuptools
# pip3 install --upgrade pip
# pip3 install --upgrade virtualenv
# pip3 install --upgrade absl-py
# pip3 install --upgrade six==1.10.0
# pip3 install --upgrade protobuf==3.3.0
# rm -rf /usr/lib/python3/dist-packages/six*
# ln -s /usr/include/locale.h /usr/include/xlocale.h
# pip3 install --no-binary=:all: --upgrade numpy==1.12.0
# pip3 install scipy==0.18.1
# pip3 install scikit-learn==0.19.1
# pip3 install pandas==0.19.2
# pip3 install wheel==0.29.0
# pip3 install portpicker
# pip3 install werkzeug
# pip3 install grpcio
# pip3 install --upgrade astor
# pip3 install --upgrade gast
# pip3 install --upgrade termcolor
# cd $wdir
# git clone https://github.com/tensorflow/tensorflow.git
# cd tensorflow
# git checkout v1.8.0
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
# git apply $wdir/tensorflow_1.8.0_png.patch
# bazel build --config opt //tensorflow/java:tensorflow //tensorflow/java:libtensorflow_jni //tensorflow/java:libtensorflow.jar //tensorflow/tools/lib_package:libtensorflow.tar.gz //tensorflow/tools/lib_package:libtensorflow_jni.tar.gz //tensorflow/java:libtensorflow-src.jar //tensorflow/tools/lib_package:libtensorflow_proto.zip
# bazel test --config opt //tensorflow/java/...

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"