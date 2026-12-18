#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : text
# Version       : v0.16.2
# Source repo   : https://github.com/pytorch/text
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2.0 or later
# Maintainer    : Sanket-Kumbhar <Sanket.Kumbhar@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="text"
PACKAGE_VERSION="${1:-v0.16.2}"
PACKAGE_URL="https://github.com/pytorch/text"

# =============================================================================
# Artifact dependencies (torch has no ppc64le wheel on PyPI)
# =============================================================================
# The PyTorch artifact wheel links against libprotobuf, abseil-cpp and OpenBLAS
# (libprotobuf.so.26.1.0, libabsl_*.so.2401.0.0, libopenblas.so.0), which are not
# bundled in the wheel. They must be sourced too so their lib dirs are on
# LD_LIBRARY_PATH when `import torch` runs. Versions match p/pytorch/build_info.json.
BUILD_DEPS=${BUILD_DEPS:-"numpy:v1.26.4 openblas:v0.3.29 libprotobuf:v26.1 abseil-cpp:20240116.2 pytorch:v2.6.0"}

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ make cmake wget openssl-devel python3-devel bzip2-devel libffi-devel zlib-devel meson ninja-build gcc-gfortran openblas-devel libjpeg-devel libtiff-devel freetype-devel libomp-devel zip unzip sqlite-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# HELPER: install pure-Python runtime dependencies of the PyTorch artifact
# =============================================================================
install_artifact_runtime_deps() {
    log_info "Installing pure-Python runtime dependencies of the PyTorch artifact"
    python -m pip install \
        "typing-extensions>=4.10.0" \
        filelock \
        "sympy==1.13.1" \
        networkx \
        jinja2 \
        fsspec
}

