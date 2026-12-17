#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : audio
# Version       : v2.9.0
# Source repo   : https://github.com/pytorch/audio.git
# Tested on     : 9.3
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Lenzie Camilo <Lenzie.Camilo3@ibm.com>
# -----------------------------------------------------------------------------
# Auto-migrated (fixed) script - REVIEW REQUIRED
#   - Original: torchaudio_v2.9_ubi_9.3.sh
#   - Callbacks generated: post_clone 
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="audio"
PACKAGE_VERSION="${1:-v2.9.0}"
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
export CF="${CFLAGS} -Wno-unused-parameter -Wno-old-style-declaration"
export USE_OPENMP=1
export PREFIX=${PREFIX}
export PLATFORM=$(uname -m)
export C_COMPILER=$(which gcc)
export CXX_COMPILER=$(which g++)
export PROTOC=$LIBPROTO_DIR/build/protoc
export PROTOCOL_BUFFERS_PYTHON_IMPLEMENTATION=cpp
export PROTOCOL_BUFFERS_PYTHON_IMPLEMENTATION_VERSION=2
export OPENBLAS_INCLUDE=/OpenBLAS/local/openblas/include/
export CPU_COUNT=$(nproc --all)
export CXXFLAGS="${CXXFLAGS} -D__STDC_FORMAT_MACROS"
export LDFLAGS="$(echo ${LDFLAGS} | sed -e 's/-Wl\,--as-needed//')"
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
export CXXFLAGS="${CXXFLAGS} -mcpu=${cpu_opt_arch} -mtune=${cpu_opt_tune}"
export CFLAGS="${CFLAGS} -mcpu=${cpu_opt_arch} -mtune=${cpu_opt_tune}"
export USE_FFMPEG=OFF
export BUILD_SOX=OFF
export USE_OPENMP=OFF
export BUILD_TORCHAUDIO_PYTHON_EXTENSION=ON
export LIBPROTO_INSTALL=${SCRIPT_DIR}/protobuf/local/libprotobuf

# =============================================================================
# OPTIONAL: Callback functions for custom logic
# =============================================================================

# Apply patches after cloning (extracted from original script)
post_clone() {
    # TODO: Review and update patch commands from original script
    # yum/dnf install moved to RH_DEP_PKGS
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/p/protobuf/set_cpp_to_17_v4.25.3.patch
    git apply set_cpp_to_17_v4.25.3.patch
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/p/pytorch/pytorch_${PACKAGE_VERSION}.patch
    git apply pytorch_${PACKAGE_VERSION}.patch
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/torchaudio/torchaudio_${PACKAGE_VERSION}.patch
    git apply torchaudio_${PACKAGE_VERSION}.patch
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/torchaudio/0001-Excluded-source-that-has-commercial-license-new.patch
    # Below patch excludes the source files that has commercial license
    git apply 0001-Excluded-source-that-has-commercial-license-new.patch
    echo "-----------------------Applied patch successfully---------------------------------------"
}

# Apply workarounds after cloning (extracted from original script)
# TODO: Merge with post_clone if both exist
_apply_workarounds() {
    sed -i "s/cmake/cmake==3.*/g" requirements.txt
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"