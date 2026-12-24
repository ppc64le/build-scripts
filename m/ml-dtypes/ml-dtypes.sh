#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : ml_dtypes
# Version       : v0.4.1
# Source repo   : https://github.com/jax-ml/ml_dtypes
# Tested on     : UBI:9.6
# Language      : Python, C++
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <sai.kiran.nukala@ibm.com>
# -----------------------------------------------------------------------------

# Get script directory for template sourcing
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="ml_dtypes"
PACKAGE_VERSION="${1:-v0.4.1}"
PACKAGE_URL="https://github.com/jax-ml/ml_dtypes"

# =============================================================================
# REQUIRED: Dependencies
# System packages needed for building ml_dtypes
# Note: gcc/g++, cmake are provided by the container
# =============================================================================
RH_DEP_PKGS="git python3-devel python3-pip"
DEB_DEP_PKGS="git python3-dev python3-pip python3-venv"
SLES_DEP_PKGS="git python3-devel python3-pip"

# Publishes the repaired wheel as an artifact (consumed by TensorFlow) so it
# is not compiled/fetched from PyPI again. Triggers templates/lib/artifacts.sh.
PROVIDES_ARTIFACT="ml_dtypes"
LICENSE_SPDX="Apache-2.0"

# =============================================================================
# CALLBACK: post_build — Package the repaired wheel as the ml_dtypes artifact
# =============================================================================
post_build() {
    log_info "Packaging ml_dtypes artifact..."

    local ARTIFACT_DIR python_version wheel_file
    ARTIFACT_DIR="$(artifact_dir "ml_dtypes" "${PACKAGE_VERSION}")"
    python_version=$(python -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")

    wheel_file=$(ls "${OUTPUT_DIR:-/tmp}"/ml_dtypes-*.whl 2>/dev/null | head -1)
    if [[ -z "${wheel_file}" ]]; then
        wheel_file=$(ls dist/ml_dtypes-*.whl 2>/dev/null | head -1)
    fi
    if [[ -z "${wheel_file}" ]]; then
        log_warn "No ml_dtypes wheel found — artifact will not be created"
        return 0
    fi

    log_info "Packaging ml_dtypes artifact to ${ARTIFACT_DIR} for Python ${python_version}..."
    mkdir -p "${ARTIFACT_DIR}/wheels"
    cp "${wheel_file}" "${ARTIFACT_DIR}/wheels/"

    local site_packages="${ARTIFACT_DIR}/lib/python${python_version}/site-packages"
    mkdir -p "${site_packages}"
    python -m pip install --target="${site_packages}" --no-deps "${wheel_file}"

    if [[ -f "LICENSE" ]]; then
        cp LICENSE "${ARTIFACT_DIR}/LICENSE"
    fi

    cat > "${ARTIFACT_DIR}/env.sh" << 'EOF'
# ml_dtypes environment
export ML_DTYPES_PREFIX="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
_ml_dtypes_python_version="$(python -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')" 2>/dev/null || python3 -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")"
export PYTHONPATH="${ML_DTYPES_PREFIX}/lib/python${_ml_dtypes_python_version}/site-packages:${PYTHONPATH:-}"
unset _ml_dtypes_python_version
EOF

    generate_artifact_manifest "${ARTIFACT_DIR}" \
        "ml_dtypes" "${PACKAGE_VERSION}" \
        "${PACKAGE_URL}" "${LICENSE_SPDX}"

    log_info "ml_dtypes artifact created at ${ARTIFACT_DIR} for Python ${python_version}"
}

# =============================================================================
# CALLBACK: post_clone
# Initialize submodules (Eigen is required for pybind11 bindings)
# =============================================================================
post_clone() {
    log_info "Initializing git submodules (Eigen headers)..."
    git submodule update --init --recursive

    # Verify Eigen headers are present
    if [[ -d "third_party/eigen" ]]; then
        log_info "Eigen submodule initialized successfully"
    else
        log_warn "third_party/eigen directory not found - build may fail"
    fi
}

# =============================================================================
# CALLBACK: pre_build
# Install build dependencies that ml_dtypes needs
# Note: This runs INSIDE .venv-build, so pip install works correctly
# =============================================================================
pre_build() {
    log_info "Installing build dependencies..."
    
    # Install tomli first - required to parse pyproject.toml
    # Note: tomli is built into Python 3.11+ as tomllib, but we need the backport for consistency
    log_info "Installing tomli for pyproject.toml parsing..."
    pip install tomli
    
    # Extract and install build-system requirements from pyproject.toml
    # This makes the script version-agnostic - each version specifies its own requirements
    if [[ -f "pyproject.toml" ]]; then
        log_info "Extracting build-system requirements from pyproject.toml..."
        
        # Install requirements one by one to handle environment markers correctly
        python3 -c "
import tomli
import subprocess
import sys

with open('pyproject.toml', 'rb') as f:
    requires = tomli.load(f)['build-system']['requires']
    
# Install all at once - pip handles markers
subprocess.run([sys.executable, '-m', 'pip', 'install'] + requires, check=True)
"
    else
        # Fallback for older versions without pyproject.toml (e.g., v0.1.0)
        log_warn "pyproject.toml not found, using fallback dependencies for older versions"
        log_info "Installing numpy and pybind11 (common build dependencies)"
        pip install numpy pybind11
    fi
    
    # Install setuptools-scm for version detection from git tags
    pip install setuptools-scm 
}

# =============================================================================
# CALLBACK: custom_test_command
# Run tests with proper dependencies
# =============================================================================
custom_test_command() {
    log_info "Installing test dependencies..."

    # Install test dependencies - use numpy<2 to match build environment
    pip install pytest absl-py "numpy<2"

    # Ensure we have a working pytest
    pip install --upgrade "pytest>=7.0"

    log_info "Running pytest..."

    # Run pytest with clean options
    pytest \
        -o "addopts=" \
        --disable-warnings
}

# =============================================================================
# Source the Python template to execute the build workflow
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
