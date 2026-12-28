#!/bin/bash -e
# -----------------------------------------------------------------------------
#
# Package       : prometheus-cpp
# Version       : v1.3.0
# Source repo   : https://github.com/jupp0r/prometheus-cpp
# Tested on     : UBI 10.2
# Language      : C++
# Ci-Check      : True
# Script License: Apache License, Version 2 or later
# Maintainer    : Amit Kumar <amit.kumar282@ibm.com>
#
# Disclaimer: This script has been tested in root mode on the given
# ==========  platform using the mentioned version of the package.
#             It may not work as expected with newer versions of the
#             package and/or distribution. In such case, please
#             contact "Maintainer" of this script.
#
# -----------------------------------------------------------------------------

PACKAGE_NAME=prometheus-cpp
PACKAGE_VERSION=${1:-"v1.3.0"}
PACKAGE_URL=https://github.com/jupp0r/prometheus-cpp
WORKING_DIR=$(pwd)
PACKAGE_DIR=prometheus-cpp
BUILD_SCRIPT_PATH=${BUILD_SCRIPT_PATH:-"$(realpath "$0")"}

# Detect POWER10 and set CPU optimization flags accordingly
if grep -q "POWER10" /proc/cpuinfo 2>/dev/null; then
    CPU_FLAGS="-mcpu=power10 -mtune=power10"
    echo "Detected POWER10 - applying power10 optimization flags"
else
    CPU_FLAGS=""
    echo "POWER10 not detected - no arch-specific flags applied"
fi

# Install dependencies
yum install -y --allowerasing git gcc gcc-c++ cmake make wget pkg-config zlib zlib-devel \
    libcurl libcurl-devel openssl openssl-devel python3 python3-devel python3-pip file

# Apply CPU optimization flags
export CFLAGS="${CPU_FLAGS}"
export CXXFLAGS="${CPU_FLAGS}"
gcc --version
g++ --version
cmake --version

# Clone source
rm -rf "$PACKAGE_DIR"
if ! git clone --branch "$PACKAGE_VERSION" "$PACKAGE_URL" "$PACKAGE_DIR"; then
    echo "------------------$PACKAGE_NAME:clone_fails---------------------------------------"
    exit 1
fi
cd "$PACKAGE_DIR"

# Fetch submodules (civetweb + googletest bundled under 3rdparty/)
git submodule update --init --recursive

SOURCE_DIR=$(pwd)

# Configure and build
mkdir -p build && cd build

if ! cmake .. \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_C_FLAGS="${CPU_FLAGS}" \
        -DCMAKE_CXX_FLAGS="${CPU_FLAGS}" \
        -DBUILD_SHARED_LIBS=ON \
        -DUSE_THIRDPARTY_LIBRARIES=ON \
        -DENABLE_PULL=ON \
        -DENABLE_PUSH=ON \
        -DENABLE_COMPRESSION=ON \
        -DENABLE_TESTING=ON \
        -DGENERATE_PKGCONFIG=ON \
        -DCMAKE_INSTALL_RPATH="\$ORIGIN" \
        -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON \
        -DCMAKE_INSTALL_PREFIX="${WORKING_DIR}/prometheus-cpp-install" \
        -Wno-dev; then
    echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
    exit 1
fi

if ! cmake --build . -j"$(nproc)"; then
    echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
    exit 1
fi

cmake --install .

# Also install to system /usr/local and update ldconfig so auditwheel and system tools find the libraries
cmake --install . --prefix /usr/local
echo "/usr/local/lib" > /etc/ld.so.conf.d/prometheus-cpp.conf 2>/dev/null || true
echo "/usr/local/lib64" >> /etc/ld.so.conf.d/prometheus-cpp.conf 2>/dev/null || true
ldconfig 2>/dev/null || true

cd "$SOURCE_DIR"

# Stage shared libraries for the Python wheel
LIBDIR=$(find "${WORKING_DIR}/prometheus-cpp-install" -maxdepth 1 -type d \( -name lib64 -o -name lib \) | sort -r | head -1)

LOCAL_PKG="${SOURCE_DIR}/local/prometheus_cpp"
mkdir -p "${LOCAL_PKG}/lib"

# Copy all shared libraries (including versioned soname files and symlinks)
cp -d "${LIBDIR}"/libprometheus-cpp-*.so* "${LOCAL_PKG}/lib/"

