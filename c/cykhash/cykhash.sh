#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : cykhash
# Version       : v2.0.0
# Source repo   : https://github.com/realead/cykhash
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2.0 or later
# Maintainer    : Rosman Carino <rcarino@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="cykhash"
PACKAGE_VERSION="${1:-v2.0.0}"
PACKAGE_URL="https://github.com/realead/cykhash"

# =============================================================================
# Artifact dependencies
# =============================================================================
BUILD_DEPS=${BUILD_DEPS:-"numpy:v2.2.5"}

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git python3-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# HELPER: Python 3.12+ needs NumPy 2.x (artifact); older Pythons use numpy<1.24
# =============================================================================
# - Python 3.12+: numpy>=2.0 (pkg_resources.ImpImporter removed in Python 3.12)
# - Python <3.12: numpy<1.24 (compatible with v2.0.0 tests using np.object)
needs_numpy2() {
    local python_major python_minor

    python_major=$(python -c "import sys; print(sys.version_info.major)")
    python_minor=$(python -c "import sys; print(sys.version_info.minor)")

    [ "$python_major" -gt 3 ] || [ "$python_minor" -ge 12 ]
}

# =============================================================================
# HELPER: install NumPy (artifact for 3.12+, PyPI numpy<1.24 otherwise)
# =============================================================================
install_numpy() {
    local python_abi numpy_wheel="" numpy_artifact_site

    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")
    numpy_artifact_site="${NUMPY_PREFIX:-}/lib/python$(python -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")/site-packages"

    if needs_numpy2; then
        log_info "Looking for NumPy artifact wheel matching Python ABI ${python_abi}"
        if [[ -n "${NUMPY_PREFIX:-}" ]]; then
            numpy_wheel=$(find "${NUMPY_PREFIX}" -name "numpy-*-${python_abi}-${python_abi}-*.whl" -print 2>/dev/null | head -1)
        fi

        if [[ -z "${numpy_wheel}" ]]; then
            log_warn "No NumPy ${python_abi} wheel found in artifact (NUMPY_PREFIX=${NUMPY_PREFIX:-<unset>}) — falling back to artifact PYTHONPATH"
            if ! python -c "import numpy; print('NumPy version:', numpy.__version__)"; then
                log_error "NumPy artifact is not importable from ${NUMPY_PREFIX:-<unset>}"
                return 1
            fi
            return 0
        fi

        log_info "Installing NumPy wheel from artifact: ${numpy_wheel}"
        python -m pip install --force-reinstall --no-deps "${numpy_wheel}"
    else
        # Python < 3.12: prefer a pre-built NumPy 1.20-1.23 wheel from the artifact tree
        local artifact_root
        artifact_root="$(dirname "${NUMPY_PREFIX:-/nonexistent/x}")"
        numpy_wheel=$(find "${artifact_root}" -path "*/wheels/numpy-1.2[0-3].*-${python_abi}-${python_abi}-*.whl" 2>/dev/null | sort -V | tail -1)
        if [[ -n "${numpy_wheel}" ]]; then
            log_info "Installing old NumPy wheel from artifact: ${numpy_wheel}"
            python -m pip install --force-reinstall --no-deps "${numpy_wheel}"
        else
            log_warn "No NumPy<1.24 ${python_abi} wheel in artifacts — falling back to PyPI numpy<1.24"
        fi

        # Drop the NumPy 2.x artifact site-packages from PYTHONPATH so the old
        # NumPy installed above (or from PyPI below) is the one imported
        if [[ -n "${NUMPY_PREFIX:-}" ]]; then
            log_info "Removing artifact site-packages from PYTHONPATH: ${numpy_artifact_site}"
            while [[ "${PYTHONPATH:-}" == "${numpy_artifact_site}" || "${PYTHONPATH:-}" == "${numpy_artifact_site}:"* ]]; do
                if [[ "${PYTHONPATH}" == "${numpy_artifact_site}" ]]; then
                    unset PYTHONPATH
                    break
                fi
                export PYTHONPATH="${PYTHONPATH#${numpy_artifact_site}:}"
            done
        fi

        # Fallback when no old-NumPy artifact wheel was found
        if [[ -z "${numpy_wheel}" ]]; then
            python -m pip install "numpy<1.24"
        fi
    fi

    python -c "import numpy; print('NumPy', numpy.__version__, 'import path:', numpy.__file__)"
}

# =============================================================================
# CALLBACK: pre_build — install Cython and NumPy before building
# =============================================================================
pre_build() {
    log_info "Installing Cython build dependency"
    python -m pip install "Cython>=0.28"
    install_numpy
}

# =============================================================================
# CALLBACK: post_clone — patch test files for Python 3.12+ NumPy compatibility
# =============================================================================
# Replace removed NumPy aliases:
#   np.object  -> np.object_   (removed in NumPy 1.24)
#   np.int     -> np.int_      (removed in NumPy 1.24)
#   np.in1d    -> np.isin      (removed in NumPy 2.0)
post_clone() {
    if needs_numpy2; then
        log_info "Patching test files for Python 3.12+ NumPy compatibility"
        find tests/unit_tests/ -name "*.py" -exec sed -i \
            -e 's/np\.object\([^_]\)/np.object_\1/g' \
            -e 's/np\.int\([^_0-9a-zA-Z]\)/np.int_\1/g' \
            -e 's/np\.in1d/np.isin/g' {} +
    fi
}

# =============================================================================
# CALLBACK: pre_test — install Cython and NumPy for isolated test venv
# =============================================================================
pre_test() {
    log_info "Installing Cython and pytest for test run"
    python -m pip install "Cython>=0.28" pytest
    install_numpy
}

# =============================================================================
# CALLBACK: custom_test_command — run cykhash unit tests
# =============================================================================
custom_test_command() {
    log_info "Running cykhash unit tests"
    python -m pytest tests/unit_tests/
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
