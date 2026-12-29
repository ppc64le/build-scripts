#!/bin/bash -e
# -----------------------------------------------------------------------------
#
# Package       : aws-c-s3
# Version       : v0.12.6
# Source repo   : https://github.com/awslabs/aws-c-s3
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

PACKAGE_NAME=aws-c-s3
PACKAGE_DIR=aws-c-s3
SCRIPT_PACKAGE_VERSION=v0.12.6
PACKAGE_VERSION=${1:-${SCRIPT_PACKAGE_VERSION}}
PACKAGE_URL=https://github.com/awslabs/aws-c-s3
WORKING_DIR=$(pwd)
SCRIPT_PATH=$(dirname "$(realpath "$0")")
OS_NAME=$(grep ^PRETTY_NAME /etc/os-release | cut -d= -f2)

# Dependency versions
AWS_C_COMMON_VERSION=v0.14.0
AWS_C_CAL_VERSION=v0.9.14
S2N_TLS_VERSION=v1.7.4
AWS_C_IO_VERSION=v0.26.3
AWS_C_COMPRESSION_VERSION=v0.3.2
AWS_C_HTTP_VERSION=v0.11.0
AWS_C_SDKUTILS_VERSION=v0.2.5
AWS_C_AUTH_VERSION=v0.10.3
AWS_CHECKSUMS_VERSION=v0.2.10

export INDEX_URL_DEVPY="https://wheels.developerfirst.ibm.com/ppc64le/linux/+simple"

# Detect CPU generation and set optimization flags accordingly
if grep -iq "POWER10" /proc/cpuinfo || lscpu | grep -iq "POWER10"; then
    CPU_FLAGS="-mcpu=power10 -mtune=power10"
    echo "Detected POWER10 -- applying power10 optimization flags"
else
    CPU_FLAGS=""
    echo "POWER10 not detected -- no arch-specific flags applied"
fi

yum install -y \
    wget git cmake make gcc gcc-c++ \
    openssl openssl-devel libxml2-devel zlib-devel \
    python3 python3-pip python3-devel pkg-config \
    perl

gcc --version
cmake --version

export CFLAGS="${CPU_FLAGS}"
export CXXFLAGS="${CPU_FLAGS}"

python3 -m pip install --upgrade pip setuptools wheel

# install_dep <pip name> <version> <script dir on build-scripts master> <script name>
# Uses the wheel if already installed or on DevFirst, otherwise builds it with its script from master.
install_dep() {
    local name=$1 version=$2 dir=$3 script=$4
    echo "-------------------Installing ${name}----------------------"
    if python3 -m pip show "${name}" 2>/dev/null | grep -q "^Version: ${version#v}$"; then
        echo "${name} wheel already installed"
    elif python3 -m pip install --only-binary="${name}" "${name}==${version#v}" --index-url "${INDEX_URL_DEVPY}"; then
        echo "${name} wheel installed from DevFirst"
    elif wget -q "https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/${dir}/${script}"; then
        echo "${name} wheel not on DevFirst, building with ${script}"
        if ! bash "${script}" "${version}"; then
            echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
            echo "$PACKAGE_URL $PACKAGE_NAME"
            echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
            exit 1
        fi
    else
        echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
        echo "${name} build script not available"
        echo "$PACKAGE_URL $PACKAGE_NAME"
        echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
        exit 1
    fi
    cd "$WORKING_DIR"
}

# <module>_DIR is the directory of the installed Python module of the wheel
module_dir() {
    python3 -c "import os, $1; print(os.path.dirname($1.__file__))"
}

