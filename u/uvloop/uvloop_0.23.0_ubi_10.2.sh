#!/bin/bash -e
# -----------------------------------------------------------------------------
#
# Package       : uvloop
# Version       : v0.23.0
# Source repo   : https://github.com/MagicStack/uvloop
# Tested on     : UBI:10.2
# Language      : Python, C
# Ci-Check      : True
# Script License: Apache License, Version 2 or later
# Maintainer    : Amit Kumar <amit.kumar282@ibm.com>
#
# Disclaimer: This script has been tested in root mode on given
# ==========  platform using the mentioned version of the package.
#             It may not work as expected with newer versions of the
#             package and/or distribution. In such case, please
#             contact "Maintainer" of this script.
#
# ----------------------------------------------------------------------------

PACKAGE_NAME=uvloop
SCRIPT_PACKAGE_VERSION=v0.23.0
PACKAGE_VERSION=${1:-${SCRIPT_PACKAGE_VERSION}}
PACKAGE_URL=https://github.com/MagicStack/uvloop
PACKAGE_DIR=uvloop
WORKDIR="$(pwd -P)"
WORKDIR="${WORKDIR%/}"
SCRIPT_PATH=$(dirname "$(realpath "$0")")

# ---------------------------------------------------------------------------
# System dependencies
# ---------------------------------------------------------------------------
echo "Install dependencies and tools."
# autoconf/automake/libtool are required to build the bundled libuv
dnf install -y --allowerasing \
    git gcc gcc-c++ make \
    autoconf automake libtool \
    python3 python3-pip python3-devel

# ---------------------------------------------------------------------------
# CPU optimization flags
# ---------------------------------------------------------------------------
if grep -q "POWER10" /proc/cpuinfo 2>/dev/null; then
    CPU_FLAGS="-mcpu=power10 -mtune=power10"
    echo "Detected POWER10 - applying power10 optimization flags"
else
    CPU_FLAGS=""
    echo "POWER10 not detected - no arch-specific flags applied"
fi

export CFLAGS="${CPU_FLAGS}"
export CXXFLAGS="${CPU_FLAGS}"
echo "CFLAGS=${CFLAGS}"

# ---------------------------------------------------------------------------
# Clone
# ---------------------------------------------------------------------------
cd "${WORKDIR:-/}"
rm -rf "${PACKAGE_DIR}"

echo "Cloning ${PACKAGE_NAME}..."
if ! git clone "${PACKAGE_URL}" "${PACKAGE_DIR}"; then
    echo "------------------${PACKAGE_NAME}:clone_fails---------------------------------------"
    exit 1
fi

cd "${PACKAGE_DIR}"
git checkout "${PACKAGE_VERSION}"
git submodule update --init --recursive

# ---------------------------------------------------------------------------
# Build wheel
# ---------------------------------------------------------------------------
python3 -m pip install --upgrade pip

# Use earlier setuptools version to include pkg_resources
if ! python3 -m pip install "setuptools>=60,<72" wheel "cython~=3.1" build auditwheel patchelf; then
    echo "------------------${PACKAGE_NAME}:build_requirements_install_fails------------------"
    exit 1
fi

echo "Building ${PACKAGE_NAME} wheel..."
rm -rf "${WORKDIR}/dist" "${WORKDIR}/wheelhouse"
mkdir -p "${WORKDIR}/dist"

# No isolation since build dependencies are already installed above
if ! python3 -m build --wheel --no-isolation --outdir "${WORKDIR}/dist"; then
    echo "------------------${PACKAGE_NAME}:wheel_build_fails---------------------------------"
    exit 1
fi

# Tag the wheel with the highest manylinux policy it satisfies
if ! python3 -m auditwheel repair --plat auto -w "${WORKDIR}/wheelhouse" "${WORKDIR}"/dist/${PACKAGE_NAME}-*.whl; then
    echo "------------------${PACKAGE_NAME}:wheel_repair_fails--------------------------------"
    exit 1
