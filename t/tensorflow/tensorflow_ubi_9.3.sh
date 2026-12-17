#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : tensorflow
# Version       : v2.13.0
# Source repo   : https://github.com/tensorflow/tensorflow
# Tested on     : UBI:9.3
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <sai.kiran.nukala@ibm.com>
# -----------------------------------------------------------------------------
# Auto-migrated (fixed) script - REVIEW REQUIRED
#   - Original: tensorflow_ubi_9.3.sh
#   - Has patch commands
#   - Has workaround commands
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="tensorflow"
PACKAGE_VERSION="${1:-v2.13.0}"  # PACKAGE_VERSION updated based on pypi_versions.json input file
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
# NOTE: post_clone removed - yum/dnf install moved to RH_DEP_PKGS

# Apply workarounds after cloning (extracted from original script)
# TODO: Merge with post_clone if both exist
_apply_workarounds() {
    sed -i 's|sha256 = "9dc53f851107eaf87b391136d13b815df97ec8f76dadb487b58b2fc45e624d2c"|sha256 = "534fa658bd845fd974b50b10f444d392dfd0d93768c4a51b61263fd37d851c40"|' tensorflow/workspace2.bzl
    sed -i 's|strip_prefix = "boringssl-c00d7ca810e93780bd0c8ee4eea28f4f2ea4bcdc"|strip_prefix = "boringssl-b9232f9e27e5668bc0414879dcdedb2a59ea75f2"|' tensorflow/workspace2.bzl
    sed -i 's|https://github.com/google/boringssl/archive/c00d7ca810e93780bd0c8ee4eea28f4f2ea4bcdc.tar.gz|https://github.com/google/boringssl/archive/b9232f9e27e5668bc0414879dcdedb2a59ea75f2.tar.gz|' tensorflow/workspace2.bzl
}

# REVIEW - following code was not auto-migrated. See PORTING-NOTES.md for details.
# wdir=`pwd`
# ln -s /usr/bin/python3 /usr/bin/python
# export JAVA_HOME=/usr/lib/jvm/java-11-openjdk
# export PATH=$JAVA_HOME/bin:$PATH
# cd $wdir
# mkdir bazel
# cd bazel
# wget https://github.com/bazelbuild/bazel/releases/download/6.5.0/bazel-6.5.0-dist.zip
# unzip bazel-6.5.0-dist.zip
# env EXTRA_BAZEL_ARGS="--tool_java_runtime_version=local_jdk" bash ./compile.sh
# cp output/bazel /usr/local/bin
# export PATH=/usr/local/bin:$PATH
# pip3 install --upgrade absl-py
# pip3 install --upgrade six==1.10.0
# pip install "numpy<2" "urllib3<1.27" wheel==0.29.0 werkzeug packaging patchelf
# rm -rf /usr/lib/python3/dist-packages/six*
# ln -s /usr/include/locale.h /usr/include/xlocale.h
# cd $wdir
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
# echo "Updating .bazelrc..."
# cat <<EOF >> .bazelrc
# build --define=tflite_with_xnnpack=false
# build:linux --copt="-Wno-stringop-overflow"
# EOF
# echo ".bazelrc updated successfully!"
# echo "Updating tensorflow/workspace2.bzl..."
# sed -i 's|sha256 = "9dc53f851107eaf87b391136d13b815df97ec8f76dadb487b58b2fc45e624d2c"|sha256 = "534fa658bd845fd974b50b10f444d392dfd0d93768c4a51b61263fd37d851c40"|' tensorflow/workspace2.bzl
# sed -i 's|strip_prefix = "boringssl-c00d7ca810e93780bd0c8ee4eea28f4f2ea4bcdc"|strip_prefix = "boringssl-b9232f9e27e5668bc0414879dcdedb2a59ea75f2"|' tensorflow/workspace2.bzl
# sed -i 's|https://github.com/google/boringssl/archive/c00d7ca810e93780bd0c8ee4eea28f4f2ea4bcdc.tar.gz|https://github.com/google/boringssl/archive/b9232f9e27e5668bc0414879dcdedb2a59ea75f2.tar.gz|' tensorflow/workspace2.bzl
# echo "tensorflow/workspace2.bzl updated successfully!"
# bazel query "//tensorflow/tools/pip_package:*"
# if ! (bazel build --jobs=$(nproc) --config=opt //tensorflow/tools/pip_package:build_pip_package --repo_env=WHEEL_NAME=tensorflow_cpu); then
# if ! (bazel test --config=opt -k --jobs=$(nproc) //tensorflow/tools/pip_package/...); then
#     if bazel test --config=opt -k --jobs=$(nproc) //tensorflow/tools/pip_package/... 2>&1 | grep -q "No test targets were found"; then

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"