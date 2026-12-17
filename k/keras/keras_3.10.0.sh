#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : keras
# Version       : 3.1.1
# Source repo   : https://github.com/keras-team/keras.git
# Tested on     : UBI 9.5
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Haritha Nagothu <haritha.nagothu2@ibm.com>
# -----------------------------------------------------------------------------
# WARNING: Auto-migrated script - REVIEW REQUIRED
#   - Original: keras_3.10.0_ubi_9.3.sh
#   - Has patch commands
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="keras"
PACKAGE_VERSION="${1:-3.1.1}"
PACKAGE_URL="https://github.com/keras-team/keras.git"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="autoconf automake binutils cmake gcc-toolset-13 gcc-toolset-13-binutils gcc-toolset-13-binutils-devel gcc-toolset-13-gcc-c++ git java-11-openjdk-devel libffi-devel libtool make openssl-devel python3.12-devel python3.12-pip rsync sqlite-devel wget zip zlib zlib-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# OPTIONAL: Custom environment variables (from original script)
# =============================================================================
export LD_LIBRARY_PATH=/opt/rh/gcc-toolset-13/root/usr/lib64:$LD_LIBRARY_PATH
export GCC_HOME=/opt/rh/gcc-toolset-13/root/usr
export CC=$GCC_HOME/bin/gcc
export CXX=$GCC_HOME/bin/g++
export CF="${CFLAGS} -Wno-unused-parameter -Wno-old-style-declaration"
export USE_OPENMP=1
export PLATFORM=$(uname -m)
export LD_LIBRARY_PATH=${OPENBLAS_PREFIX}/lib:$LD_LIBRARY_PATH
export PKG_CONFIG_PATH=${OPENBLAS_PREFIX}/lib/pkgconfig:$PKG_CONFIG_PATH
export LD_LIBRARY_PATH=${HDF5_PREFIX}/lib:$LD_LIBRARY_PATH
export LD_LIBRARY_PATH=${ABSEIL_CPP_PREFIX}/lib:$LD_LIBRARY_PATH
export PKG_CONFIG_PATH=${ABSEIL_CPP_PREFIX}/lib/pkgconfig:$PKG_CONFIG_PATH
export CFLAGS="-I${ML_DIR}/include"
export CXXFLAGS="-I${ML_DIR}/include"
export CC=/opt/rh/gcc-toolset-13/root/bin/gcc
export CXX=/opt/rh/gcc-toolset-13/root/bin/g++
export TF_PYTHON_VERSION=$(python3.12 -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")
export HERMETIC_PYTHON_VERSION=$(python3.12 --version | awk '{print $2}' | cut -d. -f1,2)
export GCC_HOST_COMPILER_PATH=$(which gcc)
export CC=$GCC_HOST_COMPILER_PATH
export GRPC_PYTHON_BUILD_SYSTEM_OPENSSL=true;  
export LDFLAGS="${LDFLAGS} -lrt"
export CFLAGS="-I${HDF5_DIR}/include"
export LDFLAGS="-L${HDF5_DIR}/lib"
export PYTHON_BIN_PATH=$(which python3.12)
export USE_DEFAULT_PYTHON_LIB_PATH=1
export BUILD_TARGET="//tensorflow/tools/pip_package:wheel //tensorflow/tools/lib_package:libtensorflow //tensorflow:libtensorflow_cc${SHLIB_EXT}"

# =============================================================================
# OPTIONAL: Callback functions for custom logic
# =============================================================================

# Apply patches after cloning (extracted from original script)
post_clone() {
    # TODO: Review and update patch commands from original script
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/tensorflow/tf_2.18.1_fix.patch
git apply tf_2.18.1_fix.patch
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/tensorflow/tf_2.18.1_fix.patch
    git apply tf_2.18.1_fix.patch
    git apply tf_2.18.1_fix.patch
}

# REVIEW - following code was not auto-migrated. See PORTING-NOTES.md for details.
# CURRENT_DIR=$(pwd)
# source /opt/rh/gcc-toolset-13/enable
# export PATH=/opt/rh/gcc-toolset-13/root/usr/bin:$PATH
# export PATH=/opt/rh/gcc-toolset-13/root/usr/bin:$PATH
# export LD_LIBRARY_PATH=/opt/rh/gcc-toolset-13/root/usr/lib64:$LD_LIBRARY_PATH
# gcc --version
# export GCC_HOME=/opt/rh/gcc-toolset-13/root/usr
# export CC=$GCC_HOME/bin/gcc
# export CXX=$GCC_HOME/bin/g++
# OS_NAME=$(cat /etc/os-release | grep ^PRETTY_NAME | cut -d= -f2)
# python3.12 -m pip install --upgrade pip
# INSTALL_ROOT="/install-deps"
# mkdir -p $INSTALL_ROOT
# for package in openblas hdf5 abseil tensorflow ; do
#     mkdir -p ${INSTALL_ROOT}/${package}
#     export "${package^^}_PREFIX=${INSTALL_ROOT}/${package}"
#     echo "Exported ${package^^}_PREFIX=${INSTALL_ROOT}/${package}"
# python3.12 -m pip install numpy==2.0.2 cython setuptools wheel ninja pytest
# export JAVA_HOME=/usr/lib/jvm/java-11-openjdk-11.0.25.0.9-3.el9.ppc64le
# export JAVA_HOME=/usr/lib/jvm/$(ls /usr/lib/jvm/ | grep -P '^(?=.*java-)(?=.*ppc64le)')
# export PATH=$JAVA_HOME/bin:$PATH
# cd $CURRENT_DIR
# git clone https://github.com/NixOS/patchelf.git
# cd patchelf
# ./bootstrap.sh
# ./configure
# ln -s /usr/local/bin/patchelf /usr/bin/patchelf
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
# ./configure --prefix=$HDF5_PREFIX --enable-cxx --enable-fortran  --with-pthread=yes --enable-threadsafe  --enable-build-mode=production --enable-unsupported  --enable-using-memchecker  --enable-clear-file-buffers --with-ssl
# make install PREFIX="${HDF5_PREFIX}"
# export LD_LIBRARY_PATH=${HDF5_PREFIX}/lib:$LD_LIBRARY_PATH
# cd $CURRENT_DIR
# git clone https://github.com/h5py/h5py.git
# cd h5py/
# git checkout 3.13.0
# HDF5_DIR=/install-deps/hdf5 python3.12 -m pip install .
# cd $CURRENT_DIR
# cd $CURRENT_DIR
# git clone https://github.com/abseil/abseil-cpp
# cd abseil-cpp
# git checkout 20240116.2
# mkdir build
# cd build
# cmake -G Ninja \
#     ${CMAKE_ARGS} \
#     -DCMAKE_BUILD_TYPE=Release \
#     -DCMAKE_CXX_STANDARD=17 \
#     -DCMAKE_INSTALL_LIBDIR=lib \
#     -DCMAKE_INSTALL_PREFIX=${ABSEIL_CPP_PREFIX} \
#     -DBUILD_SHARED_LIBS=ON \
#     -DABSL_PROPAGATE_CXX_STD=ON \
#     -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
#    ..
# cmake --build .
# cmake --install .
# export LD_LIBRARY_PATH=${ABSEIL_CPP_PREFIX}/lib:$LD_LIBRARY_PATH
# export PKG_CONFIG_PATH=${ABSEIL_CPP_PREFIX}/lib/pkgconfig:$PKG_CONFIG_PATH
# cd $CURRENT_DIR
# mkdir bazel
# cd bazel
# wget https://github.com/bazelbuild/bazel/releases/download/6.5.0/bazel-6.5.0-dist.zip
# unzip bazel-6.5.0-dist.zip
# env EXTRA_BAZEL_ARGS="--tool_java_runtime_version=local_jdk" bash ./compile.sh
# cp output/bazel /usr/local/bin
# export PATH=/usr/local/bin:$PATH
# bazel --version
# cd $CURRENT_DIR
# git clone https://github.com/jax-ml/ml_dtypes.git
# cd ml_dtypes
# git checkout v0.4.1
# git submodule update --init
# export CFLAGS="-I${ML_DIR}/include"
# export CXXFLAGS="-I${ML_DIR}/include"
# export CC=/opt/rh/gcc-toolset-13/root/bin/gcc
# export CXX=/opt/rh/gcc-toolset-13/root/bin/g++
# python3.12 -m pip install .
# cd $CURRENT_DIR
# python3.12 -c "import ml_dtypes; print(ml_dtypes.__version__)"
# export cpu_opt_arch="power9"
# export cpu_opt_tune="power10"
# export build_type="cpu"
# echo "CPU Optimization Settings:"
# echo "cpu_opt_arch=${cpu_opt_arch}"
# echo "cpu_opt_tune=${cpu_opt_tune}"
# echo "build_type=${build_type}"
# SHLIB_EXT=".so"
# WORK_DIR=$(pwd)
# export TF_PYTHON_VERSION=$(python3.12 -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")
# export HERMETIC_PYTHON_VERSION=$(python3.12 --version | awk '{print $2}' | cut -d. -f1,2)
# export GCC_HOST_COMPILER_PATH=$(which gcc)
# export CC=$GCC_HOST_COMPILER_PATH
# export GRPC_PYTHON_BUILD_SYSTEM_OPENSSL=true;
# export LDFLAGS="${LDFLAGS} -lrt"
# export HDF5_DIR=/install-deps/hdf5
# export CFLAGS="-I${HDF5_DIR}/include"
# export LDFLAGS="-L${HDF5_DIR}/lib"
# cd $CURRENT_DIR
# git clone https://github.com/tensorflow/tensorflow
# cd tensorflow
# git checkout v2.18.1
# SRC_DIR=$(pwd)
# wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/tensorflow/tf_2.18.1_fix.patch
# git apply tf_2.18.1_fix.patch
# export PYTHON_BIN_PATH=$(which python3.12)
# export USE_DEFAULT_PYTHON_LIB_PATH=1
# BAZEL_RC_DIR=$(pwd)/tensorflow
# ARCH=`uname -p`
# XNNPACK_STATUS=false
# NL=$'\n'
# BUILD_COPT="build:opt --copt="
# BUILD_HOST_COPT="build:opt --host_copt="
# CPU_ARCH_FRAG="-mcpu=${cpu_opt_arch}"
# CPU_ARCH_OPTION=${BUILD_COPT}${CPU_ARCH_FRAG}
# CPU_ARCH_HOST_OPTION=${BUILD_HOST_COPT}${CPU_ARCH_FRAG}
# CPU_TUNE_FRAG="-mtune=${cpu_opt_tune}";
# CPU_TUNE_OPTION=${BUILD_COPT}${CPU_TUNE_FRAG}
# CPU_TUNE_HOST_OPTION=${BUILD_HOST_COPT}${CPU_TUNE_FRAG}
# USE_MMA=0
# TENSORFLOW_PREFIX=/install-deps/tensorflow
# cat > $BAZEL_RC_DIR/python_configure.bazelrc << EOF
# build --action_env PYTHON_BIN_PATH="$(which python3.12)"
# build --action_env PYTHON_LIB_PATH="/usr/lib/python3.12/site-packages"
# build --python_path="$(which python3.12)"
# EOF
# SYSTEM_LIBS_PREFIX=$TENSORFLOW_PREFIX
# cat >> $BAZEL_RC_DIR/tensorflow.bazelrc << EOF
# import %workspace%/tensorflow/python_configure.bazelrc
# build:xla --define with_xla_support=true
# build --config=xla
# ${CPU_ARCH_OPTION}
# ${CPU_ARCH_HOST_OPTION}
# ${CPU_TUNE_OPTION}
# ${CPU_TUNE_HOST_OPTION}
# ${VEC_OPTIONS}
# build:opt --define with_default_optimizations=true
# build --action_env TF_CONFIGURE_IOS="0"
# build --action_env TF_SYSTEM_LIBS="org_sqlite"
# build --action_env GCC_HOME="/opt/rh/gcc-toolset-13/root/usr"
# build --action_env RULES_PYTHON_PIP_ISOLATED="0"
# build --define=PREFIX="$SYSTEM_LIBS_PREFIX"
# build --define=LIBDIR="$SYSTEM_LIBS_PREFIX/lib"
# build --define=INCLUDEDIR="$SYSTEM_LIBS_PREFIX/include"
# build --define=tflite_with_xnnpack="$XNNPACK_STATUS"
# build --copt="-DEIGEN_ALTIVEC_ENABLE_MMA_DYNAMIC_DISPATCH=$USE_MMA"
# build --strip=always
# build --color=yes
# build --verbose_failures
# build --spawn_strategy=standalone
# EOF
# export BUILD_TARGET="//tensorflow/tools/pip_package:wheel //tensorflow/tools/lib_package:libtensorflow //tensorflow:libtensorflow_cc${SHLIB_EXT}"
# bazel --bazelrc=$BAZEL_RC_DIR/tensorflow.bazelrc build --local_cpu_resources=HOST_CPUS*0.50 --local_ram_resources=HOST_RAM*0.50 --config=opt ${BUILD_TARGET}
# python3.12 -m pip install /tensorflow/bazel-bin/tensorflow/tools/pip_package/wheel_house/tensorflow-2.18.1-cp312-cp312-linux_ppc64le.whl
# cd $CURRENT_DIR
# cd keras/src/testing/

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"