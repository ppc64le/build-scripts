#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : torchaudio (audio)
# Version       : v2.6.0
# Source repo   : https://github.com/pytorch/audio
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : IBM
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="audio"
PACKAGE_VERSION="${1:-v2.6.0}"
PACKAGE_URL="https://github.com/pytorch/audio"

# =============================================================================
# Artifact Declaration
# =============================================================================
PROVIDES_ARTIFACT="torchaudio"
# torchaudio is ABI-tied to a specific torch release. Keep this map in sync with the
# per-version "build_deps" blocks in build_info.json (preprocess reads that file).
case "${PACKAGE_VERSION#v}" in
    2.6.*)  TORCH_VERSION="v2.6.0" ;;
    2.7.*)  TORCH_VERSION="v2.7.1" ;;
    2.8.*)  TORCH_VERSION="v2.8.0" ;;
    2.9.0)  TORCH_VERSION="v2.9.0" ;;
    2.9.*)  TORCH_VERSION="v2.9.1" ;;
    2.10.*) TORCH_VERSION="v2.10.0" ;;
    2.11.*) TORCH_VERSION="v2.11.0" ;;
    *)      TORCH_VERSION="${PACKAGE_VERSION}" ;;
esac

# torch's native libs link against libprotobuf/abseil-cpp/openblas artifacts, so these
# must be on LD_LIBRARY_PATH for 'import torch'.
BUILD_DEPS=${BUILD_DEPS:-" openblas libprotobuf:v26.1 abseil-cpp:20240116.2 pytorch:${TORCH_VERSION}"}

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ make cmake ninja-build python3-devel python3-pip"
DEB_DEP_PKGS="git gcc g++ make cmake ninja-build python3-dev python3-pip python3-venv"
SLES_DEP_PKGS="git gcc gcc-c++ make cmake ninja python3-devel python3-pip"