# Ensure RPATH is set to $ORIGIN for all shared libraries so auditwheel and runtime linker can locate internal dependencies
for so_file in "${LOCAL_PKG}/lib"/*.so*; do
    if [ -f "$so_file" ] && [ ! -L "$so_file" ]; then
        patchelf --set-rpath '$ORIGIN' "$so_file" 2>/dev/null || true
    fi
done

touch "${LOCAL_PKG}/__init__.py"

python3 -m pip install --upgrade pip setuptools wheel build patchelf

# Locate pyproject.toml — try local paths first, fallback to remote repo
_PYPROJECT_SRC=""
if [ -f "$(dirname "$BUILD_SCRIPT_PATH")/pyproject.toml" ]; then
    _PYPROJECT_SRC="$(dirname "$BUILD_SCRIPT_PATH")/pyproject.toml"
elif [ -f "${WORKING_DIR}/p/prometheus-cpp/pyproject.toml" ]; then
    _PYPROJECT_SRC="${WORKING_DIR}/p/prometheus-cpp/pyproject.toml"
fi

if [ -n "${_PYPROJECT_SRC}" ]; then
    cp "${_PYPROJECT_SRC}" "${SOURCE_DIR}/pyproject.toml"
else
    wget -O "${SOURCE_DIR}/pyproject.toml" \
        https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/p/prometheus-cpp/pyproject.toml
fi
sed -i "s/{PACKAGE_VERSION}/${PACKAGE_VERSION#v}/g" "${SOURCE_DIR}/pyproject.toml"

mkdir -p "${WORKING_DIR}/dist"
if ! python3 -m build --wheel --outdir "${WORKING_DIR}/dist" "${SOURCE_DIR}"; then
    echo "------------------$PACKAGE_NAME:Wheel_build_fails-------------------------------------"
    exit 1
fi

cd "${WORKING_DIR}"

WHEEL_FILE=$(find "${WORKING_DIR}/dist" -name "prometheus_cpp-*.whl" | head -1)
if [ -z "${WHEEL_FILE}" ]; then
    echo "------------------$PACKAGE_NAME:Wheel_build_fails-------------------------------------"
    exit 1
fi

# Install the wheel in a clean venv
VENV_DIR=/tmp/prometheus-cpp-test-env
rm -rf "${VENV_DIR}"
python3 -m venv "${VENV_DIR}"
source "${VENV_DIR}/bin/activate"

if ! pip install --force-reinstall "${WHEEL_FILE}"; then
    echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
    deactivate
    exit 1
fi

# Python import + library presence check
cd /tmp
if ! python3 -c "
import glob, os
from importlib.metadata import version
import prometheus_cpp as p
d = os.path.dirname(p.__file__)
print('prometheus-cpp', version('prometheus-cpp'), '|', d)
assert version('prometheus-cpp') == '${PACKAGE_VERSION#v}', \
    f'Version mismatch: {version(\"prometheus-cpp\")} != ${PACKAGE_VERSION#v}'
assert glob.glob(d + '/lib/libprometheus-cpp-core.so*'), 'libprometheus-cpp-core.so missing'
assert glob.glob(d + '/lib/libprometheus-cpp-pull.so*'), 'libprometheus-cpp-pull.so missing'
assert glob.glob(d + '/lib/libprometheus-cpp-push.so*'), 'libprometheus-cpp-push.so missing'
print('Wheel library check: PASSED')
"; then
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    cd "$WORKING_DIR"
    deactivate
    exit 2
fi

# Run upstream CTest suite against the wheel's installed libraries
WHEEL_LIB_DIR=$(python3 -c "import os, prometheus_cpp; print(os.path.join(os.path.dirname(prometheus_cpp.__file__), 'lib'))")
echo "Wheel lib dir: ${WHEEL_LIB_DIR}"

cd "${SOURCE_DIR}/build"
if ! LD_LIBRARY_PATH="${WHEEL_LIB_DIR}:${LD_LIBRARY_PATH:-}" \
        ctest --output-on-failure --exclude-regex "[Bb]enchmark"; then
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    cd "$WORKING_DIR"
    deactivate
    exit 2
fi

cd "$WORKING_DIR"
deactivate

echo "------------------$PACKAGE_NAME:install_&_test_both_success-------------------------"
echo "$PACKAGE_NAME | $PACKAGE_VERSION | Pass | Both_Install_and_Test_Success"
exit 0
