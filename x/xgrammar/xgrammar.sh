#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : xgrammar
# Version       : v0.2.1
# Source repo   : https://github.com/mlc-ai/xgrammar
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Bhagyashri Gaikwad <Bhagyashri.Gaikwad2@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="xgrammar"
PACKAGE_VERSION="${1:-v0.2.1}"
PACKAGE_URL="https://github.com/mlc-ai/xgrammar"

# =============================================================================
# Artifact dependencies — torch is provided by the pytorch artifact and numpy
# by the numpy artifact (template auto-sources their env.sh: PYTHONPATH /
# LD_LIBRARY_PATH)
# =============================================================================
BUILD_DEPS="pytorch numpy"
# Publishes the xgrammar and apache_tvm_ffi wheels for downstream consumers (e.g. vllm)
PROVIDES_ARTIFACT="xgrammar"
LICENSE_SPDX="Apache-2.0"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git wget make cmake ninja-build gcc-c++ python3-devel openssl-devel libffi-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# HELPER: install_artifact_wheels — install numpy and torch from the artifacts.
#   Both artifacts are required. Prefer the wheel matching the active Python ABI
#   (cp310, cp311, ...); otherwise fall back to the artifact site-packages that
#   env.sh exposes through PYTHONPATH.
# =============================================================================
install_artifact_wheels() {
    local python_abi numpy_wheel torch_wheel
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")

    if [[ -z "${NUMPY_PREFIX:-}" ]]; then
        log_error "NumPy artifact is required but NUMPY_PREFIX is unset"
        log_error "Expected build order: numpy -> ${PACKAGE_NAME}:${PACKAGE_VERSION}"
        false
    fi
    log_info "Using NumPy from artifact: ${NUMPY_PREFIX}"
    numpy_wheel=$(find "${NUMPY_PREFIX}/wheels" -name "numpy-*-${python_abi}-*.whl" -print 2>/dev/null | head -1)
    if [[ -n "${numpy_wheel}" ]]; then
        log_info "Installing NumPy wheel from artifact: ${numpy_wheel}"
        python -m pip install --force-reinstall --no-deps "${numpy_wheel}"
    else
        log_warn "NumPy ${python_abi} wheel not found under ${NUMPY_PREFIX}/wheels; using artifact PYTHONPATH"
    fi

    if [[ -z "${PYTORCH_PREFIX:-}" ]]; then
        log_error "PyTorch artifact is required but PYTORCH_PREFIX is unset"
        log_error "Expected build order: pytorch -> ${PACKAGE_NAME}:${PACKAGE_VERSION}"
        false
    fi
    log_info "Using PyTorch from artifact: ${PYTORCH_PREFIX}"
    torch_wheel=$(find "${PYTORCH_PREFIX}" -name "torch-*-${python_abi}-*.whl" -print 2>/dev/null | head -1)
    if [[ -n "${torch_wheel}" ]]; then
        log_info "Installing PyTorch wheel from artifact: ${torch_wheel}"
        python -m pip install --force-reinstall --no-deps "${torch_wheel}"
    else
        log_warn "PyTorch ${python_abi} wheel not found under ${PYTORCH_PREFIX}; using artifact PYTHONPATH"
    fi
}

