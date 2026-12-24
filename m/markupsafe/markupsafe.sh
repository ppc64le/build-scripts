#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : markupsafe
# Version       : 2.1.5
# Source repo   : https://github.com/pallets/markupsafe
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Pranith Rao <Pranith.Rao@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="markupsafe"
PACKAGE_VERSION="${1:-2.1.5}"
PACKAGE_URL="https://github.com/pallets/markupsafe"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="gcc gcc-c++ git python3 python3-devel.ppc64le"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""
PROVIDES_ARTIFACT="markupsafe"
LICENSE_SPDX="BSD-3-Clause"

# =============================================================================
# CALLBACK: post_clone
# Fix the pyproject.toml license field for versions that use legacy setuptools
# =============================================================================
post_clone() {
    # Fix invalid pyproject.toml license field (PORTING_RULE.md section A)
    # ONLY apply this for versions < 3 (using legacy setuptools < 70)
    local ms_major="${PACKAGE_VERSION%%.*}"
    if [[ "$ms_major" -lt 3 ]] 2>/dev/null && [[ -f "pyproject.toml" ]]; then
        log_info "Applying license table formatting patch for legacy setuptools..."
        sed -i 's/^license = "BSD-3-Clause"$/license = {text = "BSD-3-Clause"}/' "pyproject.toml"
    fi
}

# =============================================================================
# HELPER: install_pyproject_dependencies
# Install the build-system requirements from pyproject.toml (used by pre_build
# and pre_test)
# =============================================================================
install_pyproject_dependencies() {
    if [[ -f "pyproject.toml" ]]; then
        log_info "Extracting build-system requirements from pyproject.toml..."
        python -m pip install tomli
        python -m pip install setuptools wheel
        python -c "
import tomli
import subprocess
import sys
with open('pyproject.toml', 'rb') as f:
    requires = tomli.load(f).get('build-system', {}).get('requires', [])
    if requires:
        subprocess.run([sys.executable, '-m', 'pip', 'install'] + requires, check=True)
" || log_warn "Failed to install some build requirements"
    else
        log_warn "pyproject.toml not found, using fallback dependencies for older versions"
        python -m pip install setuptools wheel
    fi
}

# =============================================================================
# CALLBACK: pre_build
# Install the build requirements before the wheel is built
# =============================================================================
pre_build() {
    log_info "Running pre_build hook -- installing requirements"
    install_pyproject_dependencies
}

# =============================================================================
# CALLBACK: post_build
# Package the repaired wheel as the markupsafe artifact (consumed by TensorFlow)
# =============================================================================
post_build() {
    log_info "Packaging markupsafe artifact..."

    local ARTIFACT_DIR python_version wheel_file
    ARTIFACT_DIR="$(artifact_dir "markupsafe" "${PACKAGE_VERSION}")"
    python_version=$(python -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")

    # Wheel file name case differs between versions (MarkupSafe-* vs markupsafe-*)
    wheel_file=$(find "${OUTPUT_DIR:-/tmp}" -maxdepth 1 -iname 'markupsafe-*.whl' 2>/dev/null | head -1)
    if [[ -z "${wheel_file}" ]]; then
        wheel_file=$(find dist -maxdepth 2 -iname 'markupsafe-*.whl' 2>/dev/null | head -1)
    fi
    if [[ -z "${wheel_file}" ]]; then
        log_warn "No markupsafe wheel found — artifact will not be created"
        return 0
    fi

    log_info "Packaging markupsafe artifact to ${ARTIFACT_DIR} for Python ${python_version}..."
    mkdir -p "${ARTIFACT_DIR}/wheels"
    cp "${wheel_file}" "${ARTIFACT_DIR}/wheels/"

    local site_packages="${ARTIFACT_DIR}/lib/python${python_version}/site-packages"
    mkdir -p "${site_packages}"
    python -m pip install --target="${site_packages}" --no-deps "${wheel_file}"

    if [[ -f "LICENSE.rst" ]]; then
        cp LICENSE.rst "${ARTIFACT_DIR}/LICENSE"
    elif [[ -f "LICENSE.txt" ]]; then
        cp LICENSE.txt "${ARTIFACT_DIR}/LICENSE"
    elif [[ -f "LICENSE" ]]; then
        cp LICENSE "${ARTIFACT_DIR}/LICENSE"
    fi

    cat > "${ARTIFACT_DIR}/env.sh" << 'EOF'
# markupsafe environment
export MARKUPSAFE_PREFIX="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
_markupsafe_python_version="$(python -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')" 2>/dev/null || python3 -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")"
export PYTHONPATH="${MARKUPSAFE_PREFIX}/lib/python${_markupsafe_python_version}/site-packages:${PYTHONPATH:-}"
unset _markupsafe_python_version
EOF

    generate_artifact_manifest "${ARTIFACT_DIR}" \
        "markupsafe" "${PACKAGE_VERSION}" \
        "${PACKAGE_URL}" "${LICENSE_SPDX}"

    log_info "markupsafe artifact created at ${ARTIFACT_DIR} for Python ${python_version}"
}

# =============================================================================
# CALLBACK: pre_test
# Install the build requirements into the test environment
# =============================================================================
pre_test() {
    log_info "Running pre_test hook -- installing requirements for testing"
    install_pyproject_dependencies
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
