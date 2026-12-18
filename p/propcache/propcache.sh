#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : propcache
# Version       : v0.5.2
# Source repo   : https://github.com/aio-libs/propcache
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <sai.kiran.nukala@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="propcache"
PACKAGE_VERSION="${1:-v0.5.2}"
PACKAGE_URL="https://github.com/aio-libs/propcache"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
# libffi-devel is required by propcache's Linux wheel build configuration.
RH_DEP_PKGS="gcc-toolset-13 git libffi-devel python3 python3-devel python3-pip"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

post_clone() {
    log_info "Reading setuptools version from pyproject.toml"
    setuptools_req="$(grep -o '"setuptools[^"]*"' pyproject.toml | head -1 | tr -d '"')"
    SETUPTOOLS_VERSION="${setuptools_req#setuptools}"
    SETUPTOOLS_VERSION="${SETUPTOOLS_VERSION//[[:space:]]/}"
}

pre_build() {
    log_info "Installing propcache build dependencies..."

    # propcache uses an in-tree PEP 517 backend. With --no-isolation, the
    # backend bootstrap deps and pinned Cython must exist in the build venv.
    python -m pip install "expandvars" "tomli; python_version < '3.11'" -r requirements/cython.txt
}

pre_test() {
    log_info "Installing propcache test dependencies..."

    # requirements/test.txt chains to requirements/cython.txt upstream, but the
    # explicit install keeps the build prerequisites obvious for this script.
    python -m pip install "expandvars" "tomli; python_version < '3.11'" -r requirements/cython.txt
    python -m pip install -r requirements/test.txt
}


# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
