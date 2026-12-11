#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : sentencepiece
# Version       : v0.2.2
# Source repo   : https://github.com/google/sentencepiece
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <sai.kiran.nukala@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="sentencepiece"
PACKAGE_VERSION="${1:-v0.2.2}"
PACKAGE_URL="https://github.com/google/sentencepiece"

# =============================================================================
# Artifact Declaration
# =============================================================================
PROVIDES_ARTIFACT="sentencepiece"
BUILD_DEPS=${BUILD_DEPS:-"numpy:v2.2.5"}
BUILD_WHEEL="true"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git cmake make zlib-devel openssl-devel bzip2-devel libffi-devel python3 python3-devel python3-pip pkg-config gcc-toolset-13-libatomic-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# Build Configuration
# =============================================================================
LICENSE_SPDX="Apache-2.0"

# >=0.2.2 declares "license = \"Apache-2.0\"" (PEP 639) in python/pyproject.toml,
# which the template's default setuptools<70 rejects; PEP 639 needs setuptools>=77
pkg_ver=(${PACKAGE_VERSION#v})
pkg_ver=(${pkg_ver//./ })
if [[ ${pkg_ver[0]} -gt 0 ]] || [[ ${pkg_ver[1]} -gt 2 ]] || [[ ${pkg_ver[1]} -eq 2 && ${pkg_ver[2]} -ge 2 ]]; then
    SETUPTOOLS_VERSION=">=77"
fi

# =============================================================================
# CALLBACK: custom_install — build the C++ core with cmake, then the Python bindings wheel
# =============================================================================
# custom_install runs under "if !", so set -e is inactive: the whole body is one
# && chain so any failure becomes the function's exit status (no return needed)
custom_install() {
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}")"

    if [[ -f "${ARTIFACT_DIR}/env.sh" ]]; then
        log_info "Artifact already exists at ${ARTIFACT_DIR}"
    else
        log_info "Building sentencepiece C++ library" &&
        mkdir -p build &&
        # SPM_ENABLE_TCMALLOC=OFF: avoid gperftools dependency
        # SPM_USE_BUILTIN_PROTOBUF=ON: use bundled protobuf
        cmake -S . -B build \
            -DCMAKE_INSTALL_PREFIX="${ARTIFACT_DIR}" \
            -DCMAKE_BUILD_TYPE=Release \
            -DSPM_BUILD_TEST=OFF \
            -DSPM_ENABLE_TCMALLOC=OFF \
            -DSPM_USE_BUILTIN_PROTOBUF=ON &&
        cmake --build build -j"$(nproc)" &&
        cmake --install build &&
        mkdir -p "${ARTIFACT_DIR}" &&
        _generate_env_sh "${ARTIFACT_DIR}" "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}" &&
        cat >> "${ARTIFACT_DIR}/env.sh" << EOF &&

export CMAKE_PREFIX_PATH="${ARTIFACT_DIR}:\${CMAKE_PREFIX_PATH:-}"
EOF
        generate_artifact_manifest "${ARTIFACT_DIR}" \
            "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}" \
            "${PACKAGE_URL}" "${LICENSE_SPDX}" &&
        log_info "sentencepiece installed to ${ARTIFACT_DIR}"
    fi &&
    export PATH="${ARTIFACT_DIR}/bin:${PATH}" &&
    export LD_LIBRARY_PATH="${ARTIFACT_DIR}/lib:${LD_LIBRARY_PATH:-}" &&
    export PKG_CONFIG_PATH="${ARTIFACT_DIR}/lib/pkgconfig:${PKG_CONFIG_PATH:-}" &&
    # Always build the wheel (even when the C++ artifact is cached) so dist/ is populated
    # pybind11 is required by python/setup.py and --no-build-isolation skips build deps
    log_info "Installing pybind11 for the Python bindings build" &&
    python -m pip install pybind11 &&
    log_info "Building and installing the Python bindings wheel" &&
    python -m pip wheel ./python --no-build-isolation --no-deps -w dist/ &&
    python -m pip install dist/sentencepiece-*.whl
}

# =============================================================================
# CALLBACK: custom_test_command — run upstream tests from python/ against the wheel already installed by the template
# =============================================================================
# Subshell keeps the template's cwd at the repo root, so the later wheel build still finds .venv-build
custom_test_command() (
    cd python
    # Do not "pip install ." here: it recompiles abseil + sentencepiece (1800s container timeouts)
    log_info "Installing test dependencies (protobuf is needed by the >=0.2.2 tests)"
    python -m pip install protobuf
    # numpy comes from the BUILD_DEPS artifact; building it from source on ppc64le exceeds the container timeout
    log_info "Verifying numpy artifact is importable"
    python -c "import numpy; print('NumPy artifact:', numpy.__version__, numpy.__file__)" \
        || log_warn "numpy not importable; numpy tests will be skipped"
    log_info "Running upstream sentencepiece tests"
    python -m pytest --import-mode=importlib -o "addopts=" --disable-warnings -v test
)

# =============================================================================
# CALLBACK: pre_wheel — enter python/, where setup.py lives, before the template builds the wheel
# =============================================================================
pre_wheel() {
    cd python
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
