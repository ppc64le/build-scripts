#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : shapely
# Version       : 2.0.6
# Source repo   : https://github.com/shapely/shapely
# Tested on     : UBI:9.6
# Language      : Python, C, Cython
# Script License: Apache License, Version 2 or later
# Maintainer    : Chandan.Abhyankar@ibm.com
# -----------------------------------------------------------------------------

# Get script directory for template sourcing
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="shapely"
PACKAGE_VERSION="${1:-2.0.6}"
PACKAGE_URL="https://github.com/shapely/shapely"

# =============================================================================
# Artifact dependencies — GEOS and numpy come from prebuilt artifacts.
# python.sh sources these before the venvs are created, so numpy is importable
# in .venv-build through the PYTHONPATH exported by the numpy env.sh.
# =============================================================================
NUMPY_ARTIFACT_VERSION="${NUMPY_ARTIFACT_VERSION:-v2.2.5}"
BUILD_DEPS="geos:3.12.1 numpy:${NUMPY_ARTIFACT_VERSION}"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc-c++ gcc-gfortran cmake make python3-devel python3-pip openblas-devel openblas"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# CALLBACK: post_clone — read setuptools requirement from pyproject.toml
# =============================================================================
post_clone() {
    log_info "Reading setuptools version requirement from pyproject.toml"
    if [[ -f "pyproject.toml" ]]; then
        setuptools_req="$(grep -o '"setuptools[^"]*"' pyproject.toml | head -1 | tr -d '"')"
        if [[ -n "$setuptools_req" ]]; then
            SETUPTOOLS_VERSION="${setuptools_req#setuptools}"
            SETUPTOOLS_VERSION="${SETUPTOOLS_VERSION//[[:space:]]/}"
            log_info "Using SETUPTOOLS_VERSION='${SETUPTOOLS_VERSION}' from pyproject.toml"
        else
            log_info "No setuptools pin found in pyproject.toml — using template default"
        fi
    else
        SETUPTOOLS_VERSION="<82"
        log_info "No pyproject.toml found — falling back to SETUPTOOLS_VERSION='${SETUPTOOLS_VERSION}'"
    fi
}

# Helper: install [build-system].requires from pyproject.toml (Cython and its
# version bounds) so versions follow whatever each shapely release declares.
# Skipped: setuptools (handled via SETUPTOOLS_VERSION in the template) and
# numpy / oldest-supported-numpy (provided by the numpy artifact).
install_pyproject_build_requires() {
    if [[ -f "pyproject.toml" ]]; then
        # Hooks run inside 'if ! hook', where bash ignores -e, so every step below
        # records its exit status in rc instead of relying on -e.
        local rc=0 req_file
        python -m pip install tomli packaging || rc=$?

        req_file="$(mktemp)"
        python - "${req_file}" <<'PY' || rc=$?
import sys

import tomli
from packaging.requirements import Requirement

SKIP = {"setuptools", "numpy", "oldest-supported-numpy"}

with open("pyproject.toml", "rb") as f:
    requires = tomli.load(f).get("build-system", {}).get("requires", [])

with open(sys.argv[1], "w", encoding="utf-8") as out:
    for req in requires:
        r = Requirement(req)
        if r.name.lower().replace("_", "-") in SKIP:
            continue
        if r.marker is not None and not r.marker.evaluate():
            continue
        print(req, file=out)
PY

        if [[ ${rc} -ne 0 ]]; then
            log_error "Failed to install tomli/packaging or parse build-system requirements from pyproject.toml"
        elif [[ -s "${req_file}" ]]; then
            log_info "Installing build-system requirements from pyproject.toml:"
            cat "${req_file}"
            python -m pip install -r "${req_file}" || rc=$?
        else
            log_info "No additional build-system requirements in pyproject.toml"
        fi
        rm -f "${req_file}"
        [[ ${rc} -eq 0 ]]
    else
        log_warn "pyproject.toml not found — no build-system requirements to install"
    fi
}

# =============================================================================
# CALLBACK: pre_build — point setup.py at GEOS and install Cython from pyproject.toml
# =============================================================================
pre_build() {
    log_info "Configuring shapely build environment..."

    # Hooks run inside 'if ! hook', where bash ignores -e, so each failure path
    # below ends the function with a failing command rather than relying on -e.
    if [[ -z "${GEOS_PREFIX:-}" ]]; then
        log_error "GEOS_PREFIX is not set — the geos artifact was not sourced"
        log_error "Expected build order: geos -> shapely:${PACKAGE_VERSION}"
        false
    else
        # The GEOS artifact env.sh only adds bin/ to PATH when bin/ is populated
        # at the time env.sh is generated, so geos-config can be missed. Without
        # it, setup.py drops every include dir (./src and numpy), which shows up
        # as 'c_api.h' / 'numpy/ndarraytypes.h' not found.
        if [[ -x "${GEOS_PREFIX}/bin/geos-config" ]]; then
            export GEOS_CONFIG="${GEOS_PREFIX}/bin/geos-config"
            log_info "Using GEOS_CONFIG=${GEOS_CONFIG}"
        else
            export GEOS_INCLUDE_PATH="${GEOS_PREFIX}/include"
            export GEOS_LIBRARY_PATH="${GEOS_PREFIX}/lib"
            log_warn "geos-config not found in GEOS artifact — using GEOS_INCLUDE_PATH=${GEOS_INCLUDE_PATH} GEOS_LIBRARY_PATH=${GEOS_LIBRARY_PATH}"
        fi

        log_info "Verifying numpy from artifact is importable in the build venv"
        python -c "import numpy; print('NumPy', numpy.__version__, numpy.__file__)" \
            && install_pyproject_build_requires
    fi
}

# =============================================================================
# CALLBACK: pre_test — install artifact numpy wheel (tests run with python -I,
# which ignores PYTHONPATH) and mirror pre_build dependencies
# =============================================================================
pre_test() {
    # The build leaves shapely.egg-info in the source tree. 'python -m pip' puts
    # the CWD on sys.path, so pip treats shapely as already installed and silently
    # skips the repaired wheel, leaving the test venv without the package.
    rm -rf shapely.egg-info

    log_info "Installing build backend deps for test venv..."
    python -m pip install --upgrade pip setuptools wheel

    local python_abi numpy_wheel
    python_abi="$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")"
    numpy_wheel="$(find "${NUMPY_PREFIX:-/nonexistent}/wheels" -name "numpy-*-${python_abi}-${python_abi}-*.whl" 2>/dev/null | head -1)"
    if [[ -z "${numpy_wheel}" ]]; then
        log_error "No NumPy ${python_abi} wheel found in artifact (NUMPY_PREFIX=${NUMPY_PREFIX:-<unset>})"
        log_error "Expected build order: openblas -> numpy:${NUMPY_ARTIFACT_VERSION} -> shapely:${PACKAGE_VERSION}"
        false
    else
        log_info "Installing NumPy wheel from artifact into test venv: ${numpy_wheel}"
        python -m pip install --force-reinstall --no-deps "${numpy_wheel}" \
            && install_pyproject_build_requires
    fi
}

# =============================================================================
# CALLBACK: custom_test_command — run tests from the installed package via --pyargs
# =============================================================================
custom_test_command() {
    log_info "Running shapely tests..."
    # python -I (isolated mode) ignores the CWD and PYTHONPATH so the source-tree
    # shapely/ directory cannot shadow the installed wheel's compiled .so files.
    # --import-mode=importlib ensures test files are also loaded from site-packages.
    # PYTHONPATH is also unset: the numpy artifact env.sh leaves it as '<path>:'
    # (trailing empty entry = CWD). -I protects only this process; subprocesses
    # spawned by tests (test_pickle_persistence) inherit it and would import the
    # source tree from /workspace/shapely instead of the installed wheel.
    env -u PYTHONPATH python -I -m pytest --pyargs shapely.tests \
        --import-mode=importlib \
        -o "addopts=" \
        --disable-warnings \
        -v
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