install_dep aws-c-common     "$AWS_C_COMMON_VERSION"      a/aws-c-common     "aws-c-common_${AWS_C_COMMON_VERSION#v}_ubi_10.2.sh"
install_dep aws-c-cal        "$AWS_C_CAL_VERSION"         a/aws-c-cal        "aws-c-cal_${AWS_C_CAL_VERSION#v}_ubi_10.2.sh"
install_dep s2n-tls          "$S2N_TLS_VERSION"           s/s2n-tls          "s2n-tls_${S2N_TLS_VERSION#v}_ubi_10.2.sh"
install_dep aws-c-io         "$AWS_C_IO_VERSION"          a/aws-c-io         "aws-c-io_${AWS_C_IO_VERSION#v}_ubi_10.2.sh"
install_dep aws-c-compression "$AWS_C_COMPRESSION_VERSION" a/aws-c-compression "aws-c-compression_${AWS_C_COMPRESSION_VERSION#v}_ubi_10.2.sh"
install_dep aws-c-http       "$AWS_C_HTTP_VERSION"        a/aws-c-http       "aws-c-http_${AWS_C_HTTP_VERSION#v}_ubi_10.2.sh"
install_dep aws-c-sdkutils   "$AWS_C_SDKUTILS_VERSION"    a/aws-c-sdkutils   "aws-c-sdkutils_${AWS_C_SDKUTILS_VERSION#v}_ubi_10.2.sh"
install_dep aws-c-auth       "$AWS_C_AUTH_VERSION"        a/aws-c-auth       "aws-c-auth_${AWS_C_AUTH_VERSION#v}_ubi_10.2.sh"
install_dep aws-checksums    "$AWS_CHECKSUMS_VERSION"     a/aws-checksums    "aws-checksums_${AWS_CHECKSUMS_VERSION#v}_ubi_10.2.sh"

AWS_C_COMMON_DIR=$(module_dir aws_c_common)
AWS_C_CAL_DIR=$(module_dir aws_c_cal)
S2N_TLS_DIR=$(module_dir s2n_tls)
AWS_C_IO_DIR=$(module_dir aws_c_io)
AWS_C_COMPRESSION_DIR=$(module_dir aws_c_compression)
AWS_C_HTTP_DIR=$(module_dir aws_c_http)
AWS_C_SDKUTILS_DIR=$(module_dir aws_c_sdkutils)
AWS_C_AUTH_DIR=$(module_dir aws_c_auth)
AWS_CHECKSUMS_DIR=$(module_dir aws_checksums)

DEP_LIB_PATH="${AWS_C_COMMON_DIR}/lib64:${AWS_C_CAL_DIR}/lib64:${AWS_C_IO_DIR}/lib64:${AWS_C_COMPRESSION_DIR}/lib64:${AWS_C_HTTP_DIR}/lib64:${AWS_C_SDKUTILS_DIR}/lib64:${AWS_C_AUTH_DIR}/lib64:${AWS_CHECKSUMS_DIR}/lib64"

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

# Power uses 64 KiB pages: the part streaming tests use 32/64 KiB buffers, but the stream needs
# at least 2 x page size (128 KiB). The test patch sizes those buffers as max(original, 2 x page size).
PATCH_FILE="${PACKAGE_NAME}_${SCRIPT_PACKAGE_VERSION#v}.patch"
PATCH_PATH="${SCRIPT_PATH}/${PATCH_FILE}"
if [ ! -f "${PATCH_PATH}" ]; then
    PATCH_PATH="${WORKING_DIR}/a/aws-c-s3/${PATCH_FILE}"
fi
if [ ! -f "${PATCH_PATH}" ]; then
    PATCH_PATH="${WORKING_DIR}/${PATCH_FILE}"
    wget -q "https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/a/aws-c-s3/${PATCH_FILE}" -O "${PATCH_PATH}"
fi
if ! git apply "${PATCH_PATH}"; then
    echo "------------------$PACKAGE_NAME:patch_fails---------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Patch_Fails"
    exit 1
fi

mkdir -p local/aws_c_s3
PREFIX="${SOURCE_DIR}/local/aws_c_s3"