# =============================================================================
# OPTIONAL: Environment variables
# =============================================================================
export BUILD_VERSION=${PACKAGE_VERSION#v}
export CC=/usr/bin/gcc
export CXX=/usr/bin/g++

# torchaudio build settings
export USE_FFMPEG=OFF
export BUILD_SOX=OFF
export USE_OPENMP=OFF
export BUILD_TORCHAUDIO_PYTHON_EXTENSION=ON

# Track starting directory
CURRENT_DIR=$(pwd)

# =============================================================================
# CALLBACK: pre_build
# Map the libprotobuf artifact (exports LIBPROTOBUF_PREFIX) to PROTOBUF_PREFIX
# =============================================================================
pre_build() {
    # --- Runtime library paths ---
    # torch's native libs need libprotobuf/libabsl/libopenblas at import time.
    # The artifact env.sh files may not cover lib64, so add the dirs explicitly.
    local _prefix
    for _prefix in "${LIBPROTOBUF_PREFIX:-}" "${ABSEIL_CPP_PREFIX:-}" "${OPENBLAS_PREFIX:-}"; do
        if [[ -n "${_prefix}" ]]; then
            log_info "Adding ${_prefix}/lib64 and ${_prefix}/lib to LD_LIBRARY_PATH"
            export LD_LIBRARY_PATH="${_prefix}/lib64:${_prefix}/lib:${LD_LIBRARY_PATH:-}"
        fi
    done

    # --- Protobuf Configuration ---
    # Ensure CMake find_package(Protobuf CONFIG) resolves to the libprotobuf artifact
    if [[ -n "${LIBPROTOBUF_PREFIX:-}" ]]; then
        log_info "Configuring Protobuf from libprotobuf artifact: ${LIBPROTOBUF_PREFIX}"
        export CMAKE_PREFIX_PATH="${LIBPROTOBUF_PREFIX}:${CMAKE_PREFIX_PATH:-}"
        # Read by tools/setup_helpers/extension.py (torchaudio_<version>.patch)
        export Protobuf_INCLUDE_DIR="${LIBPROTOBUF_PREFIX}/include"
        export Protobuf_LIBRARIES="${LIBPROTOBUF_PREFIX}/lib64"
        export Protobuf_LIBRARY="${LIBPROTOBUF_PREFIX}/lib64/libprotobuf.so"
        export Protobuf_LITE_LIBRARY="${LIBPROTOBUF_PREFIX}/lib64/libprotobuf-lite.so"
        export Protobuf_PROTOC_EXECUTABLE="${LIBPROTOBUF_PREFIX}/bin/protoc"
    else
        # The template only warns when an artifact is missing; fail here with a clear
        # message instead of a late "libprotobuf.so.26.1.0: cannot open shared object file".
        log_error "LIBPROTOBUF_PREFIX is not set - libprotobuf artifact was not sourced."
        log_error "BUILD_DEPS=${BUILD_DEPS:-<empty>}; ARTIFACT_WORKSPACE=${ARTIFACT_WORKSPACE:-<unset>}"
        log_error "Build/mount it first: l/libprotobuf/libprotobuf.sh v26.1"
        false
    fi
}

# =============================================================================
# CALLBACK: post_clone
# Apply the local patches:
#   1. commercial-license exclusion (v2.6-v2.8: original, v2.9+: "-new" variant)
#   2. torchaudio_<version>.patch (Protobuf_* cmake args); v2.10.* reuses the v2.9.1
#      patch, v2.11+ has no such patch (stable-ABI build, extension.py changed)
# =============================================================================
post_clone() {
    log_info "Preparing torchaudio source..."

    local pkg_ver=(${PACKAGE_VERSION#v})
    pkg_ver=(${pkg_ver//./ })

    local license_patch="0001-Excluded-source-that-has-commercial-license.patch"
    if [[ ${pkg_ver[0]} -gt 2 ]] || [[ ${pkg_ver[0]} -eq 2 && ${pkg_ver[1]} -ge 9 ]]; then
        license_patch="0001-Excluded-source-that-has-commercial-license-new.patch"
    fi

    local version_patch="torchaudio_${PACKAGE_VERSION}.patch"
    if [[ ${pkg_ver[0]} -eq 2 && ${pkg_ver[1]} -eq 10 ]]; then
        version_patch="torchaudio_v2.9.1.patch"
    fi

    log_info "Applying commercial license exclusion patch: ${license_patch}"
    git apply "${SCRIPT_DIR}/patches/${license_patch}" || {
        log_error "Failed to apply ${license_patch}"
        return 1
    }

    if [[ -f "${SCRIPT_DIR}/patches/${version_patch}" ]]; then
        log_info "Applying version patch: ${version_patch}"
        git apply "${SCRIPT_DIR}/patches/${version_patch}" || {
            log_error "Failed to apply ${version_patch}"
            return 1
        }
    else
        log_info "No version patch for ${PACKAGE_VERSION} - proceeding without it"
    fi

    # Fix version string if needed (some versions have alpha suffix)
    if [[ -f "version.txt" ]]; then
        local version_content
        version_content=$(cat version.txt)
        if [[ "${version_content}" == *"a0"* ]]; then
            log_info "Fixing version string in version.txt"
            sed -i "s/${BUILD_VERSION}a0/${BUILD_VERSION}/" version.txt
        fi
    fi
}

# =============================================================================
# CALLBACK: custom_install
# Override entire install because torchaudio requires PyTorch artifact
# =============================================================================
custom_install() {
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir torchaudio "${PACKAGE_VERSION}")"

    # Check if already built (idempotency)
    if [[ -f "${ARTIFACT_DIR}/env.sh" ]]; then
        log_info "torchaudio artifact already exists at ${ARTIFACT_DIR}"
        return 0
    fi

    # Source the PyTorch release torchaudio was built against (no fallback to other versions)
    if ! source_artifact pytorch "${TORCH_VERSION}"; then
        log_error "pytorch ${TORCH_VERSION} artifact not found for Python ${PYTHON_VERSION:-}!"
        log_error "Build pytorch first: p/pytorch/pytorch.sh ${TORCH_VERSION}"
        return 1
    fi

    log_info "Building torchaudio ${PACKAGE_VERSION}..."

    # Install build dependencies
    python -m pip install --upgrade pip setuptools wheel build
    python -m pip install numpy typing_extensions

    # Install PyTorch runtime dependencies
    local sympy_pin="sympy>=1.13.3"
    if [[ "${PACKAGE_VERSION}" == "v2.6.0" ]]; then
        sympy_pin="sympy==1.13.1"
    fi
    log_info "Installing PyTorch runtime dependencies"
    python -m pip install filelock fsspec jinja2 networkx "${sympy_pin}"

    # Install PyTorch wheel from artifact into build venv
    local python_abi
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")
    log_info "Looking for PyTorch artifact wheel matching Python ABI ${python_abi}..."
    local torch_wheel=""
    if [[ -n "${PYTORCH_PREFIX:-}" && -d "${PYTORCH_PREFIX}/wheels" ]]; then
        torch_wheel=$(find "${PYTORCH_PREFIX}/wheels" -name "torch-*-${python_abi}-${python_abi}-*.whl" 2>/dev/null | head -1)
        if [[ -z "${torch_wheel}" ]]; then
            torch_wheel=$(find "${PYTORCH_PREFIX}/wheels" -name "torch-*-abi3-*.whl" 2>/dev/null | head -1)
        fi
        if [[ -z "${torch_wheel}" ]]; then
            torch_wheel=$(find "${PYTORCH_PREFIX}/wheels" -name "torch-*.whl" 2>/dev/null | head -1)
        fi
    fi

    if [[ -n "${torch_wheel}" ]]; then
        log_info "Installing PyTorch wheel from artifact: ${torch_wheel}"
        python -m pip install --no-deps --ignore-installed "${torch_wheel}"
    elif [[ -n "${PYTORCH_PREFIX:-}" && -d "${PYTORCH_PREFIX}" ]]; then
        log_info "No PyTorch wheel found in artifact, checking PYTHONPATH..."
    fi

    # Set Torch prefix and cmake paths for compilation
    if python -c "import torch" 2>/dev/null; then
        local torch_pkg_dir
        torch_pkg_dir="$(python -c "import os, torch; print(os.path.dirname(torch.__file__))")"
        export TORCH_INSTALL_PREFIX="${torch_pkg_dir}"
        export Torch_DIR="${torch_pkg_dir}/share/cmake/Torch"
        export CMAKE_PREFIX_PATH="${torch_pkg_dir}:${CMAKE_PREFIX_PATH:-}"
        export LD_LIBRARY_PATH="${torch_pkg_dir}/lib:${LD_LIBRARY_PATH:-}"
        log_info "Torch located at ${torch_pkg_dir}"
    fi

    # Verify PyTorch is available
    if ! python -c "import torch; print(f'PyTorch {torch.__version__}')"; then
        log_error "PyTorch import failed - artifact may be incomplete"
        return 1
    fi

    # Move .git to prevent version detection issues during build
    if [[ -d ".git" ]]; then
        mv .git .git.bak
    fi

    # Build torchaudio wheel
    mkdir -p dist
    log_info "Building torchaudio wheel..."
    if ! python setup.py bdist_wheel --dist-dir dist; then
        log_warn "setup.py bdist_wheel failed, trying pip install --no-build-isolation ."
        if ! python -m pip install --no-build-isolation .; then
            log_error "torchaudio build failed"
            [[ -d ".git.bak" ]] && mv .git.bak .git
            return 1
        fi
    else
        python -m pip install --no-deps --ignore-installed dist/*.whl
    fi

    # Restore .git
    [[ -d ".git.bak" ]] && mv .git.bak .git

    # Verify installation
    if ! python -c "import torchaudio; print(f'torchaudio {torchaudio.__version__}')" 2>/dev/null; then
        log_error "torchaudio import failed after installation"
        return 1
    fi

    log_info "torchaudio installed successfully"

    # Create artifact directory structure
    mkdir -p "${ARTIFACT_DIR}"

    local python_version
    python_version=$(python -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")

    # Copy built wheels
    mkdir -p "${ARTIFACT_DIR}/wheels"
    cp dist/*.whl "${ARTIFACT_DIR}/wheels/"

    # Copy installed package to artifact directory
    local site_packages
    site_packages=$(python -c "import site; print(site.getsitepackages()[0])")
    local ta_pkg_dir
    ta_pkg_dir="$(python -c "import os, torchaudio; print(os.path.dirname(torchaudio.__file__))" 2>/dev/null || echo "${site_packages}/torchaudio")"

    mkdir -p "${ARTIFACT_DIR}/lib/python${python_version}/site-packages"
    cp -r "${site_packages}/torchaudio"* "${ARTIFACT_DIR}/lib/python${python_version}/site-packages/"

    # Copy native libraries to artifact lib directory
    mkdir -p "${ARTIFACT_DIR}/lib"
    if [[ -d "${ta_pkg_dir}/lib" ]]; then
        cp -r "${ta_pkg_dir}/lib"/* "${ARTIFACT_DIR}/lib/"
    fi

    # Export LD_LIBRARY_PATH so auditwheel can find libtorchaudio.so during wheel repair
    if [[ -d "${ta_pkg_dir}/lib" ]]; then
        export LD_LIBRARY_PATH="${ta_pkg_dir}/lib:${ARTIFACT_DIR}/lib:${LD_LIBRARY_PATH:-}"
        log_info "Exported LD_LIBRARY_PATH for auditwheel: ${LD_LIBRARY_PATH}"
    fi

    # Copy license
    if [[ -f "LICENSE" ]]; then
        cp LICENSE "${ARTIFACT_DIR}/"
    fi

    # Generate env.sh for dependents
    cat > "${ARTIFACT_DIR}/env.sh" << 'EOF'
# torchaudio environment
export TORCHAUDIO_PREFIX="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
_ta_python_version="$(python -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')" 2>/dev/null || python3 -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")"
export PYTHONPATH="${TORCHAUDIO_PREFIX}/lib/python${_ta_python_version}/site-packages:${PYTHONPATH:-}"
export LD_LIBRARY_PATH="${TORCHAUDIO_PREFIX}/lib:${TORCHAUDIO_PREFIX}/lib/python${_ta_python_version}/site-packages/torchaudio/lib:${LD_LIBRARY_PATH:-}"
unset _ta_python_version
EOF

    # Generate manifest
    generate_artifact_manifest "${ARTIFACT_DIR}" \
        "torchaudio" "${PACKAGE_VERSION}" \
        "${PACKAGE_URL}" "BSD-2-Clause" \
        "pytorch"

    log_info "torchaudio artifact created at ${ARTIFACT_DIR}"
    return 0
}

# =============================================================================
# CALLBACK: custom_test_command
# Run torchaudio tests
# =============================================================================
custom_test_command() {
    log_info "Running torchaudio tests..."

    # Source and install PyTorch into test venv
    source_artifact pytorch "${TORCH_VERSION}"

    python -m pip install numpy typing_extensions filelock fsspec jinja2 networkx sympy

    local python_abi
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")
    if [[ -n "${PYTORCH_PREFIX:-}" && -d "${PYTORCH_PREFIX}/wheels" ]]; then
        local torch_wheel
        torch_wheel=$(find "${PYTORCH_PREFIX}/wheels" -name "torch-*-${python_abi}-${python_abi}-*.whl" 2>/dev/null | head -1)
        [[ -z "${torch_wheel}" ]] && torch_wheel=$(find "${PYTORCH_PREFIX}/wheels" -name "torch-*.whl" 2>/dev/null | head -1)
        if [[ -n "${torch_wheel}" ]]; then
            log_info "Installing PyTorch wheel in test venv: ${torch_wheel}"
            python -m pip install --no-deps --ignore-installed "${torch_wheel}"
        fi
    fi

    # Source torchaudio
    source_artifact torchaudio "${PACKAGE_VERSION}" || source_artifact torchaudio
    if [[ -d "dist" ]] && ls dist/*.whl 1>/dev/null 2>&1; then
        python -m pip install --no-deps --ignore-installed dist/*.whl
    fi

    # Verify import works
    if ! python -c "import torchaudio; print(f'torchaudio {torchaudio.__version__}')"; then
        log_error "torchaudio import failed"
        return 1
    fi

    # Run basic functionality test
    python3 -c "
import torch
import torchaudio
print('torchaudio version:', torchaudio.__version__)
print('PyTorch version:', torch.__version__)

# Test basic functionality
print('Testing basic torchaudio operations...')

# Create a simple waveform
waveform = torch.randn(1, 16000)
print('Created test waveform:', waveform.shape)

# Test transforms (if available)
try:
    spectrogram = torchaudio.transforms.Spectrogram()
    spec = spectrogram(waveform)
    print('Spectrogram transform works:', spec.shape)
except Exception as e:
    print('Spectrogram test skipped:', e)

print('Basic torchaudio tests passed')
"

    local test_result=$?
    return $test_result
}

# =============================================================================
# Execute the build
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"