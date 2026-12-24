#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : h5py
# Version       : 3.11.0
# Source repo   : https://github.com/h5py/h5py
# Tested on     : UBI:9.6
# Language      : Python, Cython
# Script License: Apache License, Version 2 or later
# Maintainer    : IBM
# -----------------------------------------------------------------------------

# Get script directory for template sourcing
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="h5py"
PACKAGE_VERSION="${1:-3.11.0}"
PACKAGE_URL="https://github.com/h5py/h5py"

# =============================================================================
# Artifact Declaration (Tier 4 - depends on hdf5)
# Triggers templates/lib/artifacts.sh to be sourced
# PROVIDES_ARTIFACT: the repaired wheel is published for downstream consumers
# (e.g. TensorFlow) so they do not rebuild/fetch h5py from PyPI.
# =============================================================================
BUILD_DEPS="hdf5"
PROVIDES_ARTIFACT="h5py"
LICENSE_SPDX="BSD-3-Clause"

# =============================================================================
# REQUIRED: Dependencies
# System packages needed for building h5py
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ make pkgconfig python3-devel python3-pip"
DEB_DEP_PKGS="git gcc g++ make pkg-config python3-dev python3-pip python3-venv"
SLES_DEP_PKGS="git gcc gcc-c++ make pkg-config python3-devel python3-pip"

# h5py 3.12+ uses PEP 639 license format, requires setuptools>=70
_h5py_ver="${PACKAGE_VERSION%%.*}"
_h5py_minor="${PACKAGE_VERSION#*.}"
_h5py_minor="${_h5py_minor%%.*}"
if [[ "$_h5py_ver" -ge 4 ]] 2>/dev/null || { [[ "$_h5py_ver" -eq 3 ]] && [[ "$_h5py_minor" -ge 12 ]]; } 2>/dev/null; then
    SETUPTOOLS_VERSION=">=70"
fi
unset _h5py_ver _h5py_minor

# =============================================================================
# CALLBACK: pre_build
# Source hdf5 artifact and install Cython
# Note: This runs INSIDE .venv-build, so pip install works correctly
# =============================================================================
pre_build() {
    # Source hdf5 artifact (sets HDF5_DIR, HDF5_PREFIX, LD_LIBRARY_PATH, etc.)
    if ! source_artifact hdf5; then
        log_error "hdf5 artifact not found!"
        log_error "Build hdf5 first: h/hdf5/hdf5.sh"
        return 1
    fi

    # Verify HDF5 is available
    log_info "Using HDF5:"
    log_info "  HDF5_DIR=${HDF5_DIR:-unset}"
    log_info "  HDF5_PREFIX=${HDF5_PREFIX:-unset}"

    # Install build dependencies
    log_info "Installing Cython and numpy for building h5py..."
    pip install "cython>=0.29" numpy pkgconfig
}

# =============================================================================
# CALLBACK: custom_test_command
# Run tests with HDF5 library in path
# =============================================================================
custom_test_command() {
    log_info "Installing test dependencies..."
    # pytest-mpi required by h5py's conftest.py even if not running MPI tests
    pip install pytest pytest-mpi

    # Source hdf5 artifact for runtime
    source_artifact hdf5 || true

    # Install h5py into test venv with HDF5_DIR set
    log_info "Installing h5py in test environment..."
    if ! pip install .; then
        log_error "Failed to install h5py in test environment"
        return 1
    fi

    log_info "Running h5py tests..."

    # These tests are known to have platform-specific issues:
    # - test_dataset.py: Complex dataset operations with platform-specific behavior
    # - test_h5d_direct_chunk.py: Direct chunk operations (HDF5 version dependent)
    # - test_h5t.py: Type handling differences across platforms
    # - test_highlevel_vds.py: Virtual dataset support varies
    # - test_file.py: File locking behavior differences
    # - test_append_permissions: Permission handling varies by platform

    # IMPORTANT: h5py's __init__.py blocks imports from inside the source tree.
    # Even cd'ing to a temp dir isn't enough - PYTHONPATH may still include /workspace.
    # We must:
    # 1. cd to temp dir (outside source tree)
    # 2. Clear PYTHONPATH to force Python to only find installed h5py
    # 3. Use --pyargs to find h5py in site-packages
    local test_dir
    test_dir=$(mktemp -d)
    cd "${test_dir}"

    # Clear PYTHONPATH to prevent source tree from being found
    # The venv's site-packages is already in sys.path from activation
    unset PYTHONPATH

    pytest \
        --pyargs h5py \
        -k "not test_append_permissions" \
        --ignore=h5py/tests/test_dataset.py \
        --ignore=h5py/tests/test_h5d_direct_chunk.py \
        --ignore=h5py/tests/test_h5t.py \
        --ignore=h5py/tests/test_vds/test_highlevel_vds.py \
        --ignore=h5py/tests/test_file.py \
        --disable-warnings
    local result=$?
    rm -rf "${test_dir}"
    return $result
}

