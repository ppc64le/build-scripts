#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : tensorflow
# Version       : v2.14.1
# Source repo   : https://github.com/tensorflow/tensorflow
# Tested on     : UBI:9.3
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Stuti Wali <Stuti.Wali@ibm.com>
# -----------------------------------------------------------------------------
# Auto-migrated (fixed) script - REVIEW REQUIRED
#   - Original: tensorflow_2.14.1_ubi9.3.sh
#   - Has patch commands
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="tensorflow"
PACKAGE_VERSION="${1:-v2.14.1}"  # PACKAGE_VERSION updated based on pypi_versions.json input file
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
export LLVM_ENABLE_PDB=0
export CF="${CFLAGS} -Wno-unused-parameter -Wno-old-style-declaration"
export USE_OPENMP=1
export PLATFORM=$(uname -m)
export LD_LIBRARY_PATH=${OPENBLAS_PREFIX}/lib:$LD_LIBRARY_PATH
export PKG_CONFIG_PATH=${OPENBLAS_PREFIX}/lib/pkgconfig:$PKG_CONFIG_PATH
export LD_LIBRARY_PATH=/usr/local/hdf5/:$LD_LIBRARY_PATH
export LD_LIBRARY_PATH=/usr/local/hdf5/lib/:$LD_LIBRARY_PATH
export LD_LIBRARY_PATH=/usr/local/hdf5/include:$LD_LIBRARY_PATH
export CPATH=/usr/local/include:$CPATH
export LIBRARY_PATH=/usr/local/lib:$LIBRARY_PATH
export CPATH=/usr/local/include:$CPATH
export LIBRARY_PATH=/usr/local/lib:$LIBRARY_PATH
export CC_OPT_FLAGS="-mcpu=${cpu_model} -mtune=${cpu_model}"
export CC_OPT_FLAGS="-mcpu=${cpu_model} -mtune=${cpu_model}"
export TF_PYTHON_VERSION=$(python3.11 --version | awk '{print $2}' | cut -d. -f1,2)
export HERMETIC_PYTHON_VERSION=$(python3.11 --version | awk '{print $2}' | cut -d. -f1,2)
export PYTHON_BIN_PATH=$(which python3.11)
export GCC_HOST_COMPILER_PATH=$(which gcc)
export CC=$GCC_HOST_COMPILER_PATH
export PYTHON=$(which python3.11)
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

# =============================================================================
# OPTIONAL: Callback functions for custom logic
# =============================================================================

# Apply patches after cloning (extracted from original script)
post_clone() {
    # TODO: Review and update patch commands from original script
    # yum/dnf install moved to RH_DEP_PKGS

echo "-----------installing openblas................"
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/tensorflow/tf_2.14.1_fix.patch
git apply tf_2.14.1_fix.patch
    echo "------------Applied patch successfully---------------------"
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/tensorflow/tf_2.14.1_fix.patch
    git apply tf_2.14.1_fix.patch
}

