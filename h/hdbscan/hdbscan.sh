#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : hdbscan
# Version       : 0.8.33
# Source repo   : https://github.com/scikit-learn-contrib/hdbscan
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Rushikesh Sathe <Rushikesh.Sathe1@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="hdbscan"
PACKAGE_VERSION="${1:-0.8.33}"
PACKAGE_URL="https://github.com/scikit-learn-contrib/hdbscan"

# =============================================================================
# REQUIRED: Dependencies
# System packages needed for building hdbscan
# Note: gcc/g++, cmake, make are provided by the container
# OpenBLAS is provided by the container environment
# =============================================================================
RH_DEP_PKGS="git python3-devel python3-pip libjpeg-devel zlib-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# OPTIONAL: Artifact dependencies (pre-built wheels, auto-sourced by python.sh)
# Declared with :- so PowerCore's per-version BUILD_DEPS from build_info.json
# is never overwritten
# =============================================================================
BUILD_DEPS="${BUILD_DEPS:-numpy:v1.26.4 scipy:v1.15.2 scikit-learn:1.7.0 pandas:v2.2.3}"

# =============================================================================
# HELPER: install_numpy — install pre-built numpy wheel from artifact or fall back
# =============================================================================
install_numpy() {
    local python_abi numpy_dir numpy_wheel=""
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")
    numpy_dir="${NUMPY_WHEEL_DIR:-${NUMPY_PREFIX:+${NUMPY_PREFIX}/wheels}}"

    # Fallback for older env.sh scripts that didn't export *_WHEEL_DIR or *_PREFIX
    if [[ -z "${numpy_dir}" || ! -d "${numpy_dir}" ]]; then
        if declare -f artifact_dir >/dev/null 2>&1; then
            numpy_dir="$(artifact_dir numpy "${NUMPY_VERSION:-v1.26.4}")/wheels"
        fi
    fi

    if [[ -n "${numpy_dir}" && -d "${numpy_dir}" ]]; then
        numpy_wheel=$(find "${numpy_dir}" -iname "numpy-*-${python_abi}-${python_abi}-*.whl" 2>/dev/null | head -1)
    fi

    if [[ -n "${numpy_wheel}" ]]; then
        log_info "Installing numpy wheel from artifact: ${numpy_wheel}"
        python -m pip install --force-reinstall --no-deps "${numpy_wheel}"
    else
        log_warn "No numpy wheel for ${python_abi} found in '${numpy_dir:-<unset>}' — falling back to source build"
        python -m pip install --no-binary numpy --force-reinstall "numpy==${NUMPY_VERSION:-1.26.4}"
    fi
}

# =============================================================================
# HELPER: install_scipy — install pre-built scipy wheel from artifact or fall back
# =============================================================================
install_scipy() {
    local python_abi scipy_dir scipy_wheel=""
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")
    scipy_dir="${SCIPY_WHEEL_DIR:-${SCIPY_PREFIX:+${SCIPY_PREFIX}/wheels}}"

    # Fallback for older env.sh scripts that didn't export *_WHEEL_DIR or *_PREFIX
    if [[ -z "${scipy_dir}" || ! -d "${scipy_dir}" ]]; then
        if declare -f artifact_dir >/dev/null 2>&1; then
            scipy_dir="$(artifact_dir scipy "${SCIPY_VERSION:-v1.15.2}")/wheels"
        fi
    fi

    if [[ -n "${scipy_dir}" && -d "${scipy_dir}" ]]; then
        scipy_wheel=$(find "${scipy_dir}" -iname "scipy-*-${python_abi}-${python_abi}-*.whl" 2>/dev/null | head -1)
    fi

    if [[ -n "${scipy_wheel}" ]]; then
        log_info "Installing scipy wheel from artifact: ${scipy_wheel}"
        python -m pip install --force-reinstall --no-deps "${scipy_wheel}"
    else
        log_warn "No scipy wheel for ${python_abi} found in '${scipy_dir:-<unset>}' — falling back to source build"
        python -m pip install --no-binary scipy --force-reinstall "scipy==${SCIPY_VERSION:-1.15.2}"
    fi
}

# =============================================================================
# HELPER: install_scikit_learn — install pre-built scikit-learn wheel from artifact or fall back
# =============================================================================
install_scikit_learn() {
    local python_abi sklearn_dir sklearn_wheel=""
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")
    sklearn_dir="${SCIKIT_LEARN_WHEEL_DIR:-${SCIKIT_LEARN_PREFIX:+${SCIKIT_LEARN_PREFIX}/wheels}}"

    # Fallback for older env.sh scripts that didn't export *_WHEEL_DIR or *_PREFIX
    if [[ -z "${sklearn_dir}" || ! -d "${sklearn_dir}" ]]; then
        if declare -f artifact_dir >/dev/null 2>&1; then
            sklearn_dir="$(artifact_dir scikit-learn "${SCIKIT_LEARN_VERSION:-1.7.0}")/wheels"
        fi
    fi

    if [[ -n "${sklearn_dir}" && -d "${sklearn_dir}" ]]; then
        sklearn_wheel=$(find "${sklearn_dir}" -iname "scikit_learn-*-${python_abi}-${python_abi}-*.whl" 2>/dev/null | head -1)
    fi

    if [[ -n "${sklearn_wheel}" ]]; then
        log_info "Installing scikit-learn wheel from artifact: ${sklearn_wheel}"
        python -m pip install --force-reinstall --no-deps "${sklearn_wheel}"
    else
        log_warn "No scikit-learn wheel for ${python_abi} found in '${sklearn_dir:-<unset>}' — falling back to source build"
        python -m pip install --no-binary scikit-learn --force-reinstall "scikit-learn==${SCIKIT_LEARN_VERSION:-1.7.0}"
    fi
}

# =============================================================================
# HELPER: install_pandas — install pre-built pandas wheel from artifact or fall back
# =============================================================================
install_pandas() {
    local python_abi pandas_dir pandas_wheel=""
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")
    pandas_dir="${PANDAS_WHEEL_DIR:-${PANDAS_PREFIX:+${PANDAS_PREFIX}/wheels}}"

    # Fallback for older env.sh scripts that didn't export *_WHEEL_DIR or *_PREFIX
    if [[ -z "${pandas_dir}" || ! -d "${pandas_dir}" ]]; then
        if declare -f artifact_dir >/dev/null 2>&1; then
            pandas_dir="$(artifact_dir pandas "${PANDAS_VERSION:-v2.2.3}")/wheels"
        fi
    fi

    if [[ -n "${pandas_dir}" && -d "${pandas_dir}" ]]; then
        pandas_wheel=$(find "${pandas_dir}" -iname "pandas-*-${python_abi}-${python_abi}-*.whl" 2>/dev/null | head -1)
    fi

    if [[ -n "${pandas_wheel}" ]]; then
        log_info "Installing pandas wheel from artifact: ${pandas_wheel}"
        python -m pip install --force-reinstall --no-deps "${pandas_wheel}"
    else
        log_warn "No pandas wheel for ${python_abi} found in '${pandas_dir:-<unset>}' — falling back to source build"
        python -m pip install --no-binary pandas --force-reinstall "pandas==${PANDAS_VERSION:-2.2.3}"
    fi
}

# =============================================================================
# CALLBACK: pre_build — install artifact wheels and Cython for .pyx compilation
# Runs inside .venv-build. Artifact wheels are installed with --no-deps, so the
# pure-Python runtime deps of scikit-learn are installed explicitly.
# =============================================================================
pre_build() {
    log_info "Installing build dependencies (artifact wheels, cython)..."
    python -m pip install "${CYTHON_SPEC}" joblib threadpoolctl
    install_numpy
    install_scipy
    install_scikit_learn
    install_pandas
}

# =============================================================================
# CALLBACK: pre_test — mirror pre_build dependencies and install test dependencies
# .venv-test is separate from .venv-build; pandas' pure-Python deps are
# installed explicitly because the artifact wheel is installed with --no-deps.
# =============================================================================
pre_test() {
    log_info "Installing build backend, mirroring build dependencies and installing test dependencies..."
    python -m pip install --upgrade pip setuptools wheel
    python -m pip install "cython<4" joblib threadpoolctl python-dateutil pytz tzdata
    install_numpy
    install_scipy
    install_scikit_learn
    install_pandas
    python -m pip install "pytest>=7.0" networkx matplotlib
}

# =============================================================================
# CALLBACK: custom_test_command — run the installed wheel's tests from outside the source tree
# =============================================================================
custom_test_command() {
    log_info "Removing pytest plugins that crash during entrypoint loading"
    python -m pip uninstall -y pytest-cov pytest-xdist pytest-codspeed 2>/dev/null || true

    local repo_dir compat_dir wheel_file
    repo_dir="$(pwd)"
    compat_dir="$(mktemp -d)"

    # The template's pip install is skipped ("already installed") because the repo's
    # hdbscan.egg-info in the cwd satisfies it, leaving the test venv without hdbscan.
    # Force-install from outside the repo so cwd metadata is not seen and the compiled
    # .so extensions land in the test venv site-packages.
    wheel_file="$(ls "${OUTPUT_DIR}"/hdbscan-*.whl "${repo_dir}"/dist/wheelhouse/hdbscan-*.whl 2>/dev/null | head -1)"
    if [[ -n "${wheel_file}" ]]; then
        log_info "Force-installing hdbscan wheel into test venv: ${wheel_file}"
        (cd "${compat_dir}" && python -m pip install --force-reinstall --no-deps "${wheel_file}")
        (cd "${compat_dir}" && python -c "import hdbscan, hdbscan.dist_metrics; print('hdbscan imported from', hdbscan.__file__)")
    fi

    log_info "Running test suite from temp dir to prevent local hdbscan/ from shadowing installed wheel"

    if [[ -d "${repo_dir}/hdbscan/tests" ]]; then
        cp -r "${repo_dir}/hdbscan/tests" "${compat_dir}/tests"
    elif [[ -d "${repo_dir}/tests" ]]; then
        cp -r "${repo_dir}/tests" "${compat_dir}/tests"
    fi

    # release-0.8.40 tests import sklearn.utils._testing.assert_raises, removed in scikit-learn 1.7
    # (fixed upstream in 0.8.41); restore it with a pytest plugin instead of editing the tests
    cat > "${compat_dir}/sklearn_assert_raises_compat.py" <<'EOF'
import pytest
import sklearn.utils._testing as sklearn_testing

if not hasattr(sklearn_testing, "assert_raises"):
    def assert_raises(exc, *args, **kwargs):
        if not args:
            return pytest.raises(exc)
        with pytest.raises(exc):
            args[0](*args[1:], **kwargs)

    sklearn_testing.assert_raises = assert_raises
EOF
    (
        cd "${compat_dir}"
        PYTHONPATH="${compat_dir}${PYTHONPATH:+:${PYTHONPATH}}" python -m pytest \
            -p sklearn_assert_raises_compat \
            tests \
            -o "addopts=" \
            --disable-warnings
    )
}

# =============================================================================
# Source the Python template to execute the build workflow
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
