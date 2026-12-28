#!/bin/bash -e
# -----------------------------------------------------------------------------
#
# Package       : google-crc32c
# Version       : 1.1.2
# Source repo   : https://github.com/google/crc32c
# Tested on     : UBI:10.2
# Language      : C++
# Ci-Check      : False
# Script License: Apache License, Version 2 or later
# Maintainer    : Shivender Singh <shivender.singh2@ibm.com>
#
# Disclaimer: This script has been tested in root mode on the given
#             platform using the mentioned version of the package.
#             It may not work as expected with newer versions of the
#             package and/or distribution. In such case, please
#             contact "Maintainer" of this script.
#
# -----------------------------------------------------------------------------

PACKAGE_NAME=google-crc32c
PACKAGE_DIR=google-crc32c
SCRIPT_PACKAGE_VERSION=1.1.2
PACKAGE_VERSION=${1:-${SCRIPT_PACKAGE_VERSION}}
PACKAGE_URL=https://github.com/google/crc32c
WORKING_DIR=$(pwd)
SCRIPT_PATH=$(dirname "$(realpath "$0")")
OS_NAME=$(grep ^PRETTY_NAME /etc/os-release | cut -d= -f2 | tr -d '"')

# Detect CPU generation and set optimization flags accordingly
if grep -q "POWER10" /proc/cpuinfo 2>/dev/null; then
    CPU_FLAGS="-mcpu=power10 -mtune=power10"
    echo "Detected POWER10 - applying power10 optimization flags"
else
    CPU_FLAGS=""
    echo "POWER10 not detected - no arch-specific flags applied"
fi

yum install -y git gcc gcc-c++ wget make cmake findutils diffutils python3 python3-pip

# Apply CPU optimization flags
export CFLAGS="${CPU_FLAGS}"
export CXXFLAGS="${CPU_FLAGS}"

gcc --version
cmake --version
python3 --version

# Clone source (googletest and glog are git submodules used by the unit tests)
cd "$WORKING_DIR"
rm -rf "$PACKAGE_DIR"
if ! git clone "$PACKAGE_URL" "$PACKAGE_DIR"; then
    echo "------------------$PACKAGE_NAME:clone_fails---------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Clone_Fails"
    exit 1
fi
cd "$PACKAGE_DIR"
git checkout "$PACKAGE_VERSION"
if ! git submodule update --init third_party/googletest third_party/glog; then
    echo "------------------$PACKAGE_NAME:clone_fails---------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Clone_Fails"
    exit 1
fi
SOURCE_DIR=$(pwd)
echo "Resolved commit: $(git rev-parse HEAD)"

# Local prefix used for wheel packaging
PREFIX="${SOURCE_DIR}/local/libcrc32c"
mkdir -p "$PREFIX"

# Build with unit tests (benchmarks off); -Wno-error=stringop-overflow because upstream's -Werror breaks the old vendored glog on GCC 14
BUILD_FLAGS="${CPU_FLAGS} -Wno-error=stringop-overflow"
# Policy minimum: tag 1.1.2 uses cmake_minimum_required(3.1), rejected by CMake 4.x
if ! (cmake -S . -B build \
        -DCMAKE_BUILD_TYPE=Release \
        -DBUILD_SHARED_LIBS=ON \
        -DCRC32C_BUILD_TESTS=ON \
        -DCRC32C_BUILD_BENCHMARKS=OFF \
        -DCRC32C_USE_GLOG=ON \
        -DINSTALL_GTEST=OFF \
        -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
        -DCMAKE_C_FLAGS="${CPU_FLAGS}" \
        -DCMAKE_CXX_FLAGS="${BUILD_FLAGS}" \
        -DCMAKE_INSTALL_PREFIX="${PREFIX}" \
        -DCMAKE_INSTALL_LIBDIR=lib \
      && cmake --build build -j"$(nproc)" \
      && cmake --install build); then
    echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
    exit 1
fi

# Test the build: run the upstream unit tests
if ! (cd build && ctest --output-on-failure -j"$(nproc)"); then
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
fi

# Create __init__.py so setuptools recognises local/libcrc32c as a Python package
touch "$PREFIX/__init__.py"

# Build Python wheel
python3 -m pip install --upgrade pip setuptools wheel

# Locate pyproject.toml
_PYPROJECT_SRC=""
if [ -f "${SCRIPT_PATH}/pyproject.toml" ]; then
    _PYPROJECT_SRC="${SCRIPT_PATH}/pyproject.toml"
elif [ -n "${BUILD_SCRIPT_PATH:-}" ] && [ -f "$(dirname "$BUILD_SCRIPT_PATH")/pyproject.toml" ]; then
    _PYPROJECT_SRC="$(dirname "$BUILD_SCRIPT_PATH")/pyproject.toml"
elif [ -f "${WORKING_DIR}/g/google-crc32c/pyproject.toml" ]; then
    _PYPROJECT_SRC="${WORKING_DIR}/g/google-crc32c/pyproject.toml"
fi

if [ -n "${_PYPROJECT_SRC}" ]; then
    cp "${_PYPROJECT_SRC}" pyproject.toml
else
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/g/google-crc32c/pyproject.toml
fi
sed -i "s/{PACKAGE_VERSION}/${PACKAGE_VERSION#v}/g" pyproject.toml

# C++ package with compiled libraries: tag the wheel linux_ppc64le instead of py3-none-any
if ! python3 -m pip wheel . --no-build-isolation --no-deps -w dist --config-settings="--build-option=--plat-name=linux_ppc64le"; then
    echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
    exit 1
fi
cp -f dist/libcrc32c-*.whl "$WORKING_DIR/"

# Install the wheel into a clean virtual environment (nothing from the install prefix is on its path)
rm -rf "$WORKING_DIR/venv"
python3 -m venv "$WORKING_DIR/venv"
source "$WORKING_DIR/venv/bin/activate"
if ! python3 -m pip install --force-reinstall --no-deps dist/libcrc32c-*.whl; then
    echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
    exit 1
fi

# Smoke test (venv): the installed wheel is importable and ships the header, shared library and CMake package config
if ! python3 -c "
import glob, os, libcrc32c
d = os.path.dirname(libcrc32c.__file__)
need = ['include/crc32c/crc32c.h',
        'lib/libcrc32c.so*',
        'lib/cmake/Crc32c/Crc32cConfig.cmake',
        'lib/cmake/Crc32c/Crc32cTargets.cmake']
missing = [p for p in need if not glob.glob(os.path.join(d, p))]
assert not missing, 'missing from wheel: %s' % missing
print('libcrc32c import OK:', d)
"; then
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
fi

# Test the wheel: its header must match the source tree header
WHEEL_DIR=$(python3 -c "import os, libcrc32c; print(os.path.dirname(libcrc32c.__file__))")
if ! diff "${SOURCE_DIR}/include/crc32c/crc32c.h" "${WHEEL_DIR}/include/crc32c/crc32c.h"; then
    echo "Header in the installed wheel differs from include/crc32c/crc32c.h"
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
fi
deactivate

echo "------------------$PACKAGE_NAME:install_&_test_both_success-------------------------"
echo "$PACKAGE_URL $PACKAGE_NAME"
echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Pass | Both_Install_and_Test_Success"

exit 0
