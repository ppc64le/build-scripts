#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : numba
# Version       : 0.62.0
# Source repo   : https://github.com/numba/numba
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : IBM
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="numba"
PACKAGE_VERSION="${1:-0.62.0}"
# The upstream git tag for dev builds is "0.62.0dev0" (no dot before "dev")
PACKAGE_VERSION="${PACKAGE_VERSION/.dev/dev}"
PACKAGE_URL="https://github.com/numba/numba"

# =============================================================================
# Artifact dependencies (consumer only, no PROVIDES_ARTIFACT)
# Each numba release pins one llvmlite minor series and a numpy range
# (min/max_llvmlite_version, max_numpy_run_version in setup.py). llvmlite
# statically links LLVM, so the llvm artifact is not needed.
# Keep in sync with build_info.json.
# =============================================================================
pkg_ver=(${PACKAGE_VERSION#v})
pkg_ver=(${pkg_ver//./ })
NUMBA_SUPPORTED="true"
if [[ ${pkg_ver[1]} -eq 67 ]]; then
    LLVMLITE_ARTIFACT_VERSION="v0.49.0"
    NUMPY_ARTIFACT_VERSION="${NUMPY_ARTIFACT_VERSION:-v2.4.6}"
elif [[ ${pkg_ver[1]} -eq 66 ]]; then
    LLVMLITE_ARTIFACT_VERSION="v0.48.0"
    NUMPY_ARTIFACT_VERSION="${NUMPY_ARTIFACT_VERSION:-v2.4.6}"
elif [[ ${pkg_ver[1]} -eq 65 ]]; then
    LLVMLITE_ARTIFACT_VERSION="v0.47.0"
    NUMPY_ARTIFACT_VERSION="${NUMPY_ARTIFACT_VERSION:-v2.4.6}"
elif [[ ${pkg_ver[1]} -eq 64 ]]; then
    LLVMLITE_ARTIFACT_VERSION="v0.46.0"
    NUMPY_ARTIFACT_VERSION="${NUMPY_ARTIFACT_VERSION:-v2.4.6}"
elif [[ ${pkg_ver[1]} -eq 63 ]]; then
    LLVMLITE_ARTIFACT_VERSION="v0.46.0"
    NUMPY_ARTIFACT_VERSION="${NUMPY_ARTIFACT_VERSION:-v2.3.5}"
elif [[ ${pkg_ver[1]} -eq 62 && "${PACKAGE_VERSION}" != *dev* ]]; then
    LLVMLITE_ARTIFACT_VERSION="v0.45.0"
    NUMPY_ARTIFACT_VERSION="${NUMPY_ARTIFACT_VERSION:-v2.2.5}"
elif [[ ${pkg_ver[1]} -eq 62 || ${pkg_ver[1]} -eq 61 ]]; then
    # 0.61.0 requires numpy <2.2; 0.61.1 and later allow numpy <2.3
    LLVMLITE_ARTIFACT_VERSION="v0.44.0"
    if [[ "${PACKAGE_VERSION#v}" == "0.61.0" ]]; then
        NUMPY_ARTIFACT_VERSION="${NUMPY_ARTIFACT_VERSION:-v2.1.3}"
    else
        NUMPY_ARTIFACT_VERSION="${NUMPY_ARTIFACT_VERSION:-v2.2.5}"
    fi
elif [[ ${pkg_ver[1]} -eq 60 ]]; then
    LLVMLITE_ARTIFACT_VERSION="v0.43.0"
    NUMPY_ARTIFACT_VERSION="${NUMPY_ARTIFACT_VERSION:-v2.0.2}"
elif [[ ${pkg_ver[1]} -eq 59 ]]; then
    LLVMLITE_ARTIFACT_VERSION="v0.42.0"
    NUMPY_ARTIFACT_VERSION="${NUMPY_ARTIFACT_VERSION:-v1.26.4}"
elif [[ ${pkg_ver[0]} -eq 0 && ${pkg_ver[1]} -gt 67 ]]; then
    # Unmapped newer series: derive the pins from the release's own setup.py.
    # min_llvmlite_version is e.g. "0.49.0dev0" -> llvmlite v0.49.0, and
    # max_numpy_run_version is an exclusive bound e.g. "2.6" -> newest numpy 2.5.x.
    # The derived artifacts must already be built; otherwise artifact sourcing fails.
    _setup_py="$(curl -fsSL --retry 3 --max-time 30 \
        "https://raw.githubusercontent.com/numba/numba/${PACKAGE_VERSION#v}/setup.py" 2>/dev/null || true)"
    _min_llvmlite="$(sed -n 's/^min_llvmlite_version *= *"\([0-9]*\.[0-9]*\.[0-9]*\).*/\1/p' <<< "${_setup_py}" | head -1)"
    _max_numpy="$(sed -n 's/^max_numpy_run_version *= *"\([0-9]*\)\.\([0-9]*\)".*/\1.\2/p' <<< "${_setup_py}" | head -1)"
    if [[ -n "${_min_llvmlite}" && -n "${_max_numpy}" ]]; then
        _np_major="${_max_numpy%%.*}"
        _np_minor=$(( ${_max_numpy#*.} - 1 ))
        _np_latest="$(git ls-remote --tags https://github.com/numpy/numpy "refs/tags/v${_np_major}.${_np_minor}.*" 2>/dev/null \
            | grep -oE "refs/tags/v${_np_major}\.${_np_minor}\.[0-9]+$" | sed 's|refs/tags/||' | sort -V | tail -1)"
        if [[ -n "${_np_latest}" ]]; then
            LLVMLITE_ARTIFACT_VERSION="v${_min_llvmlite}"
            NUMPY_ARTIFACT_VERSION="${NUMPY_ARTIFACT_VERSION:-${_np_latest}}"
            echo "[INFO] numba ${PACKAGE_VERSION}: derived llvmlite:${LLVMLITE_ARTIFACT_VERSION} numpy:${NUMPY_ARTIFACT_VERSION} from setup.py"
        else
            NUMBA_SUPPORTED="false"
        fi
    else
        NUMBA_SUPPORTED="false"
    fi
    unset _setup_py _min_llvmlite _max_numpy _np_major _np_minor _np_latest
else
    NUMBA_SUPPORTED="false"
fi
# Always derive deps from the numba version: a BUILD_DEPS injected from the
# build_info.json default would not satisfy older numba pins.
if [[ "${NUMBA_SUPPORTED}" == "true" ]]; then
    BUILD_DEPS="llvmlite:${LLVMLITE_ARTIFACT_VERSION} numpy:${NUMPY_ARTIFACT_VERSION}"
fi

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ python3-devel python3-pip"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# Helper: install llvmlite and numpy from the sourced artifacts so pip never
# tries to build them from source. The artifact wheels/ dirs hold one wheel per
# Python version, so select the wheel matching the active interpreter's ABI.
_install_numba_deps() {
    local python_abi numpy_wheel llvmlite_wheel
    python_abi="$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")"
    numpy_wheel="$(find "${NUMPY_PREFIX}/wheels" -name "numpy-*-${python_abi}-${python_abi}-*.whl" -print | head -1)"
    llvmlite_wheel="$(find "${LLVMLITE_PREFIX}/wheels" -name "llvmlite-*-${python_abi}-${python_abi}-*.whl" -print | head -1)"

    if [[ -z "${llvmlite_wheel}" ]]; then
        log_error "No ${python_abi} llvmlite wheel found in ${LLVMLITE_PREFIX}/wheels"
        false
    elif [[ -z "${numpy_wheel}" ]]; then
        log_error "No ${python_abi} numpy wheel found in ${NUMPY_PREFIX}/wheels"
        false
    else
        log_info "Installing llvmlite wheel from artifact: ${llvmlite_wheel}" && \
        python -m pip install "${llvmlite_wheel}" && \
        log_info "Installing numpy wheel from artifact: ${numpy_wheel}" && \
        python -m pip install "${numpy_wheel}"
    fi
}

# =============================================================================
# CALLBACK: pre_clone — reject numba versions without a validated llvmlite/numpy mapping
# =============================================================================
pre_clone() {
    if [[ "${NUMBA_SUPPORTED}" != "true" ]]; then
        log_error "numba ${PACKAGE_VERSION} has no llvmlite/numpy mapping and none could be derived from setup.py; mapped: 0.59.x - 0.67.x"
        false
    fi
}

# =============================================================================
# CALLBACK: pre_build — install llvmlite artifact wheel and numpy into the build venv
# =============================================================================
pre_build() {
    _install_numba_deps
}

# =============================================================================
# CALLBACK: pre_test — mirror artifact deps into .venv-test (not inherited from .venv-build)
# =============================================================================
pre_test() {
    log_info "Installing setuptools and wheel into the test venv"
    python -m pip install --upgrade pip setuptools wheel
    _install_numba_deps
}

# =============================================================================
# CALLBACK: custom_test_command — install built wheel, then submodule import check and JIT smoke test
# =============================================================================
# The template's "already installed" check runs from the source tree, where the
# build leaves numba.egg-info (and requirements.txt adds an editable install of the
# uncompiled tree), so the built wheel is never actually installed in .venv-test.
# Install it explicitly from /tmp, where the source tree is not visible to pip.
custom_test_command() {

    local wheel
    wheel="$(ls "${OUTPUT_DIR:-.}"/numba-*.whl dist/wheelhouse/numba-*.whl 2>/dev/null | head -1)"
    if [[ -z "${wheel}" ]]; then
        log_error "Built numba wheel not found"
        false
    else
        wheel="$(realpath "${wheel}")"
        log_info "Installing built wheel into test venv: ${wheel}"
        (cd /tmp && python -m pip install --force-reinstall --no-deps "${wheel}") && \
        log_info "Running numba submodule import check" && \
        (cd /tmp && python -c "
import numba
import numba.core.annotations
import numba.core.datamodel
import numba.core.rewrites
import numba.core.runtime
import numba.core.typing
import numba.core.unsafe
import numba.experimental.jitclass
import numba.np.ufunc
import numba.pycc
import numba.scripts
import numba.testing
import numba.tests
import numba.tests.npyufunc
print('All numba submodule imports passed!')
") && \
        log_info "Running numba JIT smoke test" && \
        (cd /tmp && python -c "
import numba
print(f'Numba version: {numba.__version__}')
from numba import jit
import numpy as np

@jit(nopython=True)
def test_sum(a, b):
    return a + b

assert test_sum(1, 2) == 3

@jit(nopython=True)
def test_array(arr):
    total = 0.0
    for i in range(arr.shape[0]):
        total += arr[i]
    return total

assert test_array(np.array([1.0, 2.0, 3.0, 4.0, 5.0])) == 15.0
print('Basic numba JIT tests passed!')
")
    fi
}

# =============================================================================
# Execute the build
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"