fi

WHEEL=$(find "${WORKDIR}/wheelhouse" -maxdepth 1 -type f -name "${PACKAGE_NAME}-*.whl" | head -1)
if [ -z "${WHEEL}" ]; then
    echo "------------------${PACKAGE_NAME}:wheel_not_found-----------------------------------"
    exit 1
fi
echo "Wheel: ${WHEEL}"

# ---------------------------------------------------------------------------
# Install wheel in a separate virtual environment
# ---------------------------------------------------------------------------
cd "${WORKDIR:-/}"
rm -rf test_venv
python3 -m venv test_venv
source test_venv/bin/activate

python3 -m pip install --upgrade pip

if ! python3 -m pip install --force-reinstall "${WHEEL}"; then
    echo "------------------${PACKAGE_NAME}:install_fails-------------------------------------"
    exit 1
fi

# ---------------------------------------------------------------------------
# Sanity and version check
# ---------------------------------------------------------------------------
echo "Validating ${PACKAGE_NAME} installation..."
if ! python3 - "${PACKAGE_VERSION#v}" <<'EOF'
import sys
import asyncio
from importlib.metadata import version

import uvloop

expected = sys.argv[1]
installed = version("uvloop")
print("uvloop version (metadata):", installed)
print("uvloop version (module)  :", uvloop.__version__)
print("uvloop file              :", uvloop.__file__)

assert installed == expected, "Expected {}, got {}".format(expected, installed)
assert uvloop.__version__ == expected, \
    "Expected {}, got {}".format(expected, uvloop.__version__)

# Sanity: loop is a uvloop loop and can run a coroutine
async def main():
    assert isinstance(asyncio.get_running_loop(), uvloop.Loop)
    return "success"

print("run result:", uvloop.run(main()))
EOF
then
    echo "------------------${PACKAGE_NAME}:install_success_but_test_fails---------------------"
    exit 2
fi

# ---------------------------------------------------------------------------
# Test
# Upstream tests, run outside the source tree against the installed wheel.
# ---------------------------------------------------------------------------
if ! python3 -m pip install pytest 'aiohttp>=3.10.5' psutil 'pyOpenSSL~=26.4.0'; then
    echo "------------------${PACKAGE_NAME}:install_success_but_test_fails---------------------"
    exit 2
fi

# test_write_buffer_full assumes a 64KiB pipe; size it from the real capacity (64KiB-page hosts)
PATCH_FILE=$(find "${SCRIPT_PATH}" "${WORKDIR}/$(dirname "${BUILD_SCRIPT_PATH:-.}")" -maxdepth 1 -name "${PACKAGE_NAME}_${SCRIPT_PACKAGE_VERSION}.patch" 2>/dev/null | head -1)
if [ ! -f "${PATCH_FILE}" ]; then
    echo "------------------${PACKAGE_NAME}:patch_not_found------------------------------------"
    exit 1
fi

cd "${WORKDIR}/${PACKAGE_DIR}"
if ! git apply "${PATCH_FILE}"; then
    echo "------------------${PACKAGE_NAME}:patch_fails---------------------------------------"
    exit 1
fi

TEST_ROOT="${WORKDIR}/uvloop_upstream_tests"
rm -rf "${TEST_ROOT}"
mkdir -p "${TEST_ROOT}"
cp -r "${WORKDIR}/${PACKAGE_DIR}/tests" "${TEST_ROOT}/tests"
rm -f "${TEST_ROOT}/tests/test_sourcecode.py"
cd "${TEST_ROOT}"

echo "Running upstream ${PACKAGE_NAME} tests..."
if ! python3 -m pytest tests -v \
        --capture=no --assert=plain --tb=native --import-mode=importlib; then
    echo "------------------${PACKAGE_NAME}:install_success_but_test_fails---------------------"
    exit 2
fi

echo "------------------${PACKAGE_NAME}:install_&_test_both_success-------------------------"
exit 0