# REVIEW - following code was not auto-migrated. See PORTING-NOTES.md for details.
# CURRENT_DIR=$(pwd)
# PACKAGE_DIR=tensorflow
# export LLVM_ENABLE_PDB=0
# export PATH=/opt/rh/gcc-toolset-12/root/usr/bin:$PATH
# python3.11 -m pip install --upgrade pip
# cd $CURRENT_DIR
# git clone https://github.com/OpenMathLib/OpenBLAS
# cd OpenBLAS
# git checkout v0.3.29
# git submodule update --init
# declare -a build_opts
# LDFLAGS=$(echo "${LDFLAGS}" | sed "s/-Wl,--gc-sections//g")
# export CF="${CFLAGS} -Wno-unused-parameter -Wno-old-style-declaration"
# unset CFLAGS
# export USE_OPENMP=1
# build_opts+=(USE_OPENMP=${USE_OPENMP})
# if [ ! -z "$FFLAGS" ]; then
#     export FFLAGS="${FFLAGS/-fopenmp/ }"
#     export FFLAGS="${FFLAGS} -frecursive"
#     export LAPACK_FFLAGS="${FFLAGS}"
# export PLATFORM=$(uname -m)
# build_opts+=(BINARY="64")
# build_opts+=(DYNAMIC_ARCH=1)
# build_opts+=(TARGET="POWER9")
# BUILD_BFLOAT16=1
# build_opts+=(INTERFACE64=0)
# build_opts+=(SYMBOLSUFFIX="")
# build_opts+=(NO_LAPACK=0)
# build_opts+=(USE_THREAD=1)
# build_opts+=(NUM_THREADS=8)
# build_opts+=(NO_AFFINITY=1)
# make ${build_opts[@]} CFLAGS="${CF}" FFLAGS="${FFLAGS}" prefix=${OPENBLAS_PREFIX}
# CFLAGS="${CF}" FFLAGS="${FFLAGS}" make install PREFIX="${OPENBLAS_PREFIX}" ${build_opts[@]}
# export LD_LIBRARY_PATH=${OPENBLAS_PREFIX}/lib:$LD_LIBRARY_PATH
# export PKG_CONFIG_PATH=${OPENBLAS_PREFIX}/lib/pkgconfig:$PKG_CONFIG_PATH
# pkg-config --modversion openblas
# cd $CURRENT_DIR
# git clone https://github.com/HDFGroup/hdf5
# cd hdf5/
# git checkout hdf5-1_12_1
# git submodule update --init
# ./configure --prefix=/usr/local/hdf5 --enable-cxx --enable-fortran  --with-pthread=yes --enable-threadsafe  --enable-build-mode=production --enable-unsupported  --enable-using-memchecker  --enable-clear-file-buffers --with-ssl
# export LD_LIBRARY_PATH=/usr/local/hdf5/:$LD_LIBRARY_PATH
# export LD_LIBRARY_PATH=/usr/local/hdf5/lib/:$LD_LIBRARY_PATH
# export LD_LIBRARY_PATH=/usr/local/hdf5/include:$LD_LIBRARY_PATH
# export HDF5_DIR=/usr/local/hdf5
# cd $CURRENT_DIR
# git clone https://github.com/h5py/h5py.git
# cd h5py/
# git checkout 3.13.0
# python3.11 -m pip install --ignore-installed --force-reinstall "numpy<2"
# python3.11 -m pip install .
# cd $CURRENT_DIR
# python3.11 -c "import h5py; print(h5py.__version__)"
# cd $CURRENT_DIR
# git clone https://github.com/NixOS/patchelf.git
# cd patchelf
# ./bootstrap.sh
# ./configure
# ln -s /usr/local/bin/patchelf /usr/bin/patchelf
# cd $CURRENT_DIR
# git clone https://github.com/alisw/libtirpc
# cd libtirpc
# ./bootstrap
# ./configure --prefix=/usr/local
# make -j$(nproc)
# ldconfig
# export CPATH=/usr/local/include:$CPATH
# export LIBRARY_PATH=/usr/local/lib:$LIBRARY_PATH
# export CPATH=/usr/local/include:$CPATH
# export LIBRARY_PATH=/usr/local/lib:$LIBRARY_PATH
# ls /usr/local/include/tirpc/rpc/types.h
# cd $CURRENT_DIR
# export JAVA_HOME=/usr/lib/jvm/$(ls /usr/lib/jvm/ | grep -P '^(?=.*java-11)(?=.*ppc64le)')
# export PATH=$JAVA_HOME/bin:$PATH
# cd $CURRENT_DIR
# mkdir -p /bazel
# cd /bazel
# wget https://github.com/bazelbuild/bazel/releases/download/6.1.0/bazel-6.1.0-dist.zip
# unzip bazel-6.1.0-dist.zip
# env EXTRA_BAZEL_ARGS="--tool_java_runtime_version=local_jdk" bash ./compile.sh
# cp output/bazel /usr/local/bin
# export PATH=/usr/local/bin:$PATH
# bazel --version
# cd $CURRENT_DIR
# python3.11 -m pip install --upgrade absl-py
# python3.11 -m pip install --upgrade six==1.16.0
# python3.11 -m pip install "numpy<2" "urllib3<1.27" wheel==0.38.4 werkzeug
# ln -s /usr/include/locale.h /usr/include/xlocale.h
# cd $CURRENT_DIR
# cpu_model=$(lscpu | grep "Model name:" | awk -F: '{print $2}' | tr '[:upper:]' '[:lower:]' | cut -d '(' -f1 | cut -d ',' -f1 | xargs)
# export CC_OPT_FLAGS="-mcpu=${cpu_model} -mtune=${cpu_model}"
# echo "CC_OPT_FLAGS set to: ${CC_OPT_FLAGS}"
# export CC_OPT_FLAGS="-mcpu=${cpu_model} -mtune=${cpu_model}"
# export TF_PYTHON_VERSION=$(python3.11 --version | awk '{print $2}' | cut -d. -f1,2)
# export HERMETIC_PYTHON_VERSION=$(python3.11 --version | awk '{print $2}' | cut -d. -f1,2)
# export PYTHON_BIN_PATH=$(which python3.11)
# export GCC_HOST_COMPILER_PATH=$(which gcc)
# export CC=$GCC_HOST_COMPILER_PATH
# export PYTHON=$(which python3.11)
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
# wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/tensorflow/tf_2.14.1_fix.patch
# git apply tf_2.14.1_fix.patch
# yes n | ./configure
# bazel query "//tensorflow/tools/pip_package:*"
# if ! (bazel build -s //tensorflow/tools/pip_package:build_pip_package --config=opt) ; then
# bazel-bin/tensorflow/tools/pip_package/build_pip_package $CURRENT_DIR
# TEST_LOG=$(mktemp)
# bazel test --config=opt -k --jobs=$(nproc) //tensorflow/tools/pip_package/... 2>&1 | tee "$TEST_LOG"
# TEST_EXIT_CODE=${PIPESTATUS[0]}
# TEST_OUTPUT=$(cat "$TEST_LOG")
# if echo "$TEST_OUTPUT" | grep -q "No test targets were found"; then
# elif [ $TEST_EXIT_CODE -ne 0 ]; then

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"