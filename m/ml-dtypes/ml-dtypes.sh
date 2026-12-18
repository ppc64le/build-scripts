#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : ml_dtypes
# Version       : v0.4.1
# Source repo   : https://github.com/jax-ml/ml_dtypes
# Tested on     : UBI:9.3
# Language      : Python, C++
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <sai.kiran.nukala@ibm.com>
#
# Disclaimer    : This script has been tested in root mode on given
# ==========      platform using the mentioned version of the package.
#                 It may not work as expected with newer versions of the
#                 package and/or distribution. In such case, please
#                 contact "Maintainer" of this script.
#
# Notes:
#   - ml_dtypes provides custom NumPy dtype extensions (bfloat16, float8, etc.)
#   - Uses pybind11 for C++ bindings with Eigen headers
#   - Eigen is vendored as a git submodule (third_party/eigen)
#   - Container environment provides: gcc/g++, cmake
#   - Repository is pre-cloned with full history for version flexibility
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