# ENABLE_NET_TESTS=OFF: the tests registered as net tests need real S3 buckets and AWS credentials
if ! (cmake -S . -B build_cmake \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_C_FLAGS="${CPU_FLAGS}" \
        -DCMAKE_PREFIX_PATH="${AWS_C_COMMON_DIR};${AWS_C_CAL_DIR};${S2N_TLS_DIR};${AWS_C_IO_DIR};${AWS_C_COMPRESSION_DIR};${AWS_C_HTTP_DIR};${AWS_C_SDKUTILS_DIR};${AWS_C_AUTH_DIR};${AWS_CHECKSUMS_DIR}" \
        -DCMAKE_INSTALL_PREFIX="${PREFIX}" \
        -DCMAKE_INSTALL_LIBDIR=lib64 \
        -DCMAKE_SKIP_BUILD_RPATH=ON \
        -DCMAKE_INSTALL_RPATH='$ORIGIN:$ORIGIN/../../aws_c_common/lib64:$ORIGIN/../../aws_c_cal/lib64:$ORIGIN/../../s2n_tls/lib64:$ORIGIN/../../aws_c_io/lib64:$ORIGIN/../../aws_c_compression/lib64:$ORIGIN/../../aws_c_http/lib64:$ORIGIN/../../aws_c_sdkutils/lib64:$ORIGIN/../../aws_c_auth/lib64:$ORIGIN/../../aws_checksums/lib64' \
        -DBUILD_SHARED_LIBS=ON \
        -DBUILD_TESTING=ON \
        -DENABLE_NET_TESTS=OFF \
      && cmake --build build_cmake -j"$(nproc)" \
      && cmake --install build_cmake); then
    echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
    exit 1
fi

export LD_LIBRARY_PATH="${SOURCE_DIR}/build_cmake:${DEP_LIB_PATH}:${S2N_TLS_DIR}/lib64"
if ! (cd build_cmake && ctest --output-on-failure -j4); then
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
fi

touch local/aws_c_s3/__init__.py

_PYPROJECT_SRC=""
if [ -f "${SCRIPT_PATH}/pyproject.toml" ]; then
    _PYPROJECT_SRC="${SCRIPT_PATH}/pyproject.toml"
elif [ -f "${WORKING_DIR}/a/aws-c-s3/pyproject.toml" ]; then
    _PYPROJECT_SRC="${WORKING_DIR}/a/aws-c-s3/pyproject.toml"
fi

if [ -n "${_PYPROJECT_SRC}" ]; then
    cp "${_PYPROJECT_SRC}" pyproject.toml
else
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/a/aws-c-s3/pyproject.toml
fi
sed -i "s/{PACKAGE_VERSION}/${PACKAGE_VERSION#v}/g" pyproject.toml

if ! python3 -m pip wheel . --no-build-isolation --no-deps -w dist \
   || ! python3 -m pip install --force-reinstall --no-deps dist/aws_c_s3-*.whl; then
    echo "------------------$PACKAGE_NAME:Wheel_build_fails-------------------------------------"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Wheel_Build_Fails"
    exit 1
fi

if ! python3 -c "import os, aws_c_s3; d = os.path.dirname(aws_c_s3.__file__); assert os.path.isfile(os.path.join(d, 'lib64', 'libaws-c-s3.so')); print('aws_c_s3 import OK')"; then
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
fi

# Re-run tests against the installed wheels
AWS_C_S3_WHEEL_DIR=$(module_dir aws_c_s3)
# Dependencies of libaws-c-s3.so must resolve through its RUNPATH, so LD_LIBRARY_PATH is
# left out here; it is set for the test binary below (no RUNPATH)
unset LD_LIBRARY_PATH
ldd "${AWS_C_S3_WHEEL_DIR}/lib64/libaws-c-s3.so" | grep -E 'aws|s2n'
if ldd "${AWS_C_S3_WHEEL_DIR}/lib64/libaws-c-s3.so" | grep -q "not found"; then
    echo "unresolved libraries for libaws-c-s3.so in the wheel"
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
fi
export LD_LIBRARY_PATH="${AWS_C_S3_WHEEL_DIR}/lib64:${DEP_LIB_PATH}:${S2N_TLS_DIR}/lib64"
if ! (cd build_cmake && ctest --output-on-failure -j4); then
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
fi

echo "------------------$PACKAGE_NAME:install_&_test_both_success-------------------------"
echo "$PACKAGE_URL $PACKAGE_NAME"
echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Pass | Both_Install_and_Test_Success"
exit 0
