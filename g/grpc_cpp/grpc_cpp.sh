#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : grpc (C++ library)
# Version       : v1.68.0
# Source repo   : https://github.com/grpc/grpc
# Tested on     : UBI:9.3
# Language      : C++
# Script License: Apache License, Version 2 or later
# Maintainer    : IBM
#
# Notes:
#   - Tier 2 artifact provider (depends on: c-ares, re2, protobuf, abseil-cpp)
#   - gRPC C++ library for high-performance RPC framework
#   - Required by: pyarrow, grpcio, and other packages
#   - Uses CMake with Ninja build system
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="grpc"
PACKAGE_VERSION="${1:-v1.68.0}"
PACKAGE_URL="https://github.com/grpc/grpc"

# =============================================================================
# Artifact Declaration (Tier 2 - depends on c-ares, re2, protobuf, abseil-cpp)
# =============================================================================
PROVIDES_ARTIFACT="grpc_cpp"
BUILD_DEPS="${BUILD_DEPS:-c-ares re2 libprotobuf abseil-cpp}"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ cmake ninja-build openssl-devel zlib-devel"
DEB_DEP_PKGS="git gcc g++ cmake ninja-build libssl-dev zlib1g-dev"
SLES_DEP_PKGS="git gcc gcc-c++ cmake ninja openssl-devel zlib-devel"

# =============================================================================
# CALLBACK: custom_install
# Build grpc C++ and install to artifact directory
# Note: BUILD_DEPS are automatically sourced by base.sh before this runs
# =============================================================================
custom_install() {
    local version="${PACKAGE_VERSION#v}"
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}")"

    if [[ -f "${ARTIFACT_DIR}/env.sh" ]]; then
        log_info "Artifact already exists at ${ARTIFACT_DIR}"
        return 0
    fi

    mkdir -p "${ARTIFACT_DIR}" build-cpp
    cd build-cpp

    # Build CMAKE_PREFIX_PATH from all dependencies
    local CMAKE_PREFIX="${C_ARES_PREFIX};${RE2_PREFIX};${LIBPROTOBUF_PREFIX};${ABSEIL_CPP_PREFIX}"

    cmake -G Ninja \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_CXX_STANDARD=17 \
        -DCMAKE_INSTALL_PREFIX="${ARTIFACT_DIR}" \
        -DCMAKE_INSTALL_LIBDIR=lib \
        -DBUILD_SHARED_LIBS=ON \
        -DgRPC_CARES_PROVIDER="package" \
        -DgRPC_GFLAGS_PROVIDER="package" \
        -DgRPC_PROTOBUF_PROVIDER="package" \
        -DgRPC_SSL_PROVIDER="package" \
        -DgRPC_ZLIB_PROVIDER="package" \
        -DgRPC_ABSL_PROVIDER="package" \
        -DgRPC_RE2_PROVIDER="package" \
        -DgRPC_BUILD_TESTS=OFF \
        -DProtobuf_ROOT="${LIBPROTOBUF_PREFIX}" \
        -DProtobuf_PROTOC_EXECUTABLE="${LIBPROTOBUF_PREFIX}/bin/protoc" \
        -DCMAKE_PREFIX_PATH="${CMAKE_PREFIX}" \
        -DCMAKE_AR="$(which ar)" \
        -DCMAKE_RANLIB="$(which ranlib)" \
        -DCMAKE_VERBOSE_MAKEFILE=ON \
        -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
        ..

    # Limit parallelism - grpc's large C++ files cause OOM with too many jobs
    local jobs=$(( $(nproc) > 4 ? 4 : $(nproc) ))
    ninja -j"${jobs}"
    ninja install
    cd ..

    # Export LD_LIBRARY_PATH so auditwheel can find all compiled shared libraries to repair the wheel
    export LD_LIBRARY_PATH="${ARTIFACT_DIR}/lib:${ARTIFACT_DIR}/lib64:${C_ARES_PREFIX}/lib:${C_ARES_PREFIX}/lib64:${RE2_PREFIX}/lib:${RE2_PREFIX}/lib64:${LIBPROTOBUF_PREFIX}/lib:${LIBPROTOBUF_PREFIX}/lib64:${ABSEIL_CPP_PREFIX}/lib:${ABSEIL_CPP_PREFIX}/lib64:${LD_LIBRARY_PATH:-}"

    # 2. Set up package structure for python wheel build
    log_info "Preparing python package layout..."
    mkdir -p local/grpccpp
    touch local/grpccpp/__init__.py

    if [[ -d "${ARTIFACT_DIR}/bin" ]]; then
        cp -r "${ARTIFACT_DIR}/bin" local/grpccpp/
    fi
    if [[ -d "${ARTIFACT_DIR}/include" ]]; then
        cp -r "${ARTIFACT_DIR}/include" local/grpccpp/
    fi
    if [[ -d "${ARTIFACT_DIR}/lib" ]]; then
        cp -r "${ARTIFACT_DIR}/lib" local/grpccpp/
    fi
    if [[ -d "${ARTIFACT_DIR}/share" ]]; then
        cp -r "${ARTIFACT_DIR}/share" local/grpccpp/
    fi

    # 3. Copy pyproject.toml and replace version placeholder
    log_info "Preparing pyproject.toml..."
    if [[ -f "${SCRIPT_DIR}/pyproject.toml" ]]; then
        sed "s/{PACKAGE_VERSION}/${version}/g" "${SCRIPT_DIR}/pyproject.toml" > local/pyproject.toml
    else
        log_error "Static pyproject.toml template not found in ${SCRIPT_DIR}"
        return 1
    fi
}

# =============================================================================
# CALLBACK: post_build
# Packages the artifact environment and manifest
# =============================================================================
post_build() {
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}")"

    # Use base.sh helpers for standard post-build tasks
    _cleanup_artifact "${ARTIFACT_DIR}"
    _copy_license "${ARTIFACT_DIR}"
    _generate_env_sh "${ARTIFACT_DIR}" "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}"
    generate_artifact_manifest "${ARTIFACT_DIR}" \
        "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}" \
        "${PACKAGE_URL}" "${LICENSE_SPDX}" \
        "c-ares" "re2" "libprotobuf" "abseil-cpp"
}

# =============================================================================
# CALLBACK: pre_wheel
# Change directory to local/ to avoid conflict with root setup.py
# =============================================================================
pre_wheel() {
    log_info "Changing directory to local/ for wheel build..."
    cd local
}

# =============================================================================
# Configuration and Execution
# =============================================================================
BUILD_WHEEL="true"
SKIP_TESTS=true
SETUPTOOLS_VERSION=">=70,<82"
LICENSE_SPDX="Apache-2.0"

# =============================================================================
# Execute the build
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
