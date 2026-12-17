#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : keras
# Version       : v2.15.0
# Source repo   : https://github.com/fchollet/keras.git
# Tested on     : ubuntu_16.04
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Snehlata Mohite <smohite@us.ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="keras"
PACKAGE_VERSION="${1:-v2.15.0}"  # Updated from 2.0.8 (not available, >5 years old)
PACKAGE_URL="https://github.com/fchollet/keras.git"
PACKAGE_AVAILABLE_TAGS="v3.13.1,v3.13.0,v3.12.0,v3.11.3,v3.11.2,v3.11.1,v3.11.0,v3.10.0,v3.9.2,v3.9.1,v3.9.0,v3.8.0,v3.7.0,v3.6.0,v3.5.0,v3.4.1,v3.4.0,v3.3.3,v3.3.2,v3.3.1,..."  # Available git tags for fallback testing

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS=""
DEB_DEP_PKGS="autoconf build-essential curl g++ gfortran git libatlas-base-dev libblas-dev libcupti-dev libcurl3-dev libfreetype6-dev libhdf5-dev libjpeg-dev liblapack-dev libopenblas-dev libopenjpeg-dev libpng3 libtool libxft-dev libzmq3-dev make openjdk-8-jdk pkg-config python python-dev python-pil python-pydot python-setuptools python-yaml swig tk-dev unzip wget zip zlib1g-dev"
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

# REVIEW - following code was not auto-migrated. See PORTING-NOTES.md for details.
# export JAVA_HOME=/usr/lib/jvm/java-1.8.0-openjdk-ppc64el
# export JRE_HOME=${JAVA_HOME}/jre
# export PATH=${JAVA_HOME}/bin:$PATH
# sudo easy_install pip
# sudo pip install numpy pytest graphviz mock image h5py pytz matplotlib \
#     pandas theano six scipy pyparsing pep8 pytest-pep8 pytest-xdist \
#     pytest-cov pytest-cache execnet pytest-forked coverage apipkg portpicker
# mkdir bazel && cd bazel
# wget https://github.com/bazelbuild/bazel/releases/download/0.4.5/bazel-0.4.5-dist.zip
# unzip bazel-0.4.5-dist.zip
# ./compile.sh
# export PATH=$PATH:$WDIR/bazel/output
# cd $WDIR
# sudo touch /usr/include/stropts.h
# git clone --recurse-submodules https://github.com/tensorflow/tensorflow
# cd tensorflow
# git checkout v1.2.1
# export CC_OPT_FLAGS="-mcpu=power8 -mtune=power8"
# export GCC_HOST_COMPILER_PATH=/usr/bin/gcc
# export PYTHON_BIN_PATH=/usr/bin/python
# export USE_DEFAULT_PYTHON_LIB_PATH=1
# export TF_NEED_GCP=1
# export TF_NEED_HDFS=1
# export TF_NEED_JEMALLOC=1
# export TF_ENABLE_XLA=1
# export TF_NEED_OPENCL=0
# export TF_NEED_CUDA=0
# export TF_NEED_VERBS=0
# export TF_NEED_MKL=0
# ./configure
# bazel build --config=opt //tensorflow/tools/pip_package:build_pip_package \
#   --local_resources=32000,8,1.0
# bazel-bin/tensorflow/tools/pip_package/build_pip_package /tmp/tensorflow_pkg
# sudo pip install /tmp/tensorflow_pkg/tensorflow-1.2.1*
# cd $WDIR
# git clone --depth=50 https://github.com/fchollet/keras.git
# cd keras
# python setup.py build
# sudo python setup.py install
# export KERAS_BACKEND=tensorflow
# python -c "import keras.backend" && py.test
# export TEST_MODE=PEP8
# python -c "import keras.backend" && py.test
# export TEST_MODE=INTEGRATION_TESTS
# python -c "import keras.backend" && py.test
# export KERAS_BACKEND=theano
# export THEANO_FLAGS=optimizer=fast_compile
# python -c "import keras.backend" && py.test

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"