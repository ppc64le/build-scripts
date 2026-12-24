#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : pytorch
# Version       : v2.6.0
# Source repo   : https://github.com/pytorch/pytorch
# Tested on     : UBI:9.6
# Language      : C++, Python
# Script License: Apache License, Version 2 or later
# Maintainer    : IBM
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="pytorch"
PACKAGE_VERSION="${1:-v2.6.0}"
PACKAGE_URL="https://github.com/pytorch/pytorch"

# =============================================================================
# Artifact Declaration (Tier 2 - depends on openblas, abseil-cpp)
# =============================================================================
PROVIDES_ARTIFACT="pytorch"
BUILD_DEPS="openblas abseil-cpp:20240116.2 libprotobuf:v26.1 numpy:v2.2.5"

# =============================================================================
# REQUIRED: Dependencies
# System packages needed for the build
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ gcc-gfortran make cmake ninja-build \
    python3-devel python3-pip \
    openssl-devel bzip2-devel libffi-devel libevent-devel \
    zlib-devel xz patch wget pkg-config libtool \
    gcc-toolset-13 gcc-toolset-13-libatomic-devel"

DEB_DEP_PKGS=""

SLES_DEP_PKGS=""

# =============================================================================
# CALLBACK: pre_clone — stop before the build if a required artifact is missing
# The template calls hooks as "if ! hook", which disables bash -e inside them, so a
# failing check only stops the build when it is the hook's last command.
# =============================================================================
pre_clone() {
    log_info "Checking required dependency artifacts: ${BUILD_DEPS}"
    local dep dep_version missing=""
    for dep in ${BUILD_DEPS}; do
        dep_version=""
        [[ "${dep}" == *:* ]] && dep_version="${dep#*:}"
        artifact_exists "${dep%%:*}" "${dep_version}" || missing+=" ${dep}"
    done
    [[ -z "${missing}" ]] || log_error "Missing required artifacts:${missing} (build these first)"
    [[ -z "${missing}" ]]
}

# =============================================================================
# CALLBACK: post_clone — apply ppc64le patch and fix cmake/codegen compatibility
# =============================================================================
post_clone() {
    local patch_version="${PACKAGE_VERSION#v}"  # strip leading 'v'
    local patch_file="${SCRIPT_DIR}/pytorch_v${patch_version}.patch"
    if [[ ! -f "${patch_file}" ]]; then
        patch_file="${SCRIPT_DIR}/pytorch_v2.6.0.patch"
    fi
    log_info "Applying ppc64le patch from ${patch_file}..."

    if [[ -f "${patch_file}" ]]; then
        if git apply --check "${patch_file}" 2>/dev/null; then
            log_info "Applying ppc64le patch (VSX intrinsics, POWER arch detection, CMake, CVE fixes)..."
            git apply "${patch_file}"
            log_info "Applied ppc64le patch successfully"
        else
            log_warn "Patch may already be applied or conflicts exist, continuing..."
        fi
    else
        log_warn "No patch file found for ${PACKAGE_VERSION}, continuing without patch..."
        log_warn "ppc64le-specific fixes (VSX intrinsics, etc.) will not be applied"
    fi

    # Fix CMake compatibility in bundled third_party libraries
    # CMake 3.27+ removed backwards compatibility for cmake_minimum_required < 3.5
    # Even with BUILD_CUSTOM_PROTOBUF=OFF, CMake still parses these files during configure
    log_info "Fixing cmake_minimum_required in third_party for CMake 3.27+ compatibility..."
    find third_party -name "CMakeLists.txt" -exec grep -l "cmake_minimum_required" {} \; | while read -r cmakefile; do
        # Replace cmake_minimum_required(VERSION X.Y) where X.Y < 3.5 with VERSION 3.5
        if grep -qE "cmake_minimum_required\s*\(\s*VERSION\s+[0-2]\." "$cmakefile" 2>/dev/null; then
            log_info "  Patching: $cmakefile"
            sed -i -E 's/cmake_minimum_required\s*\(\s*VERSION\s+[0-2]\.[0-9]+(\.[0-9]+)?/cmake_minimum_required(VERSION 3.5/' "$cmakefile"
        elif grep -qE "cmake_minimum_required\s*\(\s*VERSION\s+3\.[0-4](\s|\))" "$cmakefile" 2>/dev/null; then
            log_info "  Patching: $cmakefile"
            sed -i -E 's/cmake_minimum_required\s*\(\s*VERSION\s+3\.[0-4]([^0-9])/cmake_minimum_required(VERSION 3.5\1/' "$cmakefile"
        fi
    done

    # Fix cmake version requirement in requirements.txt
    # PyTorch requires specific cmake version but we build cmake ourselves
    if [[ -f requirements.txt ]]; then
        sed -i "s/cmake/cmake==3.*/g" requirements.txt
    fi

    # Fix GCC 13 missing <stdexcept> in c10/util/Registry.h
    # GCC 13 (UBI:9.6) no longer transitively includes <stdexcept> via other headers,
    # so std::runtime_error is not in scope. Add the missing include explicitly.
    if [[ -f "c10/util/Registry.h" ]]; then
        if ! grep -q '#include <stdexcept>' c10/util/Registry.h; then
            log_info "Adding missing #include <stdexcept> to c10/util/Registry.h..."
            sed -i '/#include <c10\/util\/Type.h>/a #include <stdexcept>' c10/util/Registry.h
        fi
    fi

    # Fix generated header issues for ppc64le (special_i1, special_expit ops)
    # These ops have code generation issues on ppc64le in v2.6.0
    log_info "Applying ppc64le codegen fixes for special ops..."
    if [[ -f "aten/src/ATen/native/native_functions.yaml" ]]; then
        # Ensure special_i1 and special_expit have proper declarations
        # This addresses "expected class-name before '{' token" and
        # "'at::_ops::special_i1' has not been declared" errors
        sed -i '/^  - func: special_i1(/a\    dispatch:\n      CPU: true' aten/src/ATen/native/native_functions.yaml
        sed -i '/^  - func: special_expit(/a\    dispatch:\n      CPU: true' aten/src/ATen/native/native_functions.yaml
    fi
}

# =============================================================================
# CALLBACK: custom_install — build PyTorch wheel and install to artifact directory (CPU-only, ppc64le)
# =============================================================================
custom_install() {
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir pytorch "${PACKAGE_VERSION}")"

    # Check if already built for THIS Python version (idempotency).
    # The artifact dir is keyed only by PyTorch version, so env.sh alone does not
    # prove a wheel exists for the active interpreter; match the wheel ABI tag too.
    local python_abi
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")
    if [[ -f "${ARTIFACT_DIR}/env.sh" ]] \
        && compgen -G "${ARTIFACT_DIR}/wheels/torch-*-${python_abi}-${python_abi}-*.whl" >/dev/null; then
        log_info "PyTorch artifact already exists at ${ARTIFACT_DIR} for ${python_abi}"
        return 0
    fi
    if [[ -f "${ARTIFACT_DIR}/env.sh" ]]; then
        log_info "PyTorch artifact exists at ${ARTIFACT_DIR} but not for ${python_abi}; building for this Python version"
    fi

    # -------------------------------------------------------------------------
    # Step 1: Source required dependency artifacts
    # -------------------------------------------------------------------------
    log_info "Sourcing dependency artifacts (openblas, abseil-cpp, libprotobuf, numpy)..."
    source_artifact openblas || { log_error "openblas artifact not found! Build openblas first: o/openblas/openblas.sh"; false; }
    source_artifact abseil-cpp 20240116.2 || { log_error "abseil-cpp artifact not found! Build abseil-cpp first: a/abseil-cpp/abseil-cpp.sh"; false; }
    # Without this artifact PyTorch silently falls back to its bundled protobuf 3.13,
    # which later breaks auditwheel repair (libprotobuf.so.3.13.0.0 not found)
    source_artifact libprotobuf v26.1 || { log_error "libprotobuf artifact not found! Build libprotobuf first: l/libprotobuf/libprotobuf.sh"; false; }
    source_artifact numpy v2.2.5 || { log_error "numpy artifact not found! Build numpy first: n/numpy/numpy.sh"; false; }

    log_info "Building PyTorch ${PACKAGE_VERSION} to ${ARTIFACT_DIR}"
    mkdir -p "${ARTIFACT_DIR}"

    # -------------------------------------------------------------------------
    # Step 2: Install Python build dependencies
    # -------------------------------------------------------------------------
    log_info "Installing Python build dependencies..."
    python -m pip install --upgrade pip setuptools wheel protobuf
    python -m pip install -r requirements.txt
    python -m pip install pyyaml typing_extensions

    # -------------------------------------------------------------------------
    # Step 3: Configure PyTorch build environment
    # This is the critical section - ~50 variables control the build
    # Note: gcc-toolset-13 and rust toolchain are provided by container
    # -------------------------------------------------------------------------
    local arch
    arch=$(uname -m)
    local cpu_opt_arch="native"
    local cpu_opt_tune="native"

    # ppc64le-specific CPU optimizations
    if [[ "${arch}" == "ppc64le" ]]; then
        cpu_opt_arch="power9"
        cpu_opt_tune="power10"
    fi

    # --- BLAS Configuration ---
    # Ensure CMake can find OpenBLAS
    # The openblas env.sh doesn't set CMAKE_PREFIX_PATH, so we add it explicitly
    export BLAS=OpenBLAS
    if [[ -n "${OPENBLAS_PREFIX:-}" ]]; then
        export CMAKE_PREFIX_PATH="${OPENBLAS_PREFIX}:${CMAKE_PREFIX_PATH:-}"
    fi

    # --- Abseil Configuration ---
    # Ensure CMake can find Abseil (required by protobuf)
    # The abseil-cpp env.sh doesn't set CMAKE_PREFIX_PATH, so we add it explicitly
    if [[ -n "${ABSEIL_CPP_PREFIX:-}" ]]; then
        export CMAKE_PREFIX_PATH="${ABSEIL_CPP_PREFIX}:${CMAKE_PREFIX_PATH:-}"
    fi

    # --- Protobuf Configuration ---
    # Ensure CMake find_package(Protobuf CONFIG) resolves to the libprotobuf artifact
    if [[ -n "${LIBPROTOBUF_PREFIX:-}" ]]; then
        export CMAKE_PREFIX_PATH="${LIBPROTOBUF_PREFIX}:${CMAKE_PREFIX_PATH:-}"
    fi
    export BUILD_CUSTOM_PROTOBUF=OFF

    # --- CPU-Only Build (disable all GPU/accelerator support) ---
    export USE_CUDA=0
    export USE_CUDNN=0
    export USE_TENSORRT=0
    export USE_ROCM=0

    # --- Disable x86-specific libraries (not available on ppc64le) ---
    export USE_FBGEMM=0       # Facebook GEMM - x86 AVX/AVX2 only
    export USE_MKLDNN=0       # Intel MKL-DNN - x86 only
    export USE_NNPACK=0       # Neural Network Pack - x86 SIMD only
    export USE_QNNPACK=0      # Quantized NNPACK - x86 only
    export USE_XNNPACK=0      # Google's XNNPACK - x86/ARM only
    export USE_PYTORCH_QNNPACK=0

    # --- Build Options ---
    export TH_BINARY_BUILD=1
    export USE_LMDB=1
    export USE_LEVELDB=1
    export USE_NINJA=0        # Use make instead of ninja for better error messages
    export USE_MPI=0
    export USE_OPENMP=1       # Enable OpenMP for ppc64le performance
    export USE_TBB=0
    export USE_SYSTEM_NCCL=1
    export BUILD_CAFFE2=1

    # --- Version Information ---
    export PYTORCH_BUILD_VERSION="${PACKAGE_VERSION#v}"
    export PYTORCH_BUILD_NUMBER="1"

    # --- Compiler Flags ---
    export CPU_COUNT=$(nproc --all)
    export CXXFLAGS="${CXXFLAGS:-} -D__STDC_FORMAT_MACROS -fplt"
    export CFLAGS="${CFLAGS:-} -fplt"

    # Add CPU architecture optimization flags
    export CXXFLAGS="${CXXFLAGS} -mcpu=${cpu_opt_arch} -mtune=${cpu_opt_tune}"
    export CFLAGS="${CFLAGS} -mcpu=${cpu_opt_arch} -mtune=${cpu_opt_tune}"

    # Fix linker flags (use artifact PREFIX variables)
    export LDFLAGS="$(echo ${LDFLAGS:-} | sed -e 's/-Wl\,--as-needed//')"
    export LDFLAGS="${LDFLAGS} -Wl,-rpath-link,${OPENBLAS_PREFIX}/lib"

    # --- For setuptools_scm version detection ---
    export SETUPTOOLS_SCM_PRETEND_VERSION="${PYTORCH_BUILD_VERSION}"

    # -------------------------------------------------------------------------
    # Step 4: Build and install PyTorch
    # NOTE: PyTorch uses setup.py, NOT python -m build (PEP 517)
    # -------------------------------------------------------------------------

    # --- Parallel jobs ---
    # Cap at 8 jobs (or fewer if the host has fewer cores) to avoid OOM on heavy translation units.
    local _nproc; _nproc=$(nproc 2>/dev/null || echo 4)
    local jobs=$(( _nproc > 8 ? 8 : _nproc ))

    export MAX_JOBS=${jobs}
    export CPU_COUNT=${jobs}
    # MAKEFLAGS is read by setup.py's internal make invocation
    export MAKEFLAGS="-j${jobs}"

    log_info "Building PyTorch (parallel jobs: ${jobs})"

    # --- CMake arguments (passed via CMAKE_ARGS environment variable) ---
    # CMAKE_POLICY_VERSION_MINIMUM=3.5 fixes "Compatibility with CMake < 3.5 removed" errors
    # BUILD_CUSTOM_PROTOBUF=OFF ensures we use our artifact protobuf
    # CMAKE_BUILD_PARALLEL_LEVEL overrides any -j the CI template appends to cmake --build
    export CMAKE_ARGS="-DCMAKE_POLICY_VERSION_MINIMUM=3.5 -DBUILD_CUSTOM_PROTOBUF=OFF"
    export CMAKE_BUILD_PARALLEL_LEVEL=${jobs}

    # --- Limit concurrent PyTorch builds (each uses 10-20GB+ of shared host disk) ---
    # Counting semaphore built on flock over the shared artifact workspace.
    # The lock is released automatically if this process exits or is killed.
    local max_concurrent="${PYTORCH_MAX_CONCURRENT:-8}"
    local lock_dir="${ARTIFACT_WORKSPACE}/.pytorch-build-locks"
    local lock_fd="" slot
    mkdir -p "${lock_dir}"
    log_info "Waiting for a PyTorch build slot (max concurrent builds: ${max_concurrent})..."
    while [[ -z "${lock_fd}" ]]; do
        for slot in $(seq 1 "${max_concurrent}"); do
            exec {lock_fd}>"${lock_dir}/slot-${slot}.lock"
            if flock -n "${lock_fd}"; then
                log_info "Acquired PyTorch build slot ${slot}/${max_concurrent}"
                break
            fi
            exec {lock_fd}>&-
            lock_fd=""
        done
        [[ -n "${lock_fd}" ]] || sleep 30
    done

    # Build wheel into dist/ (v2-templates/python.sh will automatically detect and process it into output artifacts)
    mkdir -p dist
    log_info "Building PyTorch wheel into dist/..."
    python setup.py bdist_wheel --dist-dir dist

    # Install to artifact directory for dependent packages (reuses already-compiled objects in build/)
    log_info "Installing PyTorch into artifact directory ${ARTIFACT_DIR}..."
    python setup.py install --prefix="${ARTIFACT_DIR}"

    log_info "Releasing PyTorch build slot"
    exec {lock_fd}>&-

    # Copy built wheel to artifact directory for downstream wheel consumers
    mkdir -p "${ARTIFACT_DIR}/wheels"
    cp dist/*.whl "${ARTIFACT_DIR}/wheels/"

    # -------------------------------------------------------------------------
    # Step 5: Organize artifact directory structure
    # PyTorch provides:
    #   - Python package (torch/) in site-packages
    #   - Native libraries (libtorch.so, libc10.so, etc.)
    #   - C++ headers for dependent packages (ATen, c10, torch)
    # -------------------------------------------------------------------------
    log_info "Organizing artifact directory..."

    # Find the installed site-packages directory
    local site_packages
    site_packages=$(python -c "import site; print(site.getsitepackages()[0])" 2>/dev/null || echo "")

    if [[ -z "${site_packages}" ]]; then
        # Fallback: search in artifact directory
        site_packages=$(find "${ARTIFACT_DIR}" -type d -name "site-packages" | head -1)
    fi

    # Copy license
    cp LICENSE "${ARTIFACT_DIR}/"

    # -------------------------------------------------------------------------
    # Step 6: Generate env.sh for dependent packages
    # This allows torchvision, torchaudio, etc. to find PyTorch
    # -------------------------------------------------------------------------
    local python_version
    python_version=$(python -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")

    cat > "${ARTIFACT_DIR}/env.sh" << EOF
    # PyTorch ${PACKAGE_VERSION} environment
    # Tier 2 artifact - depends on openblas, abseil-cpp

export PYTORCH_PREFIX="${ARTIFACT_DIR}"
export TORCH_HOME="${ARTIFACT_DIR}"

# Python package location
export PYTHONPATH="${ARTIFACT_DIR}/lib/python${python_version}/site-packages:\${PYTHONPATH:-}"

# Native library paths
export LD_LIBRARY_PATH="${ARTIFACT_DIR}/lib:\${LD_LIBRARY_PATH:-}"
export LIBRARY_PATH="${ARTIFACT_DIR}/lib:\${LIBRARY_PATH:-}"

# C++ header paths (for torchvision, torchaudio, etc.)
export CPATH="${ARTIFACT_DIR}/include:\${CPATH:-}"
export CMAKE_PREFIX_PATH="${ARTIFACT_DIR}:\${CMAKE_PREFIX_PATH:-}"

# Torch-specific variables used by dependent builds
export TORCH_INSTALL_PREFIX="${ARTIFACT_DIR}"
export Torch_DIR="${ARTIFACT_DIR}/share/cmake/Torch"

# Propagate CPU-only build settings to dependents
export USE_CUDA=0
export USE_CUDNN=0
EOF

    # -------------------------------------------------------------------------
    # Step 7: Generate manifest for license compliance and reproducibility
    # -------------------------------------------------------------------------
    generate_artifact_manifest "${ARTIFACT_DIR}" \
        "pytorch" "${PACKAGE_VERSION}" \
        "${PACKAGE_URL}" "BSD-3-Clause" \
        "openblas"

    log_info "PyTorch installed to ${ARTIFACT_DIR}"
    log_info "Build completed successfully!"
}
BUILD_WHEEL="true"

# =============================================================================
# CALLBACK: pre_test — install artifact NumPy into the isolated .venv-test
# .venv-test does not inherit packages from .venv-build; torch's smoke-test
# requires numpy, so source it from the numpy artifact wheel.
# =============================================================================
pre_test() {
    log_info "Installing artifact NumPy into test venv (.venv-test does not inherit .venv-build)"
    source_artifact numpy v2.2.5 || { log_error "numpy artifact not found — build numpy first: n/numpy/numpy.sh"; false; }

    local python_abi numpy_wheel
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")
    numpy_wheel=$(find "${NUMPY_PREFIX}/wheels" -name "numpy-*-${python_abi}-${python_abi}-*.whl" -print 2>/dev/null | head -1)
    if [[ -n "${numpy_wheel}" ]]; then
        log_info "Installing NumPy wheel from artifact into test venv: ${numpy_wheel}"
        python -m pip install --force-reinstall --no-deps "${numpy_wheel}"
    else
        log_info "No numpy wheel found in artifact; installing from PYTHONPATH (env.sh)"
    fi
}



# =============================================================================
# CALLBACK: post_build — package PyTorch artifact (env.sh + wheels/) for consumers
# Mirrors the pattern used by numpy.sh/scipy post_build.
# =============================================================================
post_build() {
    log_info "Packaging PyTorch artifact..."

    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir pytorch "${PACKAGE_VERSION}")"

    local wheel_file
    wheel_file=$(ls dist/*.whl 2>/dev/null | head -1)

    if [[ -z "${wheel_file}" ]]; then
        log_warn "No PyTorch wheel found in dist/ — artifact will not be created"
        return
    fi

    local python_version
    python_version=$(python -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")

    log_info "Packaging PyTorch artifact to ${ARTIFACT_DIR} for Python ${python_version}..."
    mkdir -p "${ARTIFACT_DIR}"

    local site_packages="${ARTIFACT_DIR}/lib/python${python_version}/site-packages"
    mkdir -p "${site_packages}"
    python -m pip install --target="${site_packages}" --no-deps "${wheel_file}"

    mkdir -p "${ARTIFACT_DIR}/wheels"
    cp "${wheel_file}" "${ARTIFACT_DIR}/wheels/"

    if [[ -f "LICENSE" ]]; then
        cp LICENSE "${ARTIFACT_DIR}/LICENSE"
    fi

    cat > "${ARTIFACT_DIR}/env.sh" << 'EOF'
# PyTorch environment
export PYTORCH_PREFIX="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export TORCH_HOME="${PYTORCH_PREFIX}"
_pytorch_python_version="$(python -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')" 2>/dev/null || python3 -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")"
export PYTHONPATH="${PYTORCH_PREFIX}/lib/python${_pytorch_python_version}/site-packages:${PYTHONPATH:-}"
export LD_LIBRARY_PATH="${PYTORCH_PREFIX}/lib:${LD_LIBRARY_PATH:-}"
export LIBRARY_PATH="${PYTORCH_PREFIX}/lib:${LIBRARY_PATH:-}"
export CPATH="${PYTORCH_PREFIX}/include:${CPATH:-}"
export CMAKE_PREFIX_PATH="${PYTORCH_PREFIX}:${CMAKE_PREFIX_PATH:-}"
export TORCH_INSTALL_PREFIX="${PYTORCH_PREFIX}"
export Torch_DIR="${PYTORCH_PREFIX}/share/cmake/Torch"
export USE_CUDA=0
export USE_CUDNN=0
unset _pytorch_python_version
EOF

    generate_artifact_manifest "${ARTIFACT_DIR}" \
        "pytorch" "${PACKAGE_VERSION}" \
        "${PACKAGE_URL}" "BSD-3-Clause" \
        "openblas" "abseil-cpp" "libprotobuf" "numpy"

    log_info "PyTorch artifact created at ${ARTIFACT_DIR} for Python ${python_version}"
}

# =============================================================================
# CALLBACK: custom_test_command — smoke-test torch import (full test suite skipped for artifact build)
# =============================================================================
custom_test_command() {
    log_info "Verifying torch package import (full test suite skipped)"
    # Run outside the source tree: there, "import torch" loads the uncompiled ./torch folder,
    # and pip skips the wheel because it sees ./torch.egg-info through PYTHONPATH.
    (
        cd "$(mktemp -d)" &&
        python -m pip install --force-reinstall --no-deps "${OUTPUT_DIR}"/torch-*.whl &&
        python -c "import torch; print('torch version:', torch.__version__)"
    )
}

# =============================================================================
# Execute the build
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
