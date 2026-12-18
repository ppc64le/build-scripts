#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : grpcio_tools
# Version       : v1.78.1
# Source repo   : https://github.com/grpc/grpc
# Tested on     : UBI:9.6
# Language      : C++, Python
# Script License: Apache License, Version 2.0 or later
# Maintainer    : Sunidhi.Gaonkar@ibm.com
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="grpcio_tools"
PACKAGE_VERSION="${1:-v1.78.1}"
PACKAGE_URL="https://github.com/grpc/grpc"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git wget cmake make openssl-devel gcc-c++"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# Native dependencies and wheels consumed as artifacts (provide LIBPROTOBUF_PREFIX / ABSEIL_CPP_PREFIX / GRPCIO_PREFIX)
BUILD_DEPS=${BUILD_DEPS:-"libprotobuf abseil-cpp grpcio"}

# =============================================================================
# CALLBACK: post_clone — initialize submodules and patch bazel_deps.sh
# =============================================================================
post_clone() {
    log_info "Patching bazel_deps.sh to disable bazel query"
    cd tools/distrib/python
    sed -i '/tools\/bazel query / s/^/#/' bazel_deps.sh
    cd ../../..
}

# =============================================================================
# HELPER: Install grpcio wheel from artifact into current environment
# =============================================================================
_install_grpcio() {
    local python_abi grpcio_wheel=""
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")

    log_info "Looking for grpcio artifact wheel matching Python ABI ${python_abi}"
    if [[ -n "${GRPCIO_PREFIX:-}" ]]; then
        grpcio_wheel=$(find "${GRPCIO_PREFIX}" -name "grpcio-*-${python_abi}-${python_abi}-*.whl" -print 2>/dev/null | head -1)
    fi

    if [[ -z "${grpcio_wheel}" ]]; then
        log_warn "No grpcio ${python_abi} wheel found in artifact (GRPCIO_PREFIX=${GRPCIO_PREFIX:-<unset>})"
        log_info "Verifying grpcio is importable from the current environment"
        if ! python -c "import grpc; print('grpcio version:', grpc.__version__)"; then
            log_error "grpcio is not importable and no artifact wheel was found in ${GRPCIO_PREFIX:-<unset>}"
        fi
    else
        log_info "Installing grpcio wheel from artifact: ${grpcio_wheel}"
        python -m pip install --force-reinstall --no-deps "${grpcio_wheel}"
        # --no-deps skips grpcio's own requirements (e.g. typing-extensions~=4.12 from
        # v1.80.0, imported by grpc.aio), so install them without touching grpcio itself.
        python -m pip install "typing-extensions~=4.12"
        python -c "import grpc; print('grpcio import path:', grpc.__file__)"
    fi
}

# =============================================================================
# CALLBACK: pre_build — custom build process for grpcio_tools
# =============================================================================
pre_build() {
    log_info "Building grpcio_tools with custom process"

    cd tools/distrib/python/grpcio_tools

    if [[ -z "${LIBPROTOBUF_PREFIX:-}" || -z "${ABSEIL_CPP_PREFIX:-}" ]]; then
        log_error "LIBPROTOBUF_PREFIX and ABSEIL_CPP_PREFIX must be set (build the libprotobuf and abseil-cpp artifacts first)"
        return 1
    fi
    log_info "Using libprotobuf artifact: ${LIBPROTOBUF_PREFIX}"
    log_info "Using abseil-cpp artifact: ${ABSEIL_CPP_PREFIX}"
    if [[ -n "${GRPCIO_PREFIX:-}" ]]; then
        log_info "Using grpcio artifact: ${GRPCIO_PREFIX}"
    fi

    # Locate the library directories inside the artifacts (libprotobuf installs
    # to lib64, abseil-cpp to lib; accept either)
    local protobuf_libdir absl_libdir d
    for d in lib64 lib; do
        [[ -z "${protobuf_libdir:-}" && -f "${LIBPROTOBUF_PREFIX}/${d}/libprotoc.so" ]] && protobuf_libdir="${LIBPROTOBUF_PREFIX}/${d}"
        [[ -z "${absl_libdir:-}" && -f "${ABSEIL_CPP_PREFIX}/${d}/libabsl_base.so" ]] && absl_libdir="${ABSEIL_CPP_PREFIX}/${d}"
    done
    if [[ -z "${protobuf_libdir:-}" ]]; then
        log_error "libprotoc.so not found under ${LIBPROTOBUF_PREFIX}/{lib64,lib}"
        return 1
    fi
    if [[ -z "${absl_libdir:-}" ]]; then
        log_error "libabsl_base.so not found under ${ABSEIL_CPP_PREFIX}/{lib64,lib}"
        return 1
    fi
    log_info "libprotobuf libs: ${protobuf_libdir}"
    log_info "abseil-cpp libs: ${absl_libdir}"

    # Configure libprotobuf and abseil-cpp from artifacts
    export LD_LIBRARY_PATH="${protobuf_libdir}:${absl_libdir}:${LD_LIBRARY_PATH:-}"
    export CMAKE_PREFIX_PATH="${LIBPROTOBUF_PREFIX}:${ABSEIL_CPP_PREFIX}:${CMAKE_PREFIX_PATH:-}"

    # Enforce C++17 for compatibility with abseil-cpp and libprotobuf artifacts
    export CXXFLAGS="-std=c++17"
    export CMAKE_ARGS="-DONNX_USE_PROTOBUF_SHARED_LIBS=ON -DCMAKE_CXX_STANDARD=17 -DCMAKE_CXX_STANDARD_REQUIRED=ON -DCMAKE_CXX_EXTENSIONS=OFF -DCMAKE_CXX_FLAGS=-std=c++17 -DPython3_EXECUTABLE=$(which python)"

    # Generate necessary files
    python ../make_grpcio_tools.py

    # Set GRPC build environment variables
    export GRPC_PYTHON_BUILD_SYSTEM_ABSL=1
    export GRPC_PYTHON_BUILD_SYSTEM_OPENSSL=1
    export GRPC_PYTHON_BUILD_WITH_CYTHON=1

    local absl_ldflags atomic_flag=""
    absl_ldflags=$(ls "${absl_libdir}"/libabsl_*.so | xargs -n1 basename | sed -e 's/\.so$//' -e 's/^lib/-l/' | tr '\n' ' ')
    if c++ -x c++ -std=c++17 - -latomic </dev/null 2>/dev/null; then
        atomic_flag="-latomic"
    fi
    export GRPC_PYTHON_LDFLAGS="-lpthread ${atomic_flag} -static-libgcc -L${protobuf_libdir} -L${absl_libdir} -Wl,--as-needed -lprotoc -lprotobuf ${absl_ldflags}"
    log_info "GRPC_PYTHON_LDFLAGS=${GRPC_PYTHON_LDFLAGS}"

    # Install build dependencies
    python -m pip install --upgrade pip wheel
    python -m pip install "Cython==3.1.1"

    # Install grpcio dependency wheel from artifact
    _install_grpcio
}

# =============================================================================
# CALLBACK: pre_test — install artifact wheels into test virtual environment
# =============================================================================
pre_test() {
    log_info "Installing artifact wheels into test environment"
    _install_grpcio
}

# =============================================================================
# CALLBACK: custom_test_command — verify grpcio_tools imports
# =============================================================================
custom_test_command() {
    log_info "Testing grpcio_tools module imports"
    cd ..
    python -c "from grpc_tools import protoc; from grpc_tools import grpc_version; from grpc_tools import _protoc_compiler; print('All modules imported successfully')"
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
