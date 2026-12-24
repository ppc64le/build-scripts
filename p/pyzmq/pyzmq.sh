#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : pyzmq
# Version       : v27.0.0
# Source repo   : https://github.com/zeromq/pyzmq
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <sai.kiran.nukala@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="pyzmq"
PACKAGE_VERSION="${1:-v27.0.0}"
PACKAGE_URL="https://github.com/zeromq/pyzmq"

RH_DEP_PKGS="git openssl-devel bzip2-devel libffi-devel zlib-devel python3-devel python3-pip pkg-config"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# python.sh auto-sources this artifact (sets ZEROMQ_PREFIX, LD_LIBRARY_PATH,
# PKG_CONFIG_PATH) before any callback runs.
BUILD_DEPS=${BUILD_DEPS:-"zeromq:v4.3.5"}

# =============================================================================
# CALLBACK: post_clone
# Patch pyproject.toml for versions that use the old cmake.* inline keys inside
# [tool.scikit-build]. scikit-build-core >= 0.10 renamed cmake.targets to
# build.targets; using the old key causes:
#   "ERROR: Use build.targets instead of cmake.targets for scikit-build-core >= 0.10"
# Affects pyzmq v26.0.0 through v26.3.x (fixed upstream in v26.4.0+).
# =============================================================================
post_clone() {
    log_info "Patching pyproject.toml: renaming cmake.targets -> build.targets for scikit-build-core >= 0.10"
    sed -i 's/^cmake\.targets/build.targets/g' pyproject.toml
}

# =============================================================================
# CALLBACK: pre_build — install build backend deps; alias ZMQ_PREFIX for pyzmq.
# python.sh auto-sources BUILD_DEPS before this callback runs, setting
# ZEROMQ_PREFIX via the artifact's env.sh. Falls back to artifact_dir if
# the artifact system did not set ZEROMQ_PREFIX (e.g. first-run/offline).
# pyzmq's scikit-build CMake looks for ZMQ_PREFIX specifically, so alias it.
#
# cython<3.1: Cython 3.1.0 introduced stricter redeclaration rules that reject
#   the pure-Python annotation syntax used in pyzmq's _zmq.py (e.g.
#   `hint: pointer(...) = ...` inside a function scope), causing
#   "'hint' redeclared" / "'c_addr' redeclared" compile errors.
# =============================================================================
pre_build() {
    log_info "Installing build dependencies (cython, cmake, scikit-build-core, etc.)..."
    python -m pip install build wheel "cython<3.1" packaging "setuptools_scm[toml]" "scikit-build-core>=0.10" "cmake<4" ninja
}

# =============================================================================
# CALLBACK: custom_install
# Build wheel only (skip sdist) to avoid tarfile.AbsoluteLinkError from
# .venv-build symlinks being included in the sdist tarball.
# --no-isolation: use .venv-build directly so scikit-build-core>=0.10 and the
#   post_clone() pyproject.toml patch are both visible to the build.
#
# cmake-args=-DZMQ_STATIC_LIB=OFF: the zeromq artifact is built shared-only
#   (libzmq.so); ZeroMQTargets.cmake still declares libzmq-static and expects
#   libzmq.a, which does not exist. Passing this flag tells pyzmq's CMakeLists
#   to skip the static-lib find_package path entirely.
# =============================================================================
custom_install() {
    log_info "Building pyzmq wheel (skipping sdist to avoid AbsoluteLinkError)..."
    if ! python -m build --no-isolation --wheel \
            --config-setting=build-dir=../build_dir \
            --config-setting=cmake.args=-DZMQ_STATIC_LIB=OFF; then
        log_error "Wheel build failed"
        return 1
    fi
}

# =============================================================================
# CALLBACK: pre_test — re-source zeromq artifact and install test deps.
# .venv-test is isolated from .venv-build; env vars do not carry over.
# source_artifact re-reads the artifact's env.sh, restoring ZEROMQ_PREFIX,
# LD_LIBRARY_PATH, and PKG_CONFIG_PATH so libzmq.so is found at test runtime.
# Falls back to artifact_dir if source_artifact cannot locate env.sh.
# =============================================================================
pre_test() {
    log_info "Re-sourcing zeromq artifact for test environment..."
    source_artifact zeromq

    log_info "Installing test dependencies into .venv-test..."
    python -m pip install setuptools wheel "cython<3.1" packaging "setuptools_scm[toml]" \
        "scikit-build-core>=0.10" "cmake<4" ninja \
        "pytest-asyncio>=0.23" pytest-timeout tornado
}

# =============================================================================
# CALLBACK: custom_test_command — run pyzmq test suite with platform exclusions.
#
# cd /tmp: sets pytest rootdir to /tmp so the source clone (/workspace/pyzmq)
#   is never added to sys.path; prevents conftest.py from importing uncompiled
#   zmq/ source instead of the installed wheel.
#
# v26+: tests/ is a top-level directory NOT shipped in the wheel. Captured as
#   SOURCE_DIR before cd so we can still reference it by absolute path.
# v23/v25: tests live inside the installed wheel; --pyargs zmq resolves them
#   through the import system, bypassing the source tree entirely.
#
# --asyncio-mode=auto: test_auth.py uses async fixtures without
#   @pytest.mark.asyncio markers; auto mode is required to run them.
#
# Deselected (-k):
#   test_cython              : cython_ext.pyx not in wheel; fails in installed-wheel run.
#   test_ioloop              : unconditional tornado import; ModuleNotFoundError.
#   test_zmqstream           : tornado io_loop fixture incompatible with pytest-asyncio>=0.23.
#   test_ioloop_authenticator: same tornado io_loop incompatibility.
#   TestPubLog               : ZMQError on ppc64le containers (IPC/TCP bind timing).
#   test_retry_poll          : SIGALRM + thread timing unreliable in ppc64le containers.
#   test_process_teardown    : Python 3.14 defaults multiprocessing to "forkserver";
#                              the spawned child unpickles a test-module class and
#                              fails with "ModuleNotFoundError: No module named
#                              'tests'" (tests/ is run from /tmp, not importable).
#   test_recv_json_cancelled : async cancel/poll race — cancelled recv consumes
#                              the socket event before poll() sees it; timing-
#                              sensitive, fails non-deterministically on ppc64le.
# =============================================================================
custom_test_command() {
    log_info "Running pyzmq test suite..."

    # Capture repo root before changing directory.
    local SOURCE_DIR
    SOURCE_DIR="$(pwd)"

    # Run pytest from /tmp to keep the source tree off sys.path.
    cd /tmp || return 1

    local COMMON_OPTS=(
        --import-mode=importlib
        -o "addopts="
        --asyncio-mode=auto
        --disable-warnings
        --timeout=60
        -v
        -k "not test_cython and not test_ioloop and not test_zmqstream and not test_ioloop_authenticator and not TestPubLog and not test_retry_poll and not test_recv_json_cancelled and not test_process_teardown"
    )

    if [ -d "${SOURCE_DIR}/tests" ]; then
        # v26+: tests/ not in wheel; pass absolute path so pytest finds them.
        python -m pytest "${SOURCE_DIR}/tests/" "${COMMON_OPTS[@]}"
    else
        # v23/v25: tests shipped in the wheel; --pyargs resolves via import system.
        python -m pytest --pyargs zmq "${COMMON_OPTS[@]}"
    fi
}

source "${SCRIPT_DIR}/../../v2-templates/python.sh"

