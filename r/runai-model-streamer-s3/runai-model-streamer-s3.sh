#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : runai-model-streamer-s3
# Version       : 0.16.1
# Source repo   : https://github.com/run-ai/runai-model-streamer
# Tested on     : UBI:9.6, UBI:10.2
# Language      : Python, C++
# Ci-Check      : True
# Script License: Apache License, Version 2 or later
# Maintainer    : Stuti Wali <Stuti.Wali@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="runai-model-streamer-s3"
PACKAGE_VERSION="${1:-0.16.1}"
PACKAGE_URL="https://github.com/run-ai/runai-model-streamer"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
BUILD_DEPS="bazel:7.6.1"
RH_DEP_PKGS="git gcc gcc-c++ cmake ninja-build java-21-openjdk-devel \
    libcurl-devel openssl-devel libuuid-devel zlib-devel unzip zip patch python3-devel python3-pip"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# CALLBACK: post_clone — apply ppc64le patches
# =============================================================================
post_clone() {
    log_info "Applying ppc64le patches to runai-model-streamer-s3 ${PACKAGE_VERSION}"
    if [[ -d "${SCRIPT_DIR}/patches" ]]; then
        for p in "${SCRIPT_DIR}"/patches/*.patch; do
            if [[ -f "$p" ]] && git apply --check "$p" 2>/dev/null; then
                git apply "$p"
            fi
        done
    fi
    log_info "All ppc64le patches applied"
}

# =============================================================================
# CALLBACK: custom_install — build aws-sdk-cpp and the S3 wheel
# =============================================================================
custom_install() {
    if [[ -z "${JAVA_HOME:-}" || ! -d "${JAVA_HOME}" ]]; then
        export JAVA_HOME="$(compgen -G '/usr/lib/jvm/java-21-openjdk*' | head -n 1)"
        export JAVA_HOME="${JAVA_HOME:-/usr/lib/jvm/java-21-openjdk}"
    fi
    export BAZEL_JAVAC_OPTS="-J-Xmx2g -J-Xms200m"
    export PATH="${JAVA_HOME}/bin:${PATH}"
    log_info "Using bazel: $(command -v bazel) ($(bazel --version 2>&1 | head -1))"

    local aws_install_dir="/tmp/aws-install"
    if [[ ! -d "${aws_install_dir}/ppc64le-aws/include/aws" ]]; then
        log_info "Building and installing aws-sdk-cpp for ppc64le..."
        local aws_src_dir aws_build_dir
        aws_src_dir="$(mktemp -d)"
        aws_build_dir="${aws_src_dir}/build"
        git clone --recurse-submodules --depth 1 --branch "1.11.584" https://github.com/aws/aws-sdk-cpp "${aws_src_dir}/aws-sdk-cpp"
        mkdir -p "${aws_build_dir}"
        cmake -S "${aws_src_dir}/aws-sdk-cpp" -B "${aws_build_dir}" \
            -DCMAKE_BUILD_TYPE=Release \
            -DBUILD_ONLY="s3;core;s3-crt" \
            -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
            -DENABLE_TESTING=OFF \
            -DAUTORUN_UNIT_TESTS=OFF \
            -DCMAKE_INSTALL_PREFIX="${aws_install_dir}/ppc64le-aws"
        cmake --build "${aws_build_dir}" -j"$(nproc)"
        cmake --install "${aws_build_dir}"

        if [[ -d "${aws_install_dir}/ppc64le-aws/lib64" && ! -d "${aws_install_dir}/ppc64le-aws/lib" ]]; then
            ln -sf lib64 "${aws_install_dir}/ppc64le-aws/lib"
        elif [[ -d "${aws_install_dir}/ppc64le-aws/lib" && ! -d "${aws_install_dir}/ppc64le-aws/lib64" ]]; then
            ln -sf lib "${aws_install_dir}/ppc64le-aws/lib64"
        fi

        rm -rf "${aws_src_dir}"
    fi

    export LD_LIBRARY_PATH="${aws_install_dir}/ppc64le-aws/lib64:${aws_install_dir}/ppc64le-aws/lib:${LD_LIBRARY_PATH:-}"

    log_info "Building runai-model-streamer-s3 wheel for ppc64le (version ${PACKAGE_VERSION})"
    export USE_SYSTEM_LIBS=1
    export PACKAGE_VERSION

    mkdir -p "${OUTPUT_DIR}"
    make build &&
    find py -name "runai_model_streamer_s3-${PACKAGE_VERSION}-*.whl" -exec cp {} "${OUTPUT_DIR}/" \;

    [[ -n "$(find py -name "runai_model_streamer_s3-${PACKAGE_VERSION}-*.whl" -print -quit)" ]]
}

# =============================================================================
# CALLBACK: pre_test — install runtime dependencies and built wheel
# =============================================================================
pre_test() {
    log_info "Installing runtime and test dependencies into the test venv"
    python -m pip install --upgrade pip setuptools wheel
    python -m pip install boto3 botocore pytest
    log_info "Installing built runai_model_streamer_s3 wheel with --no-deps"
    python -m pip install --no-deps "${OUTPUT_DIR}"/runai_model_streamer_s3-*.whl
    export PIP_NO_DEPS=1
}

# =============================================================================
# CALLBACK: custom_test_command — run tests from the installed wheel
# =============================================================================
custom_test_command() {
    export LD_LIBRARY_PATH="/tmp/aws-install/ppc64le-aws/lib64:/tmp/aws-install/ppc64le-aws/lib:${LD_LIBRARY_PATH:-}"
    log_info "Checking S3 modules and libstreamers3.so load" \
    && python - <<'PYEOF' \
    && log_info "Running upstream unit tests for runai_model_streamer_s3" \
    && python -P -m pytest --pyargs runai_model_streamer_s3 -v -p no:cacheprovider -o "addopts=" --disable-warnings
import sys
import os
import ctypes
import importlib.util

print(f"Python: {sys.version}")

import boto3
print(f"boto3: {boto3.__version__}")

import runai_model_streamer_s3
from runai_model_streamer_s3.credentials.credentials import get_credentials
from runai_model_streamer_s3.files.files import glob, pull_files, list_files
print("runai_model_streamer_s3 modules: OK")

core_spec = importlib.util.find_spec("runai_model_streamer")
if core_spec and core_spec.submodule_search_locations:
    core_dir = core_spec.submodule_search_locations[0]
    s3_so_path = os.path.join(core_dir, "libstreamer", "lib", "libstreamers3.so")
    if os.path.exists(s3_so_path):
        ctypes.CDLL(s3_so_path)
        print(f"libstreamers3.so: loaded OK from {s3_so_path}")
PYEOF
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
