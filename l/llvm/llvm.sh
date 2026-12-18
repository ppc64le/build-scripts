#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : llvm
# Version       : llvmorg-18.1.8
# Source repo   : https://github.com/llvm/llvm-project
# Tested on     : UBI:9.6
# Language      : C++
# Script License: Apache License, Version 2 or later
# Maintainer    : IBM
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="llvm"
PACKAGE_VERSION="${1:-llvmorg-18.1.8}"
PACKAGE_URL="https://github.com/llvm/llvm-project"

# =============================================================================
# Artifact Declaration (Tier 0 - no dependencies)
# =============================================================================
PROVIDES_ARTIFACT="llvm"
ARTIFACT_VERSION="${PACKAGE_VERSION}"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git cmake make ninja-build python3 zlib-devel libffi-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# CALLBACK: custom_install — build LLVM from llvm/ subdirectory of monorepo
#   The llvm-project top-level CMakeLists.txt is the monorepo root and cannot
#   be used as the cmake source directly for a standalone LLVM build.
#   We must point cmake at llvm/ explicitly. This also avoids the template
#   injecting conflicting -DBUILD_SHARED_LIBS and -DCMAKE_BUILD_TYPE flags.
# =============================================================================
custom_install() {
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${ARTIFACT_VERSION}")"

    # env.sh alone is not enough: earlier OOM-killed builds left an env.sh
    # without bin/llvm-config. Only skip when the install is actually usable.
    if [[ -f "${ARTIFACT_DIR}/env.sh" && -x "${ARTIFACT_DIR}/bin/llvm-config" ]]; then
        log_info "Artifact already exists at ${ARTIFACT_DIR}, skipping build"
        return 0
    fi

    log_info "Building LLVM ${PACKAGE_VERSION} from llvm/ subdirectory"
    mkdir -p "${ARTIFACT_DIR}"
    mkdir -p build
    cd build

    # Cap compile parallelism: heavy TUs (SLPVectorizer, LoopVectorize,
    # PassBuilder) need several GB each, and nproc jobs on a many-core host
    # exceeds the container memory limit (OOM-killed at 48g).
    local _nproc
    _nproc=$(nproc 2>/dev/null || echo 4)
    local jobs=$(( _nproc > 4 ? 4 : _nproc ))
    export MAX_JOBS=${jobs}
    export CMAKE_BUILD_PARALLEL_LEVEL=${jobs}
    log_info "Configured build concurrency: MAX_JOBS=${MAX_JOBS} (host reports ${_nproc} cores)"

    # base.sh calls custom_install inside 'if !', which disables 'set -e' here,
    # so check each step explicitly and return 1 on failure. env.sh is only
    # written below after all steps succeed, so a failed build never publishes
    # an artifact that consumers (llvmlite) would source.
    cmake ../llvm \
        -G Ninja \
        -DCMAKE_INSTALL_PREFIX="${ARTIFACT_DIR}" \
        -DCMAKE_BUILD_TYPE=Release \
        -DBUILD_SHARED_LIBS=OFF \
        -DLLVM_ENABLE_PROJECTS="" \
        -DLLVM_TARGETS_TO_BUILD="PowerPC;X86;AArch64" \
        -DLLVM_ENABLE_RTTI=ON \
        -DLLVM_ENABLE_FFI=ON \
        -DLLVM_ENABLE_ZLIB=ON \
        -DLLVM_BUILD_LLVM_DYLIB=ON \
        -DLLVM_LINK_LLVM_DYLIB=ON \
        -DLLVM_ENABLE_ASSERTIONS=OFF \
        -DLLVM_INCLUDE_TESTS=OFF \
        -DLLVM_INCLUDE_EXAMPLES=OFF \
        -DLLVM_INCLUDE_BENCHMARKS=OFF \
        -DLLVM_INCLUDE_DOCS=OFF \
        -DLLVM_PARALLEL_LINK_JOBS=1 \
        -DLLVM_USE_SPLIT_DWARF=ON \
        || { log_error "LLVM cmake configure failed"; return 1; }

    cmake --build . --parallel "${jobs}" \
        || { log_error "LLVM build failed"; return 1; }
    cmake --install . \
        || { log_error "LLVM install failed"; return 1; }
    cd ..

    if [[ ! -x "${ARTIFACT_DIR}/bin/llvm-config" ]]; then
        log_error "LLVM install incomplete: ${ARTIFACT_DIR}/bin/llvm-config missing"
        return 1
    fi

    _cleanup_artifact "${ARTIFACT_DIR}"
    _copy_license "${ARTIFACT_DIR}"
    _generate_env_sh "${ARTIFACT_DIR}" "${PROVIDES_ARTIFACT}" "${ARTIFACT_VERSION}"

    # Export LLVM_CONFIG and CMAKE_PREFIX_PATH helpers for downstream consumers
    echo 'export LLVM_CONFIG="${LLVM_PREFIX}/bin/llvm-config"' >> "${ARTIFACT_DIR}/env.sh"
    echo 'export CMAKE_PREFIX_PATH="${LLVM_PREFIX}:${LLVM_PREFIX}/lib/cmake/llvm:${CMAKE_PREFIX_PATH:-}"' >> "${ARTIFACT_DIR}/env.sh"

    generate_artifact_manifest "${ARTIFACT_DIR}" \
        "${PROVIDES_ARTIFACT}" "${ARTIFACT_VERSION}" \
        "${PACKAGE_URL}" "${LICENSE_SPDX}"

    log_info "LLVM build complete: ${ARTIFACT_DIR}"
}

# =============================================================================
# Build Configuration
# =============================================================================
LICENSE_SPDX="Apache-2.0"
SKIP_TESTS="true"

# =============================================================================
# Execute the build
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/base.sh"

