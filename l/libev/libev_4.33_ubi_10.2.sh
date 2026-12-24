#!/bin/bash -e
# -----------------------------------------------------------------------------
#
# Package       : libev
# Version       : 4.33
# Source repo   : https://dist.schmorp.de/libev
# Tested on     : UBI 10.2
# Language      : C
# Ci-Check      : True
# Script License: Apache License, Version 2 or later
# Maintainer    : Shivender Singh <shivender.singh2@ibm.com>
#
# Disclaimer: This script has been tested in root mode on given
# ==========  platform using the mentioned version of the package.
#             It may not work as expected with newer versions of the
#             package and/or distribution. In such case, please
#             contact "Maintainer" of this script.
#
# -----------------------------------------------------------------------------

PACKAGE_NAME=libev
SCRIPT_PACKAGE_VERSION=4.33
PACKAGE_VERSION=${1:-${SCRIPT_PACKAGE_VERSION}}
PACKAGE_DIR=libev
PACKAGE_URL=https://dist.schmorp.de/libev
PACKAGE_TARBALL="libev-${PACKAGE_VERSION}.tar.gz"
PACKAGE_DOWNLOAD_URL="${PACKAGE_URL}/${PACKAGE_TARBALL}"
WORKING_DIR=$(pwd)
SCRIPT_DIR=$(dirname "$(realpath "$0")")
OS_NAME=$(grep ^PRETTY_NAME /etc/os-release | cut -d= -f2)

if grep -iq "POWER10" /proc/cpuinfo || lscpu | grep -iq "POWER10"; then
    CPU_FLAGS="-mcpu=power10 -mtune=power10"
else
    CPU_FLAGS=""
fi

yum install -y --allowerasing --disablerepo='rhel-*' \
    wget \
    tar \
    gzip \
    make \
    gcc \
    python3 \
    python3-pip

export CFLAGS="${CPU_FLAGS}"

gcc --version

# Download and extract source tarball
rm -rf "${PACKAGE_DIR}" "${PACKAGE_TARBALL}"
if ! wget -q "${PACKAGE_DOWNLOAD_URL}"; then
    echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | Tarball | Fail | Install_Fails"
    exit 1
fi
mkdir -p "${PACKAGE_DIR}"
tar -xzf "${PACKAGE_TARBALL}" -C "${PACKAGE_DIR}" --strip-components=1
cd "${PACKAGE_DIR}" || exit 1
SOURCE_DIR=$(pwd)

# Local prefix used for wheel packaging
mkdir -p local/libev
PREFIX="${SOURCE_DIR}/local/libev"

# Configure, build, and install
if ! (./configure \
        --prefix="${PREFIX}" \
        --enable-shared \
        --enable-static \
      && make -j"$(nproc)" \
      && make install); then
    echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | Tarball | Fail | Install_Fails"
    exit 1
fi

# Create __init__.py so setuptools recognises local/libev as a Python package
touch local/libev/__init__.py

# Build Python wheel
python3 -m pip install --upgrade setuptools wheel

# Locate pyproject.toml — try script dir first, then wget
_PYPROJECT_SRC=""
if [ -n "${BUILD_SCRIPT_PATH:-}" ] && [ -f "$(dirname "$BUILD_SCRIPT_PATH")/pyproject.toml" ]; then
    _PYPROJECT_SRC="$(dirname "$BUILD_SCRIPT_PATH")/pyproject.toml"
elif [ -f "${SCRIPT_DIR}/pyproject.toml" ]; then
    _PYPROJECT_SRC="${SCRIPT_DIR}/pyproject.toml"
elif [ -f "${WORKING_DIR}/l/libev/pyproject.toml" ]; then
    _PYPROJECT_SRC="${WORKING_DIR}/l/libev/pyproject.toml"
fi

if [ -n "${_PYPROJECT_SRC}" ]; then
    cp "${_PYPROJECT_SRC}" pyproject.toml
else
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/l/libev/pyproject.toml
fi
sed -i "s/{PACKAGE_VERSION}/${PACKAGE_VERSION}/g" pyproject.toml

if ! python3 -m pip wheel . --no-build-isolation --no-deps -w dist; then
    echo "------------------$PACKAGE_NAME:Wheel_build_fails-------------------------------------"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | Tarball | Fail | Wheel_Build_Fails"
    exit 1
fi
cp dist/libev-*.whl "${WORKING_DIR}/"

# Install the wheel into a clean venv and run an import smoke test
rm -rf "${WORKING_DIR}/venv"
python3 -m pip install --upgrade virtualenv 2>/dev/null || true
python3 -m venv "${WORKING_DIR}/venv" 2>/dev/null || python3 -m virtualenv "${WORKING_DIR}/venv" 2>/dev/null || true
VENV_PYTHON=$(find "${WORKING_DIR}/venv" -name "python3" -o -name "python" 2>/dev/null | grep -E '/bin/python3?$' | head -1)
[ -n "${VENV_PYTHON}" ] && [ -x "${VENV_PYTHON}" ] || VENV_PYTHON="python3"

if ! "${VENV_PYTHON}" -m pip install dist/libev-*.whl; then
    echo "------------------$PACKAGE_NAME:Wheel_build_fails-------------------------------------"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | Tarball | Fail | Wheel_Build_Fails"
    exit 1
fi

# Smoke test: wheel is importable and ships the shared library and headers
if ! "${VENV_PYTHON}" -c "
import os, glob, libev
d = os.path.dirname(libev.__file__)
assert glob.glob(os.path.join(d, 'lib', 'libev.so*')), 'libev.so* not found in wheel'
assert os.path.isfile(os.path.join(d, 'include', 'ev.h')), 'ev.h not found in wheel'
print('libev import OK')
"; then
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | Tarball | Fail | Install_success_but_test_Fails"
    exit 2
fi

echo "------------------$PACKAGE_NAME:install_&_test_both_success-------------------------"
echo "$PACKAGE_URL $PACKAGE_NAME"
echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | Tarball | Pass | Both_Install_and_Test_Success"

exit 0
