#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : nodejs-wheel
# Version       : v22.20.0
# Source repo   : https://github.com/njzjz/nodejs-wheel
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <sai.kiran.nukala@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="nodejs-wheel"
PACKAGE_VERSION="${1:-v22.20.0}"
PACKAGE_URL="https://github.com/njzjz/nodejs-wheel"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="gcc gcc-c++ git make python3-pip"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# NOTE: NOARCH must NOT be set. PyPI has no ppc64le wheel for
# nodejs-wheel-binaries (only x86_64/aarch64/macOS/Windows + sdist), so a PyPI
# install on ppc64le compiles the unpatched sdist with `make -j<all CPUs>` and
# gets cc1plus OOM-killed. Like the v1 script, build once from the git clone.

# =============================================================================
# CALLBACK: post_clone — limit node/V8 build parallelism
# CMakeLists.txt hardcodes `make -j${N}` (N = all CPUs) for the node build, which
# gets cc1plus OOM-killed on V8 sources. Other scripts cap parallelism with
# MAKEFLAGS / CMAKE_BUILD_PARALLEL_LEVEL (max 4 jobs), but a command-line -j
# overrides MAKEFLAGS, so the cap must be patched into CMakeLists.txt itself.
# =============================================================================
post_clone() {
    local _nproc jobs
    _nproc=$(nproc 2>/dev/null || echo 4)
    jobs=$(( _nproc > 4 ? 4 : _nproc ))
    log_info "Limiting node build to make -j${jobs} (host reports ${_nproc} cores)"
    sed -i "s/make -j\${N}/make -j${jobs}/" CMakeLists.txt
    grep -n "make -j" CMakeLists.txt

    # CMakeLists.txt is now modified; avoid a dirty/dev version from setuptools_scm
    export SETUPTOOLS_SCM_PRETEND_VERSION="${PACKAGE_VERSION#v}"
}

# =============================================================================
# CALLBACK: pre_build — template builds with --no-isolation, so the build backend
# (scikit-build-core, requires setuptools>=70) must be installed in the venv
# =============================================================================
pre_build() {
    log_info "Installing build backend and packaging dependencies"
    python -m pip install --upgrade pip "setuptools>=70" wheel
    python -m pip install "scikit-build-core>=0.3.0" setuptools_scm cmake ninja pathspec
}

# =============================================================================
# CALLBACK: custom_test_command — the template's default `python -m pytest` run
# cannot be used for this package:
#   1. It puts the repo root on sys.path, so `import nodejs_wheel` resolves to the
#      ./nodejs_wheel source dir (no bundled node binary) instead of the installed
#      wheel, and collection fails with FileNotFoundError. (`python -I -m pytest`,
#      as used by other scripts, fixes this.)
#   2. Even with -I, pytest exits with code 5 ("no tests ran"): tests/test_api.py
#      has no test_* functions, it runs node/npm/npx/corepack --version and asserts
#      the return codes at module level. The template treats a non-zero exit from
#      this callback as a test failure.
# So run the file directly. `python tests/test_api.py` puts only tests/ on
# sys.path, so the wheel installed in .venv-test is imported.
# =============================================================================
custom_test_command() {
    log_info "Running tests via tests/test_api.py"
    python tests/test_api.py
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
