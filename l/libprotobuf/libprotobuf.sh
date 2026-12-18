#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : libprotobuf
# Version       : v4.25.3
# Source repo   : https://github.com/protocolbuffers/protobuf
# Tested on     : UBI:9.6
# Language      : C++, Python
# Ci-Check      : True
# Script License: Apache License, Version 2 or later
# Maintainer    : IBM
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="libprotobuf"
PACKAGE_VERSION="${1:-v4.25.3}"
PACKAGE_URL="https://github.com/protocolbuffers/protobuf"
CLONE_DIR="libprotobuf"

# =============================================================================
# Artifact Declaration (Tier 1 - depends on abseil-cpp)
# =============================================================================
PROVIDES_ARTIFACT="libprotobuf"

# Parse major version to check if it's 21.x (or v4.21.x)
_libproto_ver_clean="${PACKAGE_VERSION#v}"
_libproto_ver_clean="${_libproto_ver_clean#4.}"
_libproto_ver_parts=(${_libproto_ver_clean//./ })
_libproto_major="${_libproto_ver_parts[0]}"

if [[ "${_libproto_major}" -eq 21 ]]; then
    BUILD_DEPS=""
else
    BUILD_DEPS="${BUILD_DEPS:-abseil-cpp:20240116.2}"
fi


# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ cmake make ninja-build python3 python3-devel python3-pip patchelf"
DEB_DEP_PKGS="git gcc g++ cmake make ninja-build python3 python3-dev python3-pip patchelf"
SLES_DEP_PKGS="git gcc gcc-c++ cmake make ninja python3 python3-devel python3-pip patchelf"

# =============================================================================
# CALLBACK: pre_clone
# Sourced automatically before cloning. Verifies abseil-cpp environment.
# =============================================================================
pre_clone() {
    if [[ "${_libproto_major}" -eq 21 ]]; then
        log_info "Protobuf v21.x does not require external abseil-cpp. Skipping check."
        return 0
    fi
    if [[ -z "${ABSEIL_CPP_PREFIX:-}" ]]; then
        log_error "abseil-cpp artifact is mandatory for v${_libproto_major}.x but not sourced correctly!"
        return 1
    fi
    log_info "Using mandatory abseil-cpp from: ${ABSEIL_CPP_PREFIX}"
}

# =============================================================================
# CALLBACK: post_clone
# Initialize submodules and remove conflicting googletest.
# =============================================================================
post_clone() {
    log_info "Initializing submodules..."
    git submodule update --init --recursive

    # Remove only the vendored googletest — abseil-cpp is provided as an
    # artifact via ABSEIL_CPP_PREFIX and referenced with ABSL_PROVIDER=package
    rm -rf ./third_party/googletest
}

# =============================================================================
# CALLBACK: custom_install
# Step 1 — Build libprotobuf (C++) via cmake and create native artifact.
# Step 2 — Prepare local/libprotobuf layout and pyproject.toml for wheel build.
# =============================================================================
custom_install() {
    local ARTIFACT_VERSION="${PACKAGE_VERSION#v}"
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${ARTIFACT_VERSION}")"

    # Check if version requires CXXFLAGS inclusion of cstdint (< 22.5 or < 4.22.5) using global parsing variables
    local minor="${_libproto_ver_parts[1]:-0}"
    if [[ "${_libproto_major}" -eq 21 ]] || [[ "${_libproto_major}" -eq 22 && ${minor} -lt 5 ]]; then
        log_info "Prepending -include cstdint to CXXFLAGS for GCC 13 compatibility with version ${PACKAGE_VERSION}..."
        export CXXFLAGS="-include cstdint ${CXXFLAGS:-}"
    fi

    if [[ -f "${ARTIFACT_DIR}/env.sh" ]]; then
        log_info "protobuf C++ artifact already exists at ${ARTIFACT_DIR}, skipping cmake build"
        return 0
    else
        log_info "Building libprotobuf (C++) → ${ARTIFACT_DIR} ..."
        mkdir -p "${ARTIFACT_DIR}" build
        cd build

        local cmake_opts=()
        cmake_opts+=(
            -DCMAKE_BUILD_TYPE=Release
            -DCMAKE_C_COMPILER="$(which gcc)"
            -DCMAKE_CXX_COMPILER="$(which g++)"
            -DCMAKE_INSTALL_PREFIX="${ARTIFACT_DIR}"
            -DCMAKE_INSTALL_LIBDIR=lib64
            -Dprotobuf_BUILD_TESTS=OFF
            -Dprotobuf_BUILD_SHARED_LIBS=ON
            -Dprotobuf_USE_EXTERNAL_GTEST=OFF
        )

        # Enforce C++17 to maintain ABI compatibility with Abseil-C++ and gRPC
        local cxx_std="17"
        cmake_opts+=(-DCMAKE_CXX_STANDARD=${cxx_std})

        if [[ "${_libproto_major}" -ne 21 ]]; then
            cmake_opts+=(-Dprotobuf_JSONCPP_PROVIDER="package")
            # libprotoc depends on libupb (upb_generator) from v31 onwards,
            # so libupb must only be disabled for older versions.
            if [[ "${_libproto_major}" -lt 31 ]]; then
                cmake_opts+=(-Dprotobuf_BUILD_LIBUPB=OFF)
            fi
        fi

        if [[ -n "${ABSEIL_CPP_PREFIX:-}" ]]; then
            cmake_opts+=(
                -Dprotobuf_ABSL_PROVIDER="package"
                -DABSL_ROOT_DIR="${ABSEIL_CPP_PREFIX}"
                -DCMAKE_PREFIX_PATH="${ABSEIL_CPP_PREFIX}"
            )
        fi

        local generator="Unix Makefiles"
        if command -v ninja >/dev/null 2>&1; then
            generator="Ninja"
        fi

        cmake -G "${generator}" "${cmake_opts[@]}" ..

        local jobs=$(( $(nproc) > 4 ? 4 : $(nproc) ))
        cmake --build . --parallel "${jobs}" --verbose || return 1
        cmake --install . || return 1
        cd ..

        log_info "libprotobuf C++ build installed to ${ARTIFACT_DIR}"
    fi

    # Export LD_LIBRARY_PATH so auditwheel can find the compiled shared libraries to repair the wheel
    local ld_path="${ARTIFACT_DIR}/lib64:${ARTIFACT_DIR}/lib"
    if [[ -n "${ABSEIL_CPP_PREFIX:-}" ]]; then
        ld_path="${ld_path}:${ABSEIL_CPP_PREFIX}/lib64:${ABSEIL_CPP_PREFIX}/lib"
    fi
    export LD_LIBRARY_PATH="${ld_path}:${LD_LIBRARY_PATH:-}"

    # Prepare python packaging layout for native wheel creation
    log_info "Preparing python package layout for libprotobuf wheel..."
    mkdir -p local/libprotobuf
    touch local/libprotobuf/__init__.py

    if [[ -d "${ARTIFACT_DIR}/bin" ]]; then
        cp -r "${ARTIFACT_DIR}/bin" local/libprotobuf/
    fi
    if [[ -d "${ARTIFACT_DIR}/include" ]]; then
        cp -r "${ARTIFACT_DIR}/include" local/libprotobuf/
    fi
    if [[ -d "${ARTIFACT_DIR}/lib64" ]]; then
        cp -r "${ARTIFACT_DIR}/lib64" local/libprotobuf/
    fi
    if [[ -d "${ARTIFACT_DIR}/lib" ]]; then
        cp -r "${ARTIFACT_DIR}/lib" local/libprotobuf/
        if [[ ! -d "local/libprotobuf/lib64" ]]; then
            cp -r "${ARTIFACT_DIR}/lib" local/libprotobuf/lib64
        fi
    fi

    # Copy pyproject.toml from script directory and replace version placeholder
    log_info "Preparing pyproject.toml..."
    if [[ -f "${SCRIPT_DIR}/pyproject.toml" ]]; then
        sed "s/{PACKAGE_VERSION}/${PACKAGE_VERSION#v}/g" "${SCRIPT_DIR}/pyproject.toml" > pyproject.toml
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
    local ARTIFACT_VERSION="${PACKAGE_VERSION#v}"
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${ARTIFACT_VERSION}")"

    # Standard post-build cleanup, license copying, and env.sh generation
    _cleanup_artifact "${ARTIFACT_DIR}"
    _copy_license "${ARTIFACT_DIR}"
    _generate_env_sh "${ARTIFACT_DIR}" "${PROVIDES_ARTIFACT}" "${ARTIFACT_VERSION}"

    local deps_array=()
    if [[ -n "${ABSEIL_CPP_PREFIX:-}" ]]; then
        deps_array+=("abseil-cpp")
    fi

    generate_artifact_manifest "${ARTIFACT_DIR}" \
        "${PROVIDES_ARTIFACT}" "${ARTIFACT_VERSION}" \
        "${PACKAGE_URL}" "${LICENSE_SPDX}" \
        "${deps_array[@]}"

    log_info "libprotobuf C++ artifact created: ${ARTIFACT_DIR}"
}

# =============================================================================
# CALLBACK: custom_test_command
# Runs in test virtual environment (.venv-test).
# Verifies protoc binary and libprotobuf package installation.
# =============================================================================
custom_test_command() {
    local ARTIFACT_VERSION="${PACKAGE_VERSION#v}"
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${ARTIFACT_VERSION}")"

    log_info "Verifying protoc binary..."
    "${ARTIFACT_DIR}/bin/protoc" --version
}

# =============================================================================
# Build Configuration
# =============================================================================
BUILD_WHEEL="true"
LICENSE_SPDX="BSD-3-Clause"

# =============================================================================
# Execute the build
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