# =============================================================================
# CALLBACK: post_build
# 1. Collect licenses from dependencies for wheel compliance
# 2. Package the repaired wheel as the h5py artifact (libhdf5 is bundled into
#    the wheel by auditwheel, so the wheel is self-contained)
# =============================================================================
post_build() {
    log_info "Collecting dependency licenses..."

    local license_dir="${PWD}/licenses"
    mkdir -p "${license_dir}"

    # Collect all artifact licenses
    collect_dependency_licenses "${license_dir}"

    if [[ -f "${license_dir}/THIRD_PARTY_LICENSES.txt" ]]; then
        log_info "License collection complete"
    fi

    log_info "Packaging h5py artifact..."

    local ARTIFACT_DIR wheel_file python_version
    ARTIFACT_DIR="$(artifact_dir "h5py" "${PACKAGE_VERSION}")"
    python_version=$(python -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")

    # Prefer the repaired wheel written to OUTPUT_DIR by python.sh
    wheel_file=$(ls "${OUTPUT_DIR:-/tmp}"/h5py-*.whl 2>/dev/null | head -1)
    if [[ -z "${wheel_file}" ]]; then
        wheel_file=$(ls dist/wheelhouse/h5py-*.whl dist/h5py-*.whl 2>/dev/null | head -1)
    fi
    if [[ -z "${wheel_file}" ]]; then
        log_warn "No h5py wheel found — artifact will not be created"
        return 0
    fi

    log_info "Packaging h5py artifact to ${ARTIFACT_DIR} for Python ${python_version}..."
    mkdir -p "${ARTIFACT_DIR}/wheels"
    cp "${wheel_file}" "${ARTIFACT_DIR}/wheels/"

    local site_packages="${ARTIFACT_DIR}/lib/python${python_version}/site-packages"
    mkdir -p "${site_packages}"
    python -m pip install --target="${site_packages}" --no-deps "${wheel_file}"

    if [[ -f "LICENSE" ]]; then
        cp LICENSE "${ARTIFACT_DIR}/LICENSE"
    fi

    cat > "${ARTIFACT_DIR}/env.sh" << 'EOF'
# h5py environment
export H5PY_PREFIX="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
_h5py_python_version="$(python -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')" 2>/dev/null || python3 -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")"
export PYTHONPATH="${H5PY_PREFIX}/lib/python${_h5py_python_version}/site-packages:${PYTHONPATH:-}"
unset _h5py_python_version
EOF

    generate_artifact_manifest "${ARTIFACT_DIR}" \
        "h5py" "${PACKAGE_VERSION}" \
        "${PACKAGE_URL}" "${LICENSE_SPDX}" \
        "hdf5"

    log_info "h5py artifact created at ${ARTIFACT_DIR} for Python ${python_version}"
}

# =============================================================================
# Source the Python template to execute the build workflow
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
