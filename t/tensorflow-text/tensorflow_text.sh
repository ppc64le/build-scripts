#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : text
# Version       : v2.14.0
# Source repo   : https://github.com/tensorflow/text.git
# Tested on     : UBI:9.3
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Anumala Rajesh <Anumala.Rajesh@ibm.com>
# -----------------------------------------------------------------------------
# WARNING: Auto-migrated script - REVIEW REQUIRED
#   - Original: tensorflow_text_ubi_9.3.sh
#   - Has patch commands
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="text"
PACKAGE_VERSION="${1:-v2.14.0}"
PACKAGE_URL="https://github.com/tensorflow/text.git"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="atlas-devel autoconf automake bzip2-devel cmake curl-devel freetype-devel gcc-gfortran gcc-toolset-12-gcc gcc-toolset-12-gcc-c++ gcc-toolset-12-libstdc++-devel git java-11-openjdk-devel libffi-devel libjpeg-devel libomp-devel libtool libxcrypt libxcrypt-compat make meson ninja-build openblas-devel openssl-devel procps-ng python3.11 python3.11-devel python3.11-pip rsync sqlite sqlite-devel unzip wget zip zlib-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# OPTIONAL: Custom environment variables (from original script)
# =============================================================================
export LD_LIBRARY_PATH=${HDF5_PREFIX}/lib:$LD_LIBRARY_PATH
export LD_LIBRARY_PATH=/usr/lib64/:$LD_LIBRARY_PATH
export LD_LIBRARY_PATH=/opt/rh/gcc-toolset-12/root/usr/lib64:$LD_LIBRARY_PATH
export GRPC_PYTHON_BUILD_SYSTEM_OPENSSL=true
export CC_OPT_FLAGS="-mcpu=${cpu_model} -mtune=${cpu_model}"
export CC_OPT_FLAGS="-mcpu=${cpu_model} -mtune=${cpu_model}"
export TF_PYTHON_VERSION=$(python3.11 --version | awk '{print $2}' | cut -d. -f1,2)
export HERMETIC_PYTHON_VERSION=$(python3.11 --version | awk '{print $2}' | cut -d. -f1,2)
export PYTHON_BIN_PATH=$(which python)
export GCC_HOST_COMPILER_PATH=$(which gcc)
export CC=$GCC_HOST_COMPILER_PATH
export PYTHON=/root/tensorflow/tfenv/bin/python
export SP_DIR=/root/tensorflow/tfenv/lib/python$(python3.11 --version | awk '{print $2}' | cut -d. -f1,2)/site-packages/
export USE_DEFAULT_PYTHON_LIB_PATH=1
export TF_NEED_JEMALLOC=1
export TF_ENABLE_XLA=1
export TF_NEED_OPENCL=0
export TF_NEED_CUDA=0
export TF_NEED_MKL=0
export TF_NEED_VERBS=0
export TF_NEED_MPI=0
export TF_CUDA_CLANG=0
export TFCI_WHL_NUMPY_VERSION=1
export CXXFLAGS="$(echo ${CXXFLAGS} | sed -e 's/ -fno-plt//')"
export CFLAGS="$(echo ${CFLAGS} | sed -e 's/ -fno-plt//')"
export PYTHON_BIN_PATH=$(which python3.11)
export NUMPY_INCLUDE_DIR=$(python3.11 -c "import numpy; print(numpy.get_include())")
export CPLUS_INCLUDE_PATH=$NUMPY_INCLUDE_DIR:$CPLUS_INCLUDE_PATH
export C_INCLUDE_PATH=$NUMPY_INCLUDE_DIR:$C_INCLUDE_PATH
export TF_HEADER_DIR=$(python3.11 -c "import tensorflow as tf; print(tf.sysconfig.get_include())")
export TF_SHARED_LIBRARY_DIR=$(python3.11 -c "import tensorflow as tf; print(tf.sysconfig.get_lib())")
export TF_SHARED_LIBRARY_NAME="libtensorflow_framework.so.2"
export BAZEL_CXXOPTS="-std=c++17"
export BAZEL_CXXFLAGS="-std=c++17"
export CC=/opt/rh/gcc-toolset-12/root/usr/bin/gcc
export CXX=/opt/rh/gcc-toolset-12/root/usr/bin/g++

# =============================================================================
# OPTIONAL: Callback functions for custom logic
# =============================================================================

# Apply patches after cloning (extracted from original script)
post_clone() {
    # TODO: Review and update patch commands from original script
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/tensorflow/tf_2.14.1_fix.patch
git apply tf_2.14.1_fix.patch
    echo " --------------------------------------------- Applied patch successfully --------------------------------------------- "
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/tensorflow/tf_2.14.1_fix.patch
    git apply tf_2.14.1_fix.patch
    git apply tf_2.14.1_fix.patch
}

# REVIEW - following code was not auto-migrated. See PORTING-NOTES.md for details.
# CURRENT_DIR=$(pwd)
# PACKAGE_DIR=text/oss_scripts/pip_package
# export PATH=/opt/rh/gcc-toolset-12/root/usr/bin:$PATH
# python3.11 -m pip install --upgrade pip
# python3.11 -m pip install setuptools wheel build "numpy<2"
# echo " --------------------------------------------- Installing dependencies --------------------------------------------- "
# echo " --------------------------------------------- Installing java --------------------------------------------- "
# export JAVA_HOME=/usr/lib/jvm/$(ls /usr/lib/jvm/ | grep -P '^(?=.*java-11)(?=.*ppc64le)')
# export PATH=$JAVA_HOME/bin:$PATH
# cd $CURRENT_DIR
# echo " --------------------------------------------- Installing Swig --------------------------------------------- "
# git clone https://github.com/nightlark/swig-pypi.git
# cd swig-pypi
# python3.11 -m pip install .
# echo " --------------------------------------------- Swig Installed Successfully --------------------------------------------- "
# cd $CURRENT_DIR
# echo " --------------------------------------------- Installing Hdf5 --------------------------------------------- "
# git clone https://github.com/HDFGroup/hdf5
# cd hdf5/
# git checkout hdf5-1_12_1
# git submodule update --init
# export HDF5_PREFIX=/install-deps/hdf5
# ./configure --prefix=$HDF5_PREFIX --enable-cxx --enable-fortran --with-pthread=yes \
#             --enable-threadsafe --enable-build-mode=production --enable-unsupported \
#             --enable-using-memchecker --enable-clear-file-buffers --with-ssl
# make -j$(nproc)
# export LD_LIBRARY_PATH=${HDF5_PREFIX}/lib:$LD_LIBRARY_PATH
# export HDF5_DIR=${HDF5_PREFIX}
# echo " --------------------------------------------- Hdf5 Installed Successfully --------------------------------------------- "
# cd $CURRENT_DIR
# echo " --------------------------------------------- Installing Patchelf --------------------------------------------- "
# git clone https://github.com/NixOS/patchelf.git
# cd patchelf
# ./bootstrap.sh
# ./configure
# ln -s /usr/local/bin/patchelf /usr/bin/patchelf
# echo " --------------------------------------------- Patchelf Successfully Installed --------------------------------------------- "
# cd $CURRENT_DIR
# echo " --------------------------------------------- Downloading Bazel --------------------------------------------- "
# mkdir -p /bazel
# cd /bazel
# wget https://github.com/bazelbuild/bazel/releases/download/6.1.0/bazel-6.1.0-dist.zip
# unzip bazel-6.1.0-dist.zip
# echo " --------------------------------------------- Installing bazel --------------------------------------------- "
# env EXTRA_BAZEL_ARGS="--tool_java_runtime_version=local_jdk" bash ./compile.sh
# cp output/bazel /usr/local/bin
# export PATH=/usr/local/bin:$PATH
# bazel --version
# echo " --------------------------------------------- Bazel Successfully Installed --------------------------------------------- "
# cd $CURRENT_DIR
# echo " --------------------------------------------- Installing dependencies --------------------------------------------- "
# python3.11 -m pip install --upgrade absl-py
# python3.11 -m pip install --upgrade six==1.16.0
# python3.11 -m pip install "numpy<2" wheel==0.38.4 werkzeug
# python3.11 -m pip install "urllib3<1.27,>=1.21.1" requests
# python3.11 -m pip install "protobuf<=4.25.2"
# python3.11 -m pip install tensorflow-datasets
# ln -s /usr/include/locale.h /usr/include/xlocale.h
# export LD_LIBRARY_PATH=/usr/lib64/:$LD_LIBRARY_PATH
# export LD_LIBRARY_PATH=/opt/rh/gcc-toolset-12/root/usr/lib64:$LD_LIBRARY_PATH
# export GRPC_PYTHON_BUILD_SYSTEM_OPENSSL=true
# cd $CURRENT_DIR
# echo " --------------------------------------------- Cloning Tensorflow-io --------------------------------------------- "
# git clone https://github.com/tensorflow/io.git
# cd io
# git checkout v0.35.0
# python3.11 -m pip install --upgrade pip wheel
# python3.11 setup.py -q bdist_wheel --project tensorflow_io_gcs_filesystem
# cd dist
# python3.11 -m pip install tensorflow_io_gcs_filesystem-*-linux_ppc64le.whl
# echo " --------------------------------------------- Tensorflow-io Successfully Installed --------------------------------------------- "
# cd $CURRENT_DIR
# echo " --------------------------------------------- Cloning Tensorflow --------------------------------------------- "
# git clone https://github.com/tensorflow/tensorflow
# cd  tensorflow
# git checkout v2.14.1
# echo " --------------------------------------------- Exporting variable --------------------------------------------- "
# cpu_model=$(lscpu | grep "Model name:" | awk -F: '{print $2}' | tr '[:upper:]' '[:lower:]' | cut -d '(' -f1 | cut -d ',' -f1 | xargs)
# export CC_OPT_FLAGS="-mcpu=${cpu_model} -mtune=${cpu_model}"
# echo "CC_OPT_FLAGS set to: ${CC_OPT_FLAGS}"
# export CC_OPT_FLAGS="-mcpu=${cpu_model} -mtune=${cpu_model}"
# export TF_PYTHON_VERSION=$(python3.11 --version | awk '{print $2}' | cut -d. -f1,2)
# export HERMETIC_PYTHON_VERSION=$(python3.11 --version | awk '{print $2}' | cut -d. -f1,2)
# export PYTHON_BIN_PATH=$(which python)
# export GCC_HOST_COMPILER_PATH=$(which gcc)
# export CC=$GCC_HOST_COMPILER_PATH
# export PYTHON=/root/tensorflow/tfenv/bin/python
# export SP_DIR=/root/tensorflow/tfenv/lib/python$(python3.11 --version | awk '{print $2}' | cut -d. -f1,2)/site-packages/
# export USE_DEFAULT_PYTHON_LIB_PATH=1
# export TF_NEED_JEMALLOC=1
# export TF_ENABLE_XLA=1
# export TF_NEED_OPENCL=0
# export TF_NEED_CUDA=0
# export TF_NEED_MKL=0
# export TF_NEED_VERBS=0
# export TF_NEED_MPI=0
# export TF_CUDA_CLANG=0
# export TFCI_WHL_NUMPY_VERSION=1
# export CXXFLAGS="$(echo ${CXXFLAGS} | sed -e 's/ -fno-plt//')"
# export CFLAGS="$(echo ${CFLAGS} | sed -e 's/ -fno-plt//')"
# echo " --------------------------------------------- Applying patch --------------------------------------------- "
# wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/tensorflow/tf_2.14.1_fix.patch
# git apply tf_2.14.1_fix.patch
# echo " --------------------------------------------- Applied patch successfully --------------------------------------------- "
# export PYTHON_BIN_PATH=$(which python3.11)
# export NUMPY_INCLUDE_DIR=$(python3.11 -c "import numpy; print(numpy.get_include())")
# export CPLUS_INCLUDE_PATH=$NUMPY_INCLUDE_DIR:$CPLUS_INCLUDE_PATH
# export C_INCLUDE_PATH=$NUMPY_INCLUDE_DIR:$C_INCLUDE_PATH
# yes n | ./configure
# echo " --------------------------------------------- Bazel query --------------------------------------------- "
# bazel query "//tensorflow/tools/pip_package:*"
# echo " --------------------------------------------- Bazel query successful --------------------------------------------- "
# bazel build -s //tensorflow/tools/pip_package:build_pip_package --config=opt
# echo " --------------------------------------------- Bazel build successful --------------------------------------------- "
# bazel-bin/tensorflow/tools/pip_package/build_pip_package $CURRENT_DIR
# echo " --------------------------------------------- Build Wheel --------------------------------------------- "
# cd $CURRENT_DIR
# python3.11 -m pip install tensorflow-2.14.1-*-linux_ppc64le.whl
# echo " --------------------------------------------- Wheel installed succesfuly --------------------------------------------- "
# python3.11 -c "import tensorflow as tf; print(tf.__version__)"
# export TF_HEADER_DIR=$(python3.11 -c "import tensorflow as tf; print(tf.sysconfig.get_include())")
# export TF_SHARED_LIBRARY_DIR=$(python3.11 -c "import tensorflow as tf; print(tf.sysconfig.get_lib())")
# export TF_SHARED_LIBRARY_NAME="libtensorflow_framework.so.2"
# export BAZEL_CXXOPTS="-std=c++17"
# export BAZEL_CXXFLAGS="-std=c++17"
# export CC=/opt/rh/gcc-toolset-12/root/usr/bin/gcc
# export CXX=/opt/rh/gcc-toolset-12/root/usr/bin/g++
# cd $CURRENT_DIR
# echo " --------------------------------------------- Cloning Tensorflow-Text --------------------------------------------- "
# cd $CURRENT_DIR/$PACKAGE_DIR
# python3.11 -m pip install . --no-build-isolation
# cd $CURRENT_DIR/$PACKAGE_NAME
# if ! (bazel build --cxxopt='-std=c++17' --experimental_repo_remote_exec //oss_scripts/pip_package:build_pip_package) ; then
#     echo " --------------------------------------------- $PACKAGE_NAME:Install_Fails --------------------------------------------- "
#     echo " --------------------------------------------- $PACKAGE_NAME:Install_Success --------------------------------------------- "
# python3.11 -m pip install --upgrade wheel setuptools build
# ./bazel-bin/oss_scripts/pip_package/build_pip_package $CURRENT_DIR

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"