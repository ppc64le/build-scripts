#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : stepflow-orchestrator
# Version       : stepflow-0.13.0
# Source repo   : https://github.com/stepflow-ai/stepflow
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <sai.kiran.nukala@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="stepflow-orchestrator"
PACKAGE_VERSION="${1:-stepflow-0.13.0}"
PACKAGE_URL="https://github.com/stepflow-ai/stepflow"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git python3-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# CALLBACK: post_clone — navigate to Python SDK package directory
# =============================================================================
post_clone() {
    log_info "Changing into sdks/python/stepflow-orchestrator subdirectory"
    cd sdks/python/stepflow-orchestrator
}

# =============================================================================
# CALLBACK: pre_build — install hatchling build backend
# =============================================================================
pre_build() {
    log_info "Installing build dependencies"
    python -m pip install hatchling
}

# =============================================================================
# CALLBACK: custom_install — build the wheel only (skip sdist)
# `python -m build` builds an sdist first and then the wheel from it. The sdist
# includes .venv-build (created inside this package directory), whose bin/python3
# is an absolute symlink, so extraction fails with tarfile.AbsoluteLinkError.
# --no-isolation: use .venv-build so the hatchling from pre_build is used.
# =============================================================================
custom_install() {
    log_info "Building wheel (skipping sdist to avoid AbsoluteLinkError from .venv-build)"
    python -m build --no-isolation --wheel
}

# =============================================================================
# CALLBACK: pre_test — install build backend dependencies in test venv
# =============================================================================
pre_test() {
    log_info "Installing build backend dependencies into test venv"
    python -m pip install --upgrade pip setuptools wheel hatchling
}

# =============================================================================
# CALLBACK: custom_test_command — no upstream pytest suite; verify package import
# The upstream package ships no installable test suite in sdks/python/stepflow-orchestrator.
# A smoke-test is used to confirm successful installation and basic API availability.
# =============================================================================
custom_test_command() {
    log_info "Skipping full test suite (no upstream pytest suite in package subdirectory)"
    log_info "Verifying package installation and imports"

    log_info "Test 1: Package installation"
    python -m pip show stepflow-orchestrator

    log_info "Test 2: Version check"
    python -c "from importlib.metadata import version; print('Version:', version('stepflow-orchestrator'))"

    log_info "Test 3: Import verification"
    python -c "import stepflow_orchestrator; print('Import successful'); print('Location:', stepflow_orchestrator.__file__)"

    log_info "Test 4: Available exports and classes"
    python -c "from stepflow_orchestrator import StepflowOrchestrator, OrchestratorConfig; config = OrchestratorConfig(port=8080); print('Classes verified successfully')"
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"

