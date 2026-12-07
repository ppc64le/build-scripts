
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
PACKAGE_DIR=prometheus-cpp
PACKAGE_VERSION=${1:-"v1.3.0"}
PACKAGE_URL=https://github.com/jupp0r/prometheus-cpp

WORKING_DIR=$(pwd)
BUILD_SCRIPT_PATH=${BUILD_SCRIPT_PATH:-"$(realpath "$0")"}

# -----------------------------------------------------------------------------
# Detect POWER10 and set CPU optimization flags
# -----------------------------------------------------------------------------

if grep -q "POWER10" /proc/cpuinfo 2>/dev/null; then
    CPU_FLAGS="-mcpu=power10 -mtune=power10"
    echo "Detected POWER10 - applying Power10 optimization flags"
else
    CPU_FLAGS=""
    echo "POWER10 not detected - no architecture-specific flags applied"
fi

# -----------------------------------------------------------------------------
# Install dependencies
# -----------------------------------------------------------------------------
yum install -y --allowerasing \
    git \
    gcc \
    gcc-c++ \
    cmake \
    make \
    wget \
    pkg-config \
    zlib \
    zlib-devel \
    libcurl \
    libcurl-devel \
    openssl \
    openssl-devel \
    python3 \
    python3-devel \
    python3-pip \
    file \
    binutils \
    unzip

export CFLAGS="${CPU_FLAGS}"
export CXXFLAGS="${CPU_FLAGS}"

gcc --version
g++ --version
cmake --version

# -----------------------------------------------------------------------------
# Clone source
# -----------------------------------------------------------------------------

rm -rf "${PACKAGE_DIR}"

if ! git clone --branch "${PACKAGE_VERSION}" \
    "${PACKAGE_URL}" "${PACKAGE_DIR}"; then

    echo "${PACKAGE_NAME} | ${PACKAGE_VERSION} | Fail | Clone_Fails"
    exit 1
fi

cd "${PACKAGE_DIR}"

git submodule update --init --recursive

SOURCE_DIR=$(pwd)

# -----------------------------------------------------------------------------
# Configure and build C++ libraries
# -----------------------------------------------------------------------------

mkdir -p build
cd build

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
    -DCMAKE_INSTALL_PREFIX="${WORKING_DIR}/prometheus-cpp-install" \
    -Wno-dev; then

    echo "${PACKAGE_NAME} | ${PACKAGE_VERSION} | Fail | CMake_Configure_Fails"
    exit 1
fi

if ! cmake --build . -j"$(nproc)"; then
    echo "${PACKAGE_NAME} | ${PACKAGE_VERSION} | Fail | Build_Fails"
    exit 1
fi

if ! cmake --install .; then
    echo "${PACKAGE_NAME} | ${PACKAGE_VERSION} | Fail | Install_Fails"
    exit 1
fi

# -----------------------------------------------------------------------------
# Locate installed shared libraries
# -----------------------------------------------------------------------------

INSTALL_DIR="${WORKING_DIR}/prometheus-cpp-install"

LIBDIR=$(find "${INSTALL_DIR}" \
    -type d \( -name lib64 -o -name lib \) -print -quit)

if [ -z "${LIBDIR}" ]; then
    echo "ERROR: Prometheus library installation directory not found"
    exit 1
fi

echo "Prometheus library directory: ${LIBDIR}"

# -----------------------------------------------------------------------------
# Stage shared libraries for Python wheel
# -----------------------------------------------------------------------------

LOCAL_PKG="${SOURCE_DIR}/local/prometheus_cpp"
LOCAL_LIB="${LOCAL_PKG}/lib"

mkdir -p "${LOCAL_LIB}"

for SO in \
    libprometheus-cpp-core.so \
    libprometheus-cpp-pull.so \
    libprometheus-cpp-push.so
do

    SO_PATH=$(find "${LIBDIR}" -name "${SO}" -print -quit)

    if [ -z "${SO_PATH}" ]; then
        echo "ERROR: ${SO} not found in ${LIBDIR}"
        exit 1
    fi

    REAL_SO=$(readlink -f "${SO_PATH}")

    if [ ! -f "${REAL_SO}" ]; then
        echo "ERROR: Resolved shared library not found: ${REAL_SO}"
        exit 1
    fi

    SONAME=$(readelf -d "${REAL_SO}" |
        sed -n 's/.*SONAME.*\[\(.*\)\].*/\1/p')

    if [ -z "${SONAME}" ]; then
        echo "ERROR: SONAME not found for ${REAL_SO}"
        exit 1
    fi

    # Copy actual versioned shared library
    cp -Lv "${REAL_SO}" "${LOCAL_LIB}/${SONAME}"

    # Create unversioned development-library symlink
    ln -sf "${SONAME}" "${LOCAL_LIB}/${SO}"

done

touch "${LOCAL_PKG}/__init__.py"

echo "========== STAGED LIBRARIES =========="
ls -lah "${LOCAL_LIB}"

# Verify all required SONAME files
for SO in \
    libprometheus-cpp-core.so \
    libprometheus-cpp-pull.so \
    libprometheus-cpp-push.so
do

    if [ ! -e "${LOCAL_LIB}/${SO}" ]; then
        echo "ERROR: Required library missing: ${SO}"
        exit 1
    fi

done

# -----------------------------------------------------------------------------
# Python wheel build dependencies
# -----------------------------------------------------------------------------

python3 -m pip install --upgrade pip setuptools wheel build

# -----------------------------------------------------------------------------
# Locate pyproject.toml
# -----------------------------------------------------------------------------

_PYPROJECT_SRC=""

if [ -f "$(dirname "${BUILD_SCRIPT_PATH}")/pyproject.toml" ]; then

    _PYPROJECT_SRC="$(dirname "${BUILD_SCRIPT_PATH}")/pyproject.toml"

elif [ -f "${WORKING_DIR}/p/prometheus-cpp/pyproject.toml" ]; then

    _PYPROJECT_SRC="${WORKING_DIR}/p/prometheus-cpp/pyproject.toml"

fi

if [ -n "${_PYPROJECT_SRC}" ]; then

    cp "${_PYPROJECT_SRC}" "${SOURCE_DIR}/pyproject.toml"

else

    wget -O "${SOURCE_DIR}/pyproject.toml" \
        https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/p/prometheus-cpp/pyproject.toml

fi

sed -i "s/{PACKAGE_VERSION}/${PACKAGE_VERSION#v}/g" \
    "${SOURCE_DIR}/pyproject.toml"

# -----------------------------------------------------------------------------
# Build Python wheel
# -----------------------------------------------------------------------------

mkdir -p "${WORKING_DIR}/dist"

if ! python3 -m build \
    --wheel \
    --outdir "${WORKING_DIR}/dist" \
    "${SOURCE_DIR}"; then

    echo "${PACKAGE_NAME} | ${PACKAGE_VERSION} | Fail | Wheel_Build_Fails"
    exit 1
fi

WHEEL_FILE=$(find "${WORKING_DIR}/dist" \
    -name "prometheus_cpp-*.whl" -print -quit)

if [ -z "${WHEEL_FILE}" ]; then
    echo "ERROR: Python wheel was not generated"
    exit 1
fi

echo "Successfully generated wheel: ${WHEEL_FILE}"

# -----------------------------------------------------------------------------
# Validate wheel contents before auditwheel
# -----------------------------------------------------------------------------
echo "========== WHEEL CONTENTS =========="
unzip -l "${WHEEL_FILE}"

echo "========== VALIDATING SHARED LIBRARIES IN WHEEL =========="

WHEEL_CHECK_DIR="${WORKING_DIR}/wheel-check"

rm -rf "${WHEEL_CHECK_DIR}"
mkdir -p "${WHEEL_CHECK_DIR}"

unzip -q "${WHEEL_FILE}" -d "${WHEEL_CHECK_DIR}"

for SO in \
    libprometheus-cpp-core.so \
    libprometheus-cpp-pull.so \
    libprometheus-cpp-push.so
do

    if [ ! -e "${WHEEL_CHECK_DIR}/local/prometheus_cpp/lib/${SO}" ]; then
        echo "ERROR: ${SO} missing from generated wheel"
        echo "Check package-data configuration in pyproject.toml"
        exit 1
    fi

done

echo "Wheel shared-library validation: PASSED"

# -----------------------------------------------------------------------------
# Install wheel in clean virtual environment
# -----------------------------------------------------------------------------

VENV_DIR=/tmp/prometheus-cpp-test-env

rm -rf "${VENV_DIR}"

python3 -m venv "${VENV_DIR}"

source "${VENV_DIR}/bin/activate"

if ! pip install --force-reinstall "${WHEEL_FILE}"; then

    echo "${PACKAGE_NAME} | ${PACKAGE_VERSION} | Fail | Install_Fails"
    deactivate
    exit 1

fi

# -----------------------------------------------------------------------------
# Python import and shared-library validation
# -----------------------------------------------------------------------------

cd /tmp

if ! python3 -c "
import glob
import os
from importlib.metadata import version
import prometheus_cpp as p

d = os.path.dirname(p.__file__)
libdir = os.path.join(d, 'lib')

print('prometheus-cpp version:', version('prometheus-cpp'))
print('Package directory:', d)
print('Library directory:', libdir)

assert version('prometheus-cpp') == '${PACKAGE_VERSION#v}'

for name in [
    'libprometheus-cpp-core.so',
    'libprometheus-cpp-pull.so',
    'libprometheus-cpp-push.so'
]:
    assert glob.glob(os.path.join(libdir, name)), name + ' missing'

print('Wheel library check: PASSED')
"; then

    echo "${PACKAGE_NAME} | ${PACKAGE_VERSION} | Fail | Python_Import_Test_Fails"
    deactivate
    exit 2

fi

# -----------------------------------------------------------------------------
# Run upstream CTest suite against installed wheel libraries
# -----------------------------------------------------------------------------

WHEEL_LIB_DIR=$(python3 -c "
import os
import prometheus_cpp
print(os.path.join(os.path.dirname(prometheus_cpp.__file__), 'lib'))
")

echo "Wheel library directory: ${WHEEL_LIB_DIR}"

cd "${SOURCE_DIR}/build"

if ! LD_LIBRARY_PATH="${WHEEL_LIB_DIR}:${LD_LIBRARY_PATH:-}" \
    ctest --output-on-failure --exclude-regex "[Bb]enchmark"; then

    echo "${PACKAGE_NAME} | ${PACKAGE_VERSION} | Fail | CTest_Fails"
    cd "${WORKING_DIR}"
    deactivate
    exit 2

fi

# -----------------------------------------------------------------------------
# Cleanup and final status
# -----------------------------------------------------------------------------

cd "${WORKING_DIR}"

deactivate

echo "------------------------------------------------"
echo "Prometheus C++ build successful"
echo "Version : ${PACKAGE_VERSION}"
echo "Platform: UBI 10.2 / ppc64le"
echo "------------------------------------------------"

echo "${PACKAGE_NAME} | ${PACKAGE_VERSION} | Pass | Both_Install_and_Test_Success"

exit 0
