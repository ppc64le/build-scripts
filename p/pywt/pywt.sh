#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : pywt
# Version       : v1.8.0
# Source repo   : https://github.com/PyWavelets/pywt
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Vinod K <Vinod.K1@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="pywt"
PACKAGE_VERSION="${1:-v1.8.0}"
PACKAGE_URL="https://github.com/PyWavelets/pywt"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git zlib-devel openssl-devel bzip2-devel libffi-devel libjpeg-turbo-devel python3-devel python3-pip"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# Artifact dependencies — numpy comes from the prebuilt artifact. python.sh
# sources it before the venvs are created, so numpy is importable in .venv-build
# through the PYTHONPATH exported by the numpy env.sh. .venv-test installs the
# artifact's numpy wheel instead, because the tests run under 'python -I'.
# v2.3.x: pywt v1.9.0 requires numpy>=2.3.2 on Python 3.14, and numpy 2.4
# deprecates numpy.testing.assert_warns, which pywt's tests use (pytest.ini
# turns warnings into errors).
# =============================================================================
NUMPY_ARTIFACT_VERSION="${NUMPY_ARTIFACT_VERSION:-v2.3.5}"
BUILD_DEPS="numpy:${NUMPY_ARTIFACT_VERSION}"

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
        # No pyproject.toml — fall back to a safe upper bound
        SETUPTOOLS_VERSION="<82"
        log_info "No pyproject.toml found — falling back to SETUPTOOLS_VERSION='${SETUPTOOLS_VERSION}'"
    fi
}

# =============================================================================
# CALLBACK: pre_build — meson-python build deps (numpy comes from the BUILD_DEPS artifact)
# =============================================================================
pre_build() {
    # Hooks run inside 'if ! hook', where bash ignores -e, so the steps are
    # chained with && to fail the hook when numpy is missing or an install fails.
    log_info "Verifying numpy from artifact is importable in the build venv..."
    python -c "import numpy; print('NumPy', numpy.__version__, numpy.__file__)" \
        && log_info "Installing meson-python build deps for pywt ${PACKAGE_VERSION}..." \
        && python -m pip install meson ninja meson-python "cython>=3.0"
}

# =============================================================================
# CALLBACK: pre_test — install artifact numpy wheel (tests run with python -I,
# which ignores PYTHONPATH) and mirror pre_build dependencies
# =============================================================================
pre_test() {
    log_info "Installing build backend and mirrored build deps into test venv..."
    python -m pip install --upgrade pip setuptools wheel
    python -m pip install meson ninja meson-python "cython>=3.0"

    # Hooks run inside 'if ! hook', where bash ignores -e, so the failure path
    # below ends the function with a failing command rather than relying on -e.
    local python_abi numpy_wheel
    python_abi="$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")"
    numpy_wheel="$(find "${NUMPY_PREFIX:-/nonexistent}/wheels" -name "numpy-*-${python_abi}-${python_abi}-*.whl" 2>/dev/null | head -1)"
    if [[ -z "${numpy_wheel}" ]]; then
        log_error "No NumPy ${python_abi} wheel found in artifact (NUMPY_PREFIX=${NUMPY_PREFIX:-<unset>})"
        log_error "Expected build order: openblas -> numpy:${NUMPY_ARTIFACT_VERSION} -> pywt:${PACKAGE_VERSION}"
        false
    else
        log_info "Installing NumPy wheel from artifact into test venv: ${numpy_wheel}"
        python -m pip install --force-reinstall --no-deps "${numpy_wheel}" \
            && log_info "Installing test dependencies..." \
            && python -m pip install "pytest<9" matplotlib pillow
        # pytest<9 above: pywt uses itertools.product in @pytest.mark.parametrize
        # which became a hard collection error in pytest 9
    fi
}

# =============================================================================
# CALLBACK: custom_test_command — run pytest against the installed pywt package
# =============================================================================
custom_test_command() {
    log_info "Running pytest against installed pywt package..."
    python -m pip uninstall -y pytest-cov pytest-xdist 2>/dev/null
    # CWD is inside the clone root so 'pywt/' source dir would shadow the installed
    # wheel on sys.path. -I isolates Python from the CWD/source tree (and PYTHONPATH),
    # so the installed wheel's compiled .so extensions are used. PYTHONPATH is also
    # unset so subprocesses spawned by tests do not import the artifact or source tree.
    # Pass the absolute path to the installed tests directory so pytest never touches
    # the source tree. pywt/tests has no __init__.py so --pyargs pywt.tests does not work.
    env -u PYTHONPATH python -I -m pytest "$(python -c 'import site; print(site.getsitepackages()[0])')/pywt/tests" \
        --import-mode=importlib \
        -o "addopts=" \
        --disable-warnings
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
