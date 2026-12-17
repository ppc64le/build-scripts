#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : audio
# Version       : v2.7.1
# Source repo   : https://github.com/pytorch/audio.git
# Tested on     : UBI:9.3
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Shivansh Sharma <shivansh.s1@ibm.com>
# -----------------------------------------------------------------------------
# Auto-migrated (fixed) script - REVIEW REQUIRED
#   - Original: torchaudio_ubi_9.3.sh
#   - Has patch commands
#   - Has workaround commands
# -----------------------------------------------------------------------------
# WARNING: VERSION NOT CONFIRMED IN PACKAGING AUTHORITY
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="audio"
PACKAGE_VERSION="${1:-v2.7.1}"
PACKAGE_URL="https://github.com/pytorch/audio.git"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="atlas bzip2-devel gcc-toolset-13-libatomic-devel git libevent-devel libffi-devel libtool make ninja-build openssl-devel patch pkg-config pkgconfig python3.12 python3.12-devel python3.12-pip wget xz zlib-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# OPTIONAL: Custom environment variables (from original script)
# =============================================================================
export BUILD_VERSION=${PACKAGE_VERSION#v}
export LD_LIBRARY_PATH=/opt/rh/gcc-toolset-13/root/usr/lib64:$LD_LIBRARY_PATH
export CF="${CFLAGS} -Wno-unused-parameter -Wno-old-style-declaration"
export USE_OPENMP=1
export PREFIX=${PREFIX}
export PLATFORM=$(uname -m)
export LD_LIBRARY_PATH="$OpenBLASInstallPATH/lib":${LD_LIBRARY_PATH}
export PKG_CONFIG_PATH="$OpenBLASInstallPATH/lib/pkgconfig:${PKG_CONFIG_PATH}"
export LD_LIBRARY_PATH=${PREFIX}/lib:$LD_LIBRARY_PATH
export PKG_CONFIG_PATH=${PREFIX}/lib/pkgconfig:$PKG_CONFIG_PATH
export C_COMPILER=$(which gcc)
export CXX_COMPILER=$(which g++)
export PROTOC=$LIBPROTO_DIR/build/protoc
export LD_LIBRARY_PATH=$SCRIPT_DIR/abseil-cpp/abseilcpp/lib:$(pwd)/build/libprotobuf.so:$LD_LIBRARY_PATH
export LIBRARY_PATH=$(pwd)/build/libprotobuf.so:$LD_LIBRARY_PATH
export PROTOCOL_BUFFERS_PYTHON_IMPLEMENTATION=cpp
export PROTOCOL_BUFFERS_PYTHON_IMPLEMENTATION_VERSION=2
export OPENBLAS_INCLUDE=/OpenBLAS/local/openblas/include/
export CPU_COUNT=$(nproc --all)
export CXXFLAGS="${CXXFLAGS} -D__STDC_FORMAT_MACROS"
export LDFLAGS="$(echo ${LDFLAGS} | sed -e 's/-Wl\,--as-needed//')"
export LDFLAGS="${LDFLAGS} -Wl,-rpath-link,${LIBPROTO_INSTALL}/lib64 -Wl,-rpath-link,${OpenBLASInstallPATH}/lib"
export CXXFLAGS="${CXXFLAGS} -fplt"
export CFLAGS="${CFLAGS} -fplt"
export BLAS=OpenBLAS
export USE_FBGEMM=0
export USE_SYSTEM_NCCL=1
export USE_MKLDNN=0
export USE_NNPACK=0
export USE_QNNPACK=0
export USE_XNNPACK=0
export USE_PYTORCH_QNNPACK=0
export TH_BINARY_BUILD=1
export USE_LMDB=1
export USE_LEVELDB=1
export USE_NINJA=0
export USE_MPI=0
export USE_OPENMP=1
export USE_TBB=0
export BUILD_CUSTOM_PROTOBUF=OFF
export PYTORCH_BUILD_VERSION=${PACKAGE_VERSION#v}
export PYTORCH_BUILD_NUMBER=${BUILD_NUM}
export USE_CUDA=0
export USE_CUDNN=0
export USE_TENSORRT=0
export LD_LIBRARY_PATH="/protobuf/local/libprotobuf/lib64:${LD_LIBRARY_PATH}"
export LD_LIBRARY_PATH="/protobuf/third_party/abseil-cpp/local/abseilcpp/lib:${LD_LIBRARY_PATH}"
export CXXFLAGS="${CXXFLAGS} -mcpu=${cpu_opt_arch} -mtune=${cpu_opt_tune}"
export CFLAGS="${CFLAGS} -mcpu=${cpu_opt_arch} -mtune=${cpu_opt_tune}"
export LD_LIBRARY_PATH="/OpenBLAS/:${LD_LIBRARY_PATH}"
export LD_LIBRARY_PATH=/lib:$LD_LIBRARY_PATH
export USE_FFMPEG=OFF
export BUILD_SOX=OFF
export USE_OPENMP=OFF
export BUILD_TORCHAUDIO_PYTHON_EXTENSION=ON
export LIBPROTO_INSTALL=${SCRIPT_DIR}/protobuf/local/libprotobuf
export LD_LIBRARY_PATH=${SCRIPT_DIR}/pytorch/torch/lib64/libprotobuf.so.3.13.0.0:$LD_LIBRARY_PATH
export LD_LIBRARY_PATH=${SCRIPT_DIR}/pytorch/build/lib/libprotobuf.so.3.13.0.0:$LD_LIBRARY_PATH
export LD_LIBRARY_PATH="${SCRIPT_DIR}/OpenBLAS:/protobuf/local/libprotobuf/lib64:${LD_LIBRARY_PATH}"
export LD_LIBRARY_PATH="${SCRIPT_DIR}/protobuf/third_party/abseil-cpp/local/abseilcpp/lib:${LD_LIBRARY_PATH}"
export LD_LIBRARY_PATH="${SCRIPT_DIR}/audio/build/lib.linux-ppc64le-cpython-312/torchaudio/lib:$LD_LIBRARY_PATH"
export LD_LIBRARY_PATH="${SCRIPT_DIR}/pytorch/build/lib:$LD_LIBRARY_PATH"
export LD_LIBRARY_PATH="${SCRIPT_DIR}/protobuf/local/libprotobuf/lib64:$LD_LIBRARY_PATH"
export LD_LIBRARY_PATH="/OpenBLAS/:${LD_LIBRARY_PATH}"

# =============================================================================
# OPTIONAL: Callback functions for custom logic
# =============================================================================

# Apply patches after cloning (extracted from original script)
post_clone() {
    # TODO: Review and update patch commands from original script
    # yum/dnf install moved to RH_DEP_PKGS
    git apply set_cpp_to_17_v4.25.3.patch

echo "Installing protobuf...."
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/p/pytorch/pytorch_${PACKAGE_VERSION}.patch
git apply pytorch_${PACKAGE_VERSION}.patch
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/torchaudio/torchaudio_${PACKAGE_VERSION}.patch
git apply torchaudio_${PACKAGE_VERSION}.patch
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/torchaudio/0001-Excluded-source-that-has-commercial-license.patch
# Below patch excludes the source files that has commercial license
}

# Apply workarounds after cloning (extracted from original script)
# TODO: Merge with post_clone if both exist
_apply_workarounds() {
    sed -i "s/cmake/cmake==3.*/g" requirements.txt
}

# REVIEW - following code was not auto-migrated. See PORTING-NOTES.md for details.
# PACKAGE_DIR=./audio
# echo "Installed gcc-toolset"
# echo "Installed required deps from RH"
# export BUILD_VERSION=${PACKAGE_VERSION#v}
# export PATH=/opt/rh/gcc-toolset-13/root/usr/bin:$PATH
# export LD_LIBRARY_PATH=/opt/rh/gcc-toolset-13/root/usr/lib64:$LD_LIBRARY_PATH
# echo "Installing cmake..."
# wget https://cmake.org/files/v3.31/cmake-3.31.6.tar.gz
# tar -zxvf cmake-3.31.6.tar.gz
# cd cmake-3.31.6
# ./bootstrap
# echo "Building Cmake"
# echo "Installing Cmake"
# cd $SCRIPT_DIR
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
# export PREFIX=${PREFIX}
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
# build_opts+=(NUM_THREADS=120)
# build_opts+=(NO_AFFINITY=1)
# echo "Building OpenBLAS"
# make -j8 ${build_opts[@]} CFLAGS="${CF}" FFLAGS="${FFLAGS}" prefix=${PREFIX}
# echo "Install OpenBLAS"
# CFLAGS="${CF}" FFLAGS="${FFLAGS}" make install PREFIX="${PREFIX}" ${build_opts[@]}
# OpenBLASInstallPATH=$(pwd)/$PREFIX
# OpenBLASConfigFile=$(find . -name OpenBLASConfig.cmake)
# OpenBLASPCFile=$(find . -name openblas.pc)
# export LD_LIBRARY_PATH="$OpenBLASInstallPATH/lib":${LD_LIBRARY_PATH}
# export PKG_CONFIG_PATH="$OpenBLASInstallPATH/lib/pkgconfig:${PKG_CONFIG_PATH}"
# export LD_LIBRARY_PATH=${PREFIX}/lib:$LD_LIBRARY_PATH
# export PKG_CONFIG_PATH=${PREFIX}/lib/pkgconfig:$PKG_CONFIG_PATH
# pkg-config --modversion openblas
# cd $SCRIPT_DIR
# python3.12 -m pip install beniget==0.4.2.post1  Cython==3.0.11 gast==0.6.0 meson==1.6.0 meson-python==0.17.1 numpy==2.0.2 packaging pybind11 pyproject-metadata
# echo "Installed required deps from pypi"
# python3.12 -m pip install pythran==0.17.0 setuptools==75.3.0 pooch pytest build wheel hypothesis ninja patchelf>=0.11.0
# echo "Installed required deps from pypi"
# git clone https://github.com/scipy/scipy
# cd scipy/
# git checkout v1.15.2
# git submodule update --init
# echo "instaling scipy......."
# python3.12 -m pip install .
# cd $SCRIPT_DIR
# ABSEIL_VERSION=20240116.2
# ABSEIL_URL="https://github.com/abseil/abseil-cpp"
# git clone $ABSEIL_URL -b $ABSEIL_VERSION
# export C_COMPILER=$(which gcc)
# export CXX_COMPILER=$(which g++)
# git clone https://github.com/protocolbuffers/protobuf
# cd protobuf
# git checkout v4.25.8
# LIBPROTO_DIR=$(pwd)
# mkdir -p $LIBPROTO_DIR/local/libprotobuf
# LIBPROTO_INSTALL=$LIBPROTO_DIR/local/libprotobuf
# git submodule update --init --recursive
# rm -rf ./third_party/googletest | true
# rm -rf ./third_party/abseil-cpp | true
# cp -r $SCRIPT_DIR/abseil-cpp ./third_party/
# mkdir build
# cd build
# echo "Building libprotobuf"
# cmake -G "Ninja" \
#   ${CMAKE_ARGS} \
#    -DCMAKE_BUILD_TYPE=Release \
#    -DCMAKE_CXX_STANDARD=17 \
#    -DCMAKE_C_COMPILER=$C_COMPILER \
#    -DCMAKE_CXX_COMPILER=$CXX_COMPILER \
#    -DCMAKE_INSTALL_PREFIX=$LIBPROTO_INSTALL \
#    -Dprotobuf_BUILD_TESTS=OFF \
#    -Dprotobuf_BUILD_LIBUPB=OFF \
#    -Dprotobuf_BUILD_SHARED_LIBS=ON \
#    -Dprotobuf_ABSL_PROVIDER="module" \
#    -Dprotobuf_JSONCPP_PROVIDER="package" \
#    -Dprotobuf_USE_EXTERNAL_GTEST=OFF \
#    ..
# echo "building libprotobuf...."
# cmake --build . --verbose
# echo "Installing libprotobuf...."
# cmake --install .
# cd ..
# echo "Building protobuf"
# export PROTOC=$LIBPROTO_DIR/build/protoc
# export LD_LIBRARY_PATH=$SCRIPT_DIR/abseil-cpp/abseilcpp/lib:$(pwd)/build/libprotobuf.so:$LD_LIBRARY_PATH
# export LIBRARY_PATH=$(pwd)/build/libprotobuf.so:$LD_LIBRARY_PATH
# export PROTOCOL_BUFFERS_PYTHON_IMPLEMENTATION=cpp
# export PROTOCOL_BUFFERS_PYTHON_IMPLEMENTATION_VERSION=2
# wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/p/protobuf/set_cpp_to_17_v4.25.3.patch
# git apply set_cpp_to_17_v4.25.3.patch
# echo "Installing protobuf...."
# cd python
# python3.12 -m pip install .
# cd $SCRIPT_DIR
# echo "----Installing rust------"
# curl https://sh.rustup.rs -sSf | sh -s -- -y
# source "$HOME/.cargo/env"
# git clone https://github.com/pytorch/pytorch.git
# cd pytorch
# git submodule sync
# git submodule update --init --recursive
# wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/p/pytorch/pytorch_${PACKAGE_VERSION}.patch
# git apply pytorch_${PACKAGE_VERSION}.patch
# ARCH=`uname -p`
# BUILD_NUM="1"
# export OPENBLAS_INCLUDE=/OpenBLAS/local/openblas/include/
# export OpenBLAS_HOME="/usr/include/openblas"
# export build_type="cpu"
# export cpu_opt_arch="power9"
# export cpu_opt_tune="power10"
# export CPU_COUNT=$(nproc --all)
# export CXXFLAGS="${CXXFLAGS} -D__STDC_FORMAT_MACROS"
# export LDFLAGS="$(echo ${LDFLAGS} | sed -e 's/-Wl\,--as-needed//')"
# export LDFLAGS="${LDFLAGS} -Wl,-rpath-link,${LIBPROTO_INSTALL}/lib64 -Wl,-rpath-link,${OpenBLASInstallPATH}/lib"
# export CXXFLAGS="${CXXFLAGS} -fplt"
# export CFLAGS="${CFLAGS} -fplt"
# export BLAS=OpenBLAS
# export USE_FBGEMM=0
# export USE_SYSTEM_NCCL=1
# export USE_MKLDNN=0
# export USE_NNPACK=0
# export USE_QNNPACK=0
# export USE_XNNPACK=0
# export USE_PYTORCH_QNNPACK=0
# export TH_BINARY_BUILD=1
# export USE_LMDB=1
# export USE_LEVELDB=1
# export USE_NINJA=0
# export USE_MPI=0
# export USE_OPENMP=1
# export USE_TBB=0
# export BUILD_CUSTOM_PROTOBUF=OFF
# export BUILD_CAFFE2=1
# export PYTORCH_BUILD_VERSION=${PACKAGE_VERSION#v}
# export PYTORCH_BUILD_NUMBER=${BUILD_NUM}
# export USE_CUDA=0
# export USE_CUDNN=0
# export USE_TENSORRT=0
# export Protobuf_INCLUDE_DIR=${LIBPROTO_INSTALL}/include
# export Protobuf_LIBRARIES=${LIBPROTO_INSTALL}/lib64
# export Protobuf_LIBRARY=${LIBPROTO_INSTALL}/lib64/libprotobuf.so
# export Protobuf_LITE_LIBRARY=${LIBPROTO_INSTALL}/lib64/libprotobuf-lite.so
# export Protobuf_PROTOC_EXECUTABLE=${LIBPROTO_INSTALL}/bin/protoc
# export PATH="/protobuf/local/libprotobuf/bin/protoc:${PATH}"
# export LD_LIBRARY_PATH="/protobuf/local/libprotobuf/lib64:${LD_LIBRARY_PATH}"
# export LD_LIBRARY_PATH="/protobuf/third_party/abseil-cpp/local/abseilcpp/lib:${LD_LIBRARY_PATH}"
# export CXXFLAGS="${CXXFLAGS} -mcpu=${cpu_opt_arch} -mtune=${cpu_opt_tune}"
# export CFLAGS="${CFLAGS} -mcpu=${cpu_opt_arch} -mtune=${cpu_opt_tune}"
# echo "required env variables got set"
# sed -i "s/cmake/cmake==3.*/g" requirements.txt
# python3.12 -m pip install -r requirements.txt
# echo "Installed requirement files from source"
# echo "Installing pytorch...."
# if ! (MAX_JOBS=$(nproc) python3.12 setup.py install);then
#    echo "https://github.com/pytorch/pytorch.git pytorch"
#    echo "pytorch  |  https://github.com/pytorch/pytorch.git  | $PACKAGE_VERSION | GitHub | Fail |  Install_Fails"
# echo " Basic Import test for torch"
# cd ..
# export LD_LIBRARY_PATH="/OpenBLAS/:${LD_LIBRARY_PATH}"
# export LD_LIBRARY_PATH=/lib:$LD_LIBRARY_PATH
# if ! (python3.12 -c "import torch;"); then
#      echo "https://github.com/pytorch/pytorch.git pytorch"
#      echo "pytorch  |  https://github.com/pytorch/pytorch.git  | $PACKAGE_VERSION | GitHub | Fail |  Install_success_but__Import_Fails"
# cd $SCRIPT_DIR
# wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/torchaudio/torchaudio_${PACKAGE_VERSION}.patch
# git apply torchaudio_${PACKAGE_VERSION}.patch
# wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/torchaudio/0001-Excluded-source-that-has-commercial-license.patch
# git apply 0001-Excluded-source-that-has-commercial-license.patch
# SRC_DIR=$(pwd)
# export USE_FFMPEG=OFF
# export BUILD_SOX=OFF
# export USE_OPENMP=OFF
# export BUILD_TORCHAUDIO_PYTHON_EXTENSION=ON
# export LIBPROTO_INSTALL=${SCRIPT_DIR}/protobuf/local/libprotobuf
# export Protobuf_INCLUDE_DIR=${LIBPROTO_INSTALL}/include
# export Protobuf_LIBRARIES=${LIBPROTO_INSTALL}/lib64
# export Protobuf_LIBRARY=${LIBPROTO_INSTALL}/lib64/libprotobuf.so
# export Protobuf_LITE_LIBRARY=${LIBPROTO_INSTALL}/lib64/libprotobuf-lite.so
# export Protobuf_PROTOC_EXECUTABLE=${LIBPROTO_INSTALL}/bin/protoc
# export LD_LIBRARY_PATH=${SCRIPT_DIR}/pytorch/torch/lib64/libprotobuf.so.3.13.0.0:$LD_LIBRARY_PATH
# export LD_LIBRARY_PATH=${SCRIPT_DIR}/pytorch/build/lib/libprotobuf.so.3.13.0.0:$LD_LIBRARY_PATH
# export PATH="${SCRIPT_DIR}/protobuf/local/libprotobuf/bin/protoc:${PATH}"
# export LD_LIBRARY_PATH="${SCRIPT_DIR}/OpenBLAS:/protobuf/local/libprotobuf/lib64:${LD_LIBRARY_PATH}"
# export LD_LIBRARY_PATH="${SCRIPT_DIR}/protobuf/third_party/abseil-cpp/local/abseilcpp/lib:${LD_LIBRARY_PATH}"
# export LD_LIBRARY_PATH="${SCRIPT_DIR}/audio/build/lib.linux-ppc64le-cpython-312/torchaudio/lib:$LD_LIBRARY_PATH"
# export LD_LIBRARY_PATH="${SCRIPT_DIR}/pytorch/build/lib:$LD_LIBRARY_PATH"
# export LD_LIBRARY_PATH="${SCRIPT_DIR}/protobuf/local/libprotobuf/lib64:$LD_LIBRARY_PATH"
# echo "LD_LIBRARY_PATH= $LD_LIBRARY_PATH"
# echo "Installing torchaudio..."
# if ! (python3.12 -m pip install -v . --no-build-isolation --no-deps);then
# export LD_LIBRARY_PATH="/OpenBLAS/:${LD_LIBRARY_PATH}"
# if ! (python3.12 -m build --wheel --no-isolation --outdir="$SCRIPT_DIR/"); then
# if ! (python3.12 -c "import torch; import torch._C; import torchaudio"); then

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"