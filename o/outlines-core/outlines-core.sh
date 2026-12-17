#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : outlines-core
# Version       : 0.1.26
# Source repo   : https://github.com/dottxt-ai/outlines-core
# Tested on     : UBI:9.3
# Language      : Python (with Rust extension via Maturin)
# Script License: Apache License, Version 2 or later
# Maintainer    : Ramnath Nayak <Ramnath.Nayak@ibm.com>
#
# Disclaimer    : This script has been tested in root mode on given
# ==========      platform using the mentioned version of the package.
#                 It may not work as expected with newer versions of the
#                 package and/or distribution. In such case, please
#                 contact "Maintainer" of this script.
#
# Notes:
#   - outlines-core is a Rust-based Python package using Maturin for builds
#   - Requires Rust 1.85.0+ (container environment provides Rust)
#   - Uses PyO3 for Python bindings
#   - Test dependencies (PyTorch, SciPy) are optional and may not be available
#     on all platforms - tests requiring them are deselected
# -----------------------------------------------------------------------------

# Get script directory for template sourcing
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="outlines-core"
PACKAGE_VERSION="${1:-0.1.26}"
PACKAGE_URL="https://github.com/dottxt-ai/outlines-core"

# =============================================================================
# REQUIRED: Dependencies
# Note: Rust/Cargo are provided by container environment
# OpenSSL dev headers needed for Rust TLS features (rustls-tls, hf-hub)
# =============================================================================
RH_DEP_PKGS="git openssl-devel python3-devel python3-pip gcc"
DEB_DEP_PKGS="git libssl-dev python3-dev python3-pip python3-venv gcc"
SLES_DEP_PKGS="git libopenssl-devel python3-devel python3-pip gcc"

# =============================================================================
# Build configuration
# maturin is a PEP 517 build backend - pip install works with it
# =============================================================================
NO_BUILD_ISOLATION=true

# =============================================================================
# CALLBACK: pre_build
# Install maturin and set up feature flags for Rust build
# =============================================================================
pre_build() {
    log_info "Installing maturin for Rust-Python binding build..."
    pip install "maturin>=1.0,<2.0"

    # Verify Rust is available
    if ! command -v cargo &> /dev/null; then
        log_error "Rust/Cargo not found. Container should provide Rust 1.85.0+"
        return 1
    fi

    RUST_VERSION=$(rustc --version | grep -oE '[0-9]+\.[0-9]+\.[0-9]+')
    log_info "Detected Rust version: ${RUST_VERSION}"

    # Set maturin feature flags via environment variable
    # This tells maturin's PEP 517 backend to enable python-bindings feature
    export MATURIN_PEP517_ARGS="--features python-bindings"
}

# =============================================================================
# CALLBACK: custom_test_command
# Run tests with heavy dependencies (PyTorch, SciPy) excluded
# These dependencies may not be available as pre-built wheels on all platforms
# =============================================================================
custom_test_command() {
    log_info "Installing test dependencies..."

    # Install basic test requirements (skip heavy deps that need source builds)
    pip install pytest pytest-mock pydantic numpy || true

    # Attempt to install optional test deps - these may fail on ppc64le
    pip install scipy 2>/dev/null || log_warn "scipy not available - some tests will be skipped"
    pip install torch 2>/dev/null || log_warn "PyTorch not available - some tests will be skipped"

    # Remove plugins that may cause issues
    pip uninstall -y pytest-cov pytest-xdist pytest-codspeed pytest-benchmark 2>/dev/null || true

    log_info "Running tests (excluding tests requiring unavailable dependencies)..."

    # Run tests, excluding those that require heavy dependencies
    # - Tests requiring torch/scipy are marked or will fail gracefully
    # - Use -o "addopts=" to clear any pytest configuration that may reference plugins
    pytest \
        -o "addopts=" \
        -W ignore::FutureWarning \
        --ignore=tests/test_numba_interop.py \
        -k "not torch and not scipy and not benchmark" \
        --disable-warnings \
        -v \
        || {
            local exit_code=$?
            # Check if it's a collection error vs actual test failure
            if [[ $exit_code -eq 5 ]]; then
                log_warn "No tests collected - this may be expected if all tests require unavailable deps"
                return 0
            fi
            return $exit_code
        }
}

# =============================================================================
# Source the Python template to execute the build workflow
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"