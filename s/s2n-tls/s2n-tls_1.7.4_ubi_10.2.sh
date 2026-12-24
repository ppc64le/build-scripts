#!/bin/bash -e
# -----------------------------------------------------------------------------
#
# Package       : s2n-tls
# Version       : v1.7.4
# Source repo   : https://github.com/aws/s2n-tls
# Tested on     : UBI 10.2
# Language      : C
# Ci-Check      : True
# Script License: Apache License, Version 2 or later
# Maintainer    : Prachi Gaonkar <prachi.gaonkar@ibm.com>
#
# Disclaimer: This script has been tested in root mode on given
# ==========  platform using the mentioned version of the package.
#             It may not work as expected with newer versions of the
#             package and/or distribution. In such case, please
#             contact "Maintainer" of this script.
# -----------------------------------------------------------------------------

PACKAGE_NAME=s2n-tls
PACKAGE_DIR=s2n-tls
SCRIPT_PACKAGE_VERSION=v1.7.4
PACKAGE_VERSION=${1:-${SCRIPT_PACKAGE_VERSION}}
PACKAGE_URL=https://github.com/aws/s2n-tls
WORKING_DIR=$(pwd)
OS_NAME=$(grep ^PRETTY_NAME /etc/os-release | cut -d= -f2)

# Detect CPU generation and set optimization flags accordingly
if grep -q "POWER10" /proc/cpuinfo 2>/dev/null; then
    CPU_FLAGS="-mcpu=power10 -mtune=power10"
    echo "Detected POWER10 -- applying power10 optimization flags"
else
    CPU_FLAGS=""
    echo "POWER10 not detected -- no arch-specific flags applied"
fi

yum install -y \
    wget git cmake make gcc gcc-c++ \
    openssl openssl-devel \
    python3 python3-pip python3-devel

gcc --version
cmake --version

export CFLAGS="${CPU_FLAGS}"

rm -rf "$PACKAGE_DIR"
if ! git clone "$PACKAGE_URL" "$PACKAGE_DIR"; then
    echo "------------------$PACKAGE_NAME:clone_fails---------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Clone_Fails"
    exit 1
fi
cd "$PACKAGE_DIR"
git checkout "$PACKAGE_VERSION"
SOURCE_DIR=$(pwd)

mkdir -p local/s2n_tls
PREFIX="${SOURCE_DIR}/local/s2n_tls"

# Built against the system OpenSSL libcrypto
if ! (cmake -S . -B build_cmake \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_C_FLAGS="${CPU_FLAGS}" \
        -DCMAKE_INSTALL_PREFIX="${PREFIX}" \
        -DCMAKE_INSTALL_LIBDIR=lib64 \
        -DCMAKE_SKIP_BUILD_RPATH=ON \
        -DBUILD_SHARED_LIBS=ON \
        -DBUILD_TESTING=ON \
      && cmake --build build_cmake -j"$(nproc)" \
      && cmake --install build_cmake); then
    echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
    exit 1
fi

# The unit tests sign with SHA-1, which the UBI 10 DEFAULT crypto policy rejects.
# Use the LEGACY policy for the test runs only and restore the original on exit.
ORIG_CRYPTO_POLICY=$(update-crypto-policies --show)
trap 'update-crypto-policies --set "$ORIG_CRYPTO_POLICY" >/dev/null 2>&1' EXIT
update-crypto-policies --set LEGACY

# Upstream unit tests, as in docs/BUILD.md and codebuild: ctest -L unit
export LD_LIBRARY_PATH="${SOURCE_DIR}/build_cmake/lib"
if ! (cd build_cmake && ctest -L unit --output-on-failure -j"$(nproc)"); then
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
fi

touch local/s2n_tls/__init__.py

_PYPROJECT_SRC=""
SCRIPT_PATH=$(dirname "$(realpath "$0")")
if [ -f "${SCRIPT_PATH}/pyproject.toml" ]; then
    _PYPROJECT_SRC="${SCRIPT_PATH}/pyproject.toml"
elif [ -f "${WORKING_DIR}/s/s2n-tls/pyproject.toml" ]; then
    _PYPROJECT_SRC="${WORKING_DIR}/s/s2n-tls/pyproject.toml"
fi

python3 -m pip install --upgrade pip setuptools wheel

if [ -n "${_PYPROJECT_SRC}" ]; then
    cp "${_PYPROJECT_SRC}" pyproject.toml
else
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/s/s2n-tls/pyproject.toml
fi
sed -i "s/{PACKAGE_VERSION}/${PACKAGE_VERSION#v}/g" pyproject.toml

if ! python3 -m pip wheel . --no-build-isolation --no-deps -w dist \
   || ! python3 -m pip install --force-reinstall --no-deps dist/s2n_tls-*.whl; then
    echo "------------------$PACKAGE_NAME:Wheel_build_fails-------------------------------------"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Wheel_Build_Fails"
    exit 1
fi

if ! python3 -c "import os, s2n_tls; d = os.path.dirname(s2n_tls.__file__); assert os.path.isfile(os.path.join(d, 'lib64', 'libs2n.so')); assert os.path.isfile(os.path.join(d, 'include', 's2n.h')); print('s2n_tls import OK')"; then
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
fi

# Test the wheel: run the same unit tests again, now against libs2n from the installed s2n_tls wheel
S2N_TLS_WHEEL_DIR=$(python3 -c "import os, s2n_tls; print(os.path.dirname(s2n_tls.__file__))")
export LD_LIBRARY_PATH="${S2N_TLS_WHEEL_DIR}/lib64"
if ! (cd build_cmake && ctest -L unit --output-on-failure -j"$(nproc)"); then
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
fi

echo "------------------$PACKAGE_NAME:install_&_test_both_success-------------------------"
echo "$PACKAGE_URL $PACKAGE_NAME"
echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Pass | Both_Install_and_Test_Success"
exit 0