# =============================================================================
# HELPER: install PyTorch from artifact
# =============================================================================
install_pytorch() {
    local python_abi pytorch_wheel=""
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")

    log_info "Looking for PyTorch artifact wheel matching Python ABI ${python_abi}"
    if [[ -n "${PYTORCH_PREFIX:-}" ]]; then
        pytorch_wheel=$(find "${PYTORCH_PREFIX}" -name "torch-*-${python_abi}-${python_abi}-*.whl" -print 2>/dev/null | head -1)
    fi

    if [[ -z "${pytorch_wheel}" ]]; then
        log_warn "No PyTorch ${python_abi} wheel found in artifact (PYTORCH_PREFIX=${PYTORCH_PREFIX:-<unset>}) — configuring artifact paths"
        # pytorch env.sh already put the artifact site-packages on PYTHONPATH
        log_info "Verifying PyTorch is importable from the sourced artifact environment"
        if ! python -c "import torch; print('PyTorch version:', torch.__version__)"; then
            log_error "PyTorch artifact is not importable from ${PYTORCH_PREFIX:-<unset>}"
        fi
    else
        log_info "Installing PyTorch wheel from artifact: ${pytorch_wheel}"
        python -m pip install --force-reinstall --no-deps "${pytorch_wheel}"

        if [[ -n "${PYTHONPATH:-}" ]]; then
            local py_ver pytorch_artifact_site pp
            py_ver=$(python -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")
            pytorch_artifact_site="${PYTORCH_PREFIX}/lib/python${py_ver}/site-packages"
            log_info "Removing artifact site-packages from PYTHONPATH after wheel install: ${pytorch_artifact_site}"
            pp=":${PYTHONPATH}:"
            while [[ "${pp}" == *":${pytorch_artifact_site}:"* ]]; do pp="${pp//:${pytorch_artifact_site}:/:}"; done
            while [[ "${pp}" == *"::"* ]]; do pp="${pp//::/:}"; done
            pp="${pp#:}"; pp="${pp%:}"
            [[ -n "${pp}" ]] && export PYTHONPATH="${pp}" || unset PYTHONPATH
        fi
        python -c "import torch; print('PyTorch import path:', torch.__file__)"
    fi
}


# =============================================================================
# HELPER: install NumPy from the numpy artifact
# =============================================================================
install_numpy_artifact() {
    local python_abi numpy_wheel
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")

    if [[ -z "${NUMPY_PREFIX:-}" || ! -d "${NUMPY_PREFIX}" ]]; then
        log_error "NumPy artifact is required but NUMPY_PREFIX is invalid: ${NUMPY_PREFIX:-<unset>}"
        log_error "Expected build order: numpy -> torchtext:${PACKAGE_VERSION}"
        return 1
    fi
    log_info "Using NumPy from artifact: ${NUMPY_PREFIX}"

    numpy_wheel=$(find "${NUMPY_PREFIX}/wheels" -name "numpy-*-${python_abi}-${python_abi}-*.whl" -print 2>/dev/null | head -1)
    if [[ -n "${numpy_wheel}" ]]; then
        log_info "Installing NumPy wheel from artifact: ${numpy_wheel}"
        python -m pip install --force-reinstall --no-deps "${numpy_wheel}"

        if [[ -n "${PYTHONPATH:-}" ]]; then
            local py_ver numpy_artifact_site pp
            py_ver=$(python -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")
            numpy_artifact_site="${NUMPY_PREFIX}/lib/python${py_ver}/site-packages"
            log_info "Removing artifact site-packages from PYTHONPATH after wheel install: ${numpy_artifact_site}"
            pp=":${PYTHONPATH}:"
            while [[ "${pp}" == *":${numpy_artifact_site}:"* ]]; do pp="${pp//:${numpy_artifact_site}:/:}"; done
            while [[ "${pp}" == *"::"* ]]; do pp="${pp//::/:}"; done
            pp="${pp#:}"; pp="${pp%:}"
            [[ -n "${pp}" ]] && export PYTHONPATH="${pp}" || unset PYTHONPATH
        fi
    else
        log_warn "NumPy ${python_abi} wheel not found under ${NUMPY_PREFIX}/wheels; using artifact PYTHONPATH"
    fi
    python -c "import numpy; print('NumPy version:', numpy.__version__, numpy.__file__)" || return 1
}

# =============================================================================
# CALLBACK: pre_build — install PyTorch and build dependencies
# =============================================================================
pre_build() {
    log_info "Installing build dependencies"

    # Install PyTorch from artifact
    install_numpy_artifact
    install_artifact_runtime_deps
    install_pytorch

    # Install torchdata (required dependency)
    python -m pip install "torchdata==0.7.1"

    # Install spacy and blis with generic architecture
    export BLIS_ARCH=generic
    python -m pip install blis spacy

}

# =============================================================================
# CALLBACK: custom_install — build wheel directly from the source tree
# =============================================================================
custom_install() {
    # The template's default `python -m build --no-isolation` goes sdist -> wheel.
    # torchtext's sdist is incomplete: it omits tools/, CMakeLists.txt, third_party/
    # and the C++ sources, so setup.py fails with
    # "ModuleNotFoundError: No module named 'tools'". Building with --wheel uses the
    # full source tree and skips the sdist. The template packages dist/*.whl afterwards.

    # setup.py appends "+<git sha>" to version.txt unless BUILD_VERSION is set;
    # the template's wheel version validation rejects that local identifier.
    export BUILD_VERSION="${PACKAGE_VERSION#v}"

    log_info "Building wheel directly from source tree (skipping incomplete sdist)"
    python -m build --no-isolation --wheel
}

# =============================================================================
# CALLBACK: pre_test — mirror build dependencies and install test requirements
# =============================================================================
pre_test() {
    log_info "Installing test dependencies"

    # Install build backend
    python -m pip install --upgrade pip wheel

    # Mirror build dependencies
    install_artifact_runtime_deps
    install_numpy_artifact
    install_pytorch
    python -m pip install "torchdata==0.7.1"

    export BLIS_ARCH=generic
    python -m pip install blis spacy

    # Install test-specific dependencies
    python -m pip install pytest regex nltk sacremoses parameterized portalocker expecttest pytest-timeout

    python -m spacy download en_core_web_sm

}

# =============================================================================
# CALLBACK: custom_test_command — run tests with deselects
# =============================================================================
custom_test_command() {

    log_info "Restoring pytest>=7 (undoing pytest-pythonpath downgrade)"
    python -m pip uninstall -y pytest-pythonpath
    python -m pip install "pytest>=7.0"

    log_info "Running torchtext tests with deselects"

    # torchtext development stopped after v0.18 (Apr 2024), before PyTorch 2.6 changed the
    # torch.load default to weights_only=True. About 17 save/load tests call torch.load(path)
    # on whole torchtext objects (tokenizers, vocab, vectors, ...) and fail with
    # "UnpicklingError: Weights only load failed". This torch 2.6 variable restores the old
    # default for calls that don't pass weights_only. The files loaded are the ones the
    # tests just wrote themselves.
    export TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD=1


    python -I -m pytest --import-mode=importlib -o "addopts=" \
        --ignore-glob="test/torchtext_unittest/datasets/*" \
        test/torchtext_unittest \
        -k "not test_with_asset and not test_download_glove_vectors and not test_vectors_get_vecs and not test_download_charngram_vectors" \
        --disable-warnings
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"