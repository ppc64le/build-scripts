#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : gradio
# Version       : gradio@6.9.0
# Source repo   : https://github.com/gradio-app/gradio
# Tested on     : UBI:9.6
# Language      : Python, Svelte, TypeScript
# Script License: Apache License, Version 2 or later
# Maintainer    : Rushikesh Sathe <Rushikesh.Sathe1@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="gradio"
PACKAGE_VERSION="${1:-gradio@6.9.0}"
PACKAGE_URL="https://github.com/gradio-app/gradio"

# The git tag is "gradio@<version>" but the PyPI version is just "<version>"
PYPI_VERSION="${PYPI_VERSION:-${PACKAGE_VERSION#gradio@}}"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ make zlib-devel libpng-devel freetype-devel libjpeg-turbo-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""
NOARCH="true"

# Artifact dependencies (auto-sourced by python.sh; preserves PowerCore per-version BUILD_DEPS)
BUILD_DEPS="${BUILD_DEPS:-numpy:v2.2.5 pandas:v2.2.3 pillow:12.3.0 markupsafe:2.1.5}"

# =============================================================================
# HELPER: install_numpy — install pre-built NumPy wheel from artifact or fall back
# =============================================================================
install_numpy() {
    local python_abi numpy_dir numpy_wheel=""
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")
    numpy_dir="${NUMPY_WHEEL_DIR:-${NUMPY_PREFIX:+${NUMPY_PREFIX}/wheels}}"

    if [[ -n "${numpy_dir}" && -d "${numpy_dir}" ]]; then
        numpy_wheel=$(find "${numpy_dir}" -iname "numpy-*-${python_abi}-${python_abi}-*.whl" 2>/dev/null | head -1)
    fi

    if [[ -n "${numpy_wheel}" ]]; then
        log_info "Installing NumPy wheel from artifact: ${numpy_wheel}"
        python -m pip install --force-reinstall --no-deps "${numpy_wheel}"
    else
        log_warn "No NumPy wheel for ${python_abi} found in '${numpy_dir:-<unset>}' — falling back to source build"
        python -m pip install --no-binary numpy --force-reinstall "numpy==${NUMPY_VERSION:-2.2.5}"
    fi
}

# =============================================================================
# HELPER: install_pandas — install pre-built pandas wheel from artifact or fall back
# =============================================================================
install_pandas() {
    local python_abi pandas_dir pandas_wheel=""
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")
    pandas_dir="${PANDAS_WHEEL_DIR:-${PANDAS_PREFIX:+${PANDAS_PREFIX}/wheels}}"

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
# HELPER: install_pillow — install pre-built Pillow wheel from artifact or fall back
# =============================================================================
install_pillow() {
    local python_abi pillow_dir pillow_wheel=""
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")
    pillow_dir="${PILLOW_WHEEL_DIR:-${PILLOW_PREFIX:+${PILLOW_PREFIX}/wheels}}"

    if [[ -n "${pillow_dir}" && -d "${pillow_dir}" ]]; then
        pillow_wheel=$(find "${pillow_dir}" -iname "pillow-*-${python_abi}-${python_abi}-*.whl" 2>/dev/null | head -1)
    fi

    if [[ -n "${pillow_wheel}" ]]; then
        log_info "Installing Pillow wheel from artifact: ${pillow_wheel}"
        python -m pip install --force-reinstall --no-deps "${pillow_wheel}"
    else
        log_warn "No Pillow wheel for ${python_abi} found in '${pillow_dir:-<unset>}' — falling back to source build"
        python -m pip install --no-binary pillow --force-reinstall "pillow==${PILLOW_VERSION:-12.3.0}"
    fi
}

# =============================================================================
# HELPER: install_markupsafe — install pre-built MarkupSafe wheel from artifact or fall back
# =============================================================================
install_markupsafe() {
    local python_abi markupsafe_dir markupsafe_wheel=""
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")
    markupsafe_dir="${MARKUPSAFE_WHEEL_DIR:-${MARKUPSAFE_PREFIX:+${MARKUPSAFE_PREFIX}/wheels}}"

    if [[ -n "${markupsafe_dir}" && -d "${markupsafe_dir}" ]]; then
        markupsafe_wheel=$(find "${markupsafe_dir}" -iname "markupsafe-*-${python_abi}-${python_abi}-*.whl" 2>/dev/null | head -1)
    fi

    if [[ -n "${markupsafe_wheel}" ]]; then
        log_info "Installing MarkupSafe wheel from artifact: ${markupsafe_wheel}"
        python -m pip install --force-reinstall --no-deps "${markupsafe_wheel}"
    else
        log_warn "No MarkupSafe wheel for ${python_abi} found in '${markupsafe_dir:-<unset>}' — falling back to source build"
        python -m pip install --no-binary markupsafe --force-reinstall "markupsafe==${MARKUPSAFE_VERSION:-2.1.5}"
    fi
}

# =============================================================================
# CALLBACK: pre_test — install pre-built artifact wheels into .venv-test before
#   gradio is installed from PyPI (NOARCH mode has no build venv, so there is
#   no pre_build; installing there would run in the bare system shell)
# =============================================================================
pre_test() {
    log_info "Installing artifact wheel dependencies into test venv"
    install_numpy
    install_pandas
    install_pillow
    install_markupsafe
}

# =============================================================================
# CALLBACK: custom_test_command — run the gradio JS unit tests (vitest) from the
#   cloned tag; browser tests are skipped (unsupported on ppc64le).
#   Commands are chained with && because bash -e is ignored inside this callback.
# =============================================================================
custom_test_command() {
    log_info "Running gradio unit tests"
    # The global npm prefix is not writable, so install pnpm into a local prefix.
    # Pin it to the repo's "packageManager" version: a different pnpm tries to
    # switch to @pnpm/exe, which has no linux-ppc64 binary.
    if ! command -v pnpm >/dev/null 2>&1; then
        local pnpm_prefix="${PWD}/.npm-global" pnpm_version
        pnpm_version=$(sed -n 's/.*"packageManager"[[:space:]]*:[[:space:]]*"pnpm@\([0-9][0-9.]*\).*/\1/p' package.json | head -1)
        npm install -g --prefix "${pnpm_prefix}" "pnpm@${pnpm_version:-latest}" || return 1
        export PATH="${pnpm_prefix}/bin:${PATH}"
    fi
    export NODE_OPTIONS="--max-old-space-size=8192"
    pnpm install \
        && pnpm --filter @gradio/theme generate \
        && pnpm test:run
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