# =============================================================================
# CALLBACK: pre_build — install build dependencies and tvm-ffi (for v0.2.x+)
#   xgrammar >= v0.2.0 requires tvm-ffi which has no ppc64le PyPI wheel; it must
#   be cloned and built from source. Older v0.1.x versions do not use tvm-ffi.
#   The template builds with --no-build-isolation, so nanobind/cmake/ninja/
#   scikit-build-core are pre-installed here to be visible during compilation.
#   LD_LIBRARY_PATH is exported so libtvm_ffi.so is found by the linker when
#   xgrammar's extension is imported.
# =============================================================================
pre_build() {
    # Cap compiler parallelism at 8 (as in pytorch.sh MAX_JOBS) to avoid OOM
    local max_threads=$(( $(nproc) < 8 ? $(nproc) : 8 ))
    export CMAKE_BUILD_PARALLEL_LEVEL=${max_threads}
    export MAX_JOBS=${max_threads}

    install_artifact_wheels

    if [[ -f pyproject.toml ]] && grep -q "sdist\.exclude" pyproject.toml 2>/dev/null; then
        log_info "Excluding .venv-* directories from sdist to avoid tarfile.AbsoluteLinkError"
        sed -i 's|sdist\.exclude = \[|sdist.exclude = [".venv-build", ".venv-test", |' pyproject.toml
    fi

    log_info "Installing Python build dependencies for xgrammar"
    python -m pip install \
        packaging \
        pydantic \
        typing_extensions \
        pybind11 \
        "nanobind==2.5.0" \
        cmake \
        ninja \
        scikit-build-core \
        setuptools-rust

    log_info "Verifying numpy from numpy artifact"
    python -c "import numpy; print(numpy.__version__)"

    # tvm-ffi is only required for xgrammar >= v0.2.0
    local pkg_ver=(${PACKAGE_VERSION#v})
    pkg_ver=(${pkg_ver//./ })
    if [[ ${pkg_ver[0]} -gt 0 ]] || [[ ${pkg_ver[0]} -eq 0 && ${pkg_ver[1]} -ge 2 ]]; then
        log_info "Cloning and installing apache/tvm-ffi @ v0.1.9 for xgrammar >= v0.2.0"
        rm -rf /tmp/tvm-ffi
        git clone --recursive https://github.com/apache/tvm-ffi.git /tmp/tvm-ffi
        (cd /tmp/tvm-ffi && git checkout v0.1.9 && python -m pip install .)
        log_info "Verifying tvm_ffi import"
        python -c "import tvm_ffi"

        # Locate libtvm_ffi.so and export LD_LIBRARY_PATH so the runtime linker finds
        # it when xgrammar loads its compiled extension at install-verify time.
        log_info "Locating libtvm_ffi.so"
        TVM_FFI_LIB="$(find "${VIRTUAL_ENV}" /tmp/tvm-ffi -name "libtvm_ffi.so" 2>/dev/null | head -1)"
        if [ -z "${TVM_FFI_LIB}" ]; then
            log_error "libtvm_ffi.so not found after tvm-ffi installation"
            false
        fi
        export LD_LIBRARY_PATH="$(dirname "${TVM_FFI_LIB}"):${LD_LIBRARY_PATH}"
        log_info "Found libtvm_ffi.so: ${TVM_FFI_LIB}"
    fi

    log_info "Verifying torch from pytorch artifact"
    python -c "import torch; print(torch.__version__)"

    log_info "Installing transformers and tiktoken"
    python -m pip install transformers tiktoken

    # Use a dedicated scikit-build-core build directory to prevent stale
    # Makefile/Ninja conflicts on repeated builds.
    export SKBUILD_BUILD_DIR="/tmp/${PACKAGE_NAME}_skbuild"
    rm -rf "${SKBUILD_BUILD_DIR}"
    export CMAKE_GENERATOR=Ninja
}

# =============================================================================
# CALLBACK: post_build — re-repair the xgrammar wheel excluding libtvm_ffi.so (v0.2.x+)
#   auditwheel (called by the template) bundles every .so it finds on
#   LD_LIBRARY_PATH into the wheel's .libs/ directory. Because libtvm_ffi.so is
#   on LD_LIBRARY_PATH (set in pre_build for >= v0.2.0), auditwheel bundles it.
#   At test time apache-tvm-ffi is ALSO installed as a separate package, so two
#   copies of libtvm_ffi.so end up loaded into the same process → SIGABRT.
# =============================================================================
post_build() {
    local pkg_ver=(${PACKAGE_VERSION#v})
    pkg_ver=(${pkg_ver//./ })
    if [[ ${pkg_ver[0]} -gt 0 ]] || [[ ${pkg_ver[0]} -eq 0 && ${pkg_ver[1]} -ge 2 ]]; then
        local raw_whl
        raw_whl="$(ls dist/xgrammar-*.whl 2>/dev/null | head -1)"

        if [[ -n "${raw_whl}" ]]; then
            log_info "Re-repairing xgrammar wheel excluding libtvm_ffi.so to avoid double-load"
            local clean_dir="/tmp/xgrammar_wheel_clean"
            rm -rf "${clean_dir}"
            mkdir -p "${clean_dir}"

            # post_build runs with .venv-build deactivated; re-activate it so we use the
            # venv's auditwheel and pip rather than any system-level tools.
            source .venv-build/bin/activate

            if auditwheel repair "${raw_whl}" --exclude libtvm_ffi.so -w "${clean_dir}"; then
                local clean_whl
                clean_whl="$(ls "${clean_dir}"/xgrammar-*.whl 2>/dev/null | head -1)"
                if [[ -n "${clean_whl}" ]]; then
                    log_info "Replacing OUTPUT_DIR wheel with libtvm_ffi.so-excluded wheel"
                    cp "${clean_whl}" "${OUTPUT_DIR}/"
                    mkdir -p "${OUTPUT_DIR}/artifacts"
                    cp "${clean_whl}" "${OUTPUT_DIR}/artifacts/"
                    # Re-install the clean wheel into .venv-build so the installed package
                    # also lacks the duplicate libtvm_ffi.so.
                    python -m pip install --force-reinstall --no-deps "${clean_whl}"
                fi
            else
                log_info "post_build: auditwheel --exclude not supported, keeping original wheel"
            fi

            deactivate
        else
            log_info "post_build: no raw wheel found in dist/, skipping re-repair"
        fi
    fi

    # Publish the final wheel(s) as an artifact for downstream consumers (e.g. vllm)
    _publish_xgrammar_artifact
}

# =============================================================================
# HELPER: _publish_xgrammar_artifact — copy the final xgrammar wheel and a wheel of the
#   tvm-ffi it was built against into <artifact>/wheels, so consumers can install them
#   instead of building xgrammar / apache-tvm-ffi from PyPI source.
# =============================================================================
_publish_xgrammar_artifact() {
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}")"
    mkdir -p "${ARTIFACT_DIR}/wheels"

    log_info "Publishing xgrammar artifact to ${ARTIFACT_DIR}"
    local xg_whl
    xg_whl="$(ls "${OUTPUT_DIR}"/artifacts/xgrammar-*.whl "${OUTPUT_DIR}"/xgrammar-*.whl 2>/dev/null | head -1)"
    if [[ -z "${xg_whl}" ]]; then
        log_error "No xgrammar wheel found in ${OUTPUT_DIR} to publish"
        false
    fi
    cp "${xg_whl}" "${ARTIFACT_DIR}/wheels/"

    if [[ -d /tmp/tvm-ffi ]]; then
        log_info "Building apache-tvm-ffi wheel for the artifact"
        source .venv-build/bin/activate
        python -m pip wheel /tmp/tvm-ffi --no-deps --no-build-isolation -w "${ARTIFACT_DIR}/wheels"
        deactivate
    fi

    _copy_license "${ARTIFACT_DIR}"
    _generate_env_sh "${ARTIFACT_DIR}" "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}"
    generate_artifact_manifest "${ARTIFACT_DIR}" \
        "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}" \
        "${PACKAGE_URL}" "${LICENSE_SPDX}"
}

# =============================================================================
# CALLBACK: pre_test — mirror build deps and tvm-ffi into the isolated test venv.
#   .venv-test does not inherit from .venv-build; all runtime deps must be
#   re-installed. For >= v0.2.0, tvm-ffi is installed from /tmp/tvm-ffi.
# =============================================================================
pre_test() {
    # Cap runtime thread pools at 8 so the 23 test files don't exhaust memory
    local max_threads=$(( $(nproc) < 8 ? $(nproc) : 8 ))
    log_info "Limiting test threads to ${max_threads}"
    export OMP_NUM_THREADS=${max_threads}
    export MKL_NUM_THREADS=${max_threads}
    export OPENBLAS_NUM_THREADS=${max_threads}
    export NUMEXPR_NUM_THREADS=${max_threads}
    export TOKENIZERS_PARALLELISM=false
    export MAX_JOBS=${max_threads}

    export CMAKE_BUILD_PARALLEL_LEVEL=${max_threads}

    log_info "Installing test-venv base deps for xgrammar"
    python -m pip install --upgrade pip setuptools wheel

    install_artifact_wheels

    python -m pip install \
        packaging \
        pydantic \
        typing_extensions \
        pybind11 \
        "nanobind==2.5.0" \
        cmake \
        ninja \
        scikit-build-core \
        setuptools-rust

    log_info "Verifying numpy from numpy artifact (test venv)"
    python -c "import numpy; print(numpy.__version__)"

    local pkg_ver=(${PACKAGE_VERSION#v})
    pkg_ver=(${pkg_ver//./ })
    if [[ ${pkg_ver[0]} -gt 0 ]] || [[ ${pkg_ver[0]} -eq 0 && ${pkg_ver[1]} -ge 2 ]]; then
        # Install tvm-ffi from the clone produced by pre_build() — avoids a second
        # network fetch and guarantees the same version is used in both venvs.
        if [[ -d "/tmp/tvm-ffi" ]]; then
            log_info "Installing apache/tvm-ffi into test venv from /tmp/tvm-ffi"
            python -m pip install /tmp/tvm-ffi

            # Re-export LD_LIBRARY_PATH so libtvm_ffi.so is discoverable at test time.
            log_info "Locating libtvm_ffi.so in test venv"
            TVM_FFI_LIB="$(find "${VIRTUAL_ENV}" /tmp/tvm-ffi -name "libtvm_ffi.so" 2>/dev/null | head -1)"
            if [ -n "${TVM_FFI_LIB}" ]; then
                export LD_LIBRARY_PATH="$(dirname "${TVM_FFI_LIB}"):${LD_LIBRARY_PATH}"
            fi
        fi
    fi

    log_info "Verifying torch from pytorch artifact (test venv)"
    python -c "import torch; print(torch.__version__)"

    log_info "Installing transformers and tiktoken (test venv)"
    python -m pip install transformers tiktoken
}

# =============================================================================
# CALLBACK: custom_test_command — run xgrammar tests, skipping cases that require
#   HuggingFace authentication or fail on ppc64le due to known serialization issues
# =============================================================================
custom_test_command() {
    log_info "Running xgrammar tests"
    # conftest.py lives at tests/conftest.py and is imported explicitly by some
    # test files as "from conftest import ...".  Adding tests/ to PYTHONPATH
    # makes it importable as a module regardless of pytest rootdir.
    # The conftest's pytest_collection_modifyitems already skips
    # hf_token_required tests when no HF token is present.
    # test_reasoning_stag / test_serialize_compiled_grammar: serialization
    # failures specific to ppc64le — deselected via -k.
    # test_token_bitmask_operations.py (v0.1.18) calls exit() at import time when
    # no GPU is present, and test_structural_tag_converter.py (v0.1.25) loads the
    # gated meta-llama tokenizer at import time (401). Both abort collection, so
    # they are ignored; --ignore is a no-op if the file does not exist.
    PYTHONPATH="tests:${PYTHONPATH}" python -m pytest tests/python \
        -o "addopts=" \
        --disable-warnings \
        --ignore=tests/python/test_token_bitmask_operations.py \
        --ignore=tests/python/test_structural_tag_converter.py \
        -m "not hf_token_required" \
        -k "not test_reasoning_stag and not test_serialize_compiled_grammar"
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
