#!/bin/bash -e
# -----------------------------------------------------------------------------
#
# Package       : aws-c-mqtt
# Version       : v0.16.0
# Source repo   : https://github.com/awslabs/aws-c-mqtt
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
# -----------------------------------------------------------------------------

PACKAGE_NAME=aws-c-mqtt
PACKAGE_DIR=aws-c-mqtt
SCRIPT_PACKAGE_VERSION=v0.16.0
PACKAGE_VERSION=${1:-${SCRIPT_PACKAGE_VERSION}}
PACKAGE_URL=https://github.com/awslabs/aws-c-mqtt
WORKING_DIR=$(pwd)
SCRIPT_PATH=$(dirname "$(realpath "$0")")
OS_NAME=$(grep ^PRETTY_NAME /etc/os-release | cut -d= -f2)

# Dependency versions
AWS_C_COMMON_VERSION=v0.14.0
AWS_C_CAL_VERSION=v0.9.14
AWS_C_IO_VERSION=v0.26.3
AWS_C_COMPRESSION_VERSION=v0.3.2
AWS_C_HTTP_VERSION=v0.11.0
S2N_TLS_VERSION=v1.7.4

export INDEX_URL_DEVPY="https://wheels.developerfirst.ibm.com/ppc64le/linux/+simple"

# Detect CPU generation and set optimization flags accordingly
if grep -iq "POWER10" /proc/cpuinfo || lscpu | grep -iq "POWER10"; then
    CPU_FLAGS="-mcpu=power10 -mtune=power10"
    echo "Detected POWER10 -- applying power10 optimization flags"
else
    CPU_FLAGS=""
    echo "POWER10 not detected -- no arch-specific flags applied"
fi

yum install -y --disablerepo='rhel-*' \
    wget git cmake make gcc gcc-c++ \
    openssl openssl-devel libxml2-devel zlib-devel \
    python3 python3-pip python3-devel pkg-config \
    perl

export CFLAGS="${CPU_FLAGS}"
export CXXFLAGS="${CPU_FLAGS}"

python3 -m pip install --upgrade pip setuptools wheel

# -----------------------------------------------------------------------------
# Helper function: install dependency wheel from DevFirst or build via script
# -----------------------------------------------------------------------------
install_or_build_dep() {
    local dep_name="$1"
    local dep_ver="$2"
    local dep_subdir="${3:-a}"
    local ver_num="${dep_ver#v}"
    local script_name="${dep_name}_${ver_num}_ubi_10.2.sh"

    echo "-------------------Installing ${dep_name}----------------------"
    if python3 -m pip show "${dep_name}" 2>/dev/null | grep -q "^Version: ${ver_num}$"; then
        echo "${dep_name} wheel already installed"
    elif python3 -m pip install --only-binary="${dep_name}" "${dep_name}==${ver_num}" --index-url "${INDEX_URL_DEVPY}"; then
        echo "${dep_name} wheel installed from DevFirst"
    elif wget -q "https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/${dep_subdir}/${dep_name}/${script_name}"; then
        echo "${dep_name} wheel not on DevFirst, building with ${script_name}"
        if ! bash "${script_name}" "${dep_ver}"; then
            echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
            echo "$PACKAGE_URL $PACKAGE_NAME"
            echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
            exit 1
        fi
    else
        echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
        echo "${dep_name} build script not available"
        echo "$PACKAGE_URL $PACKAGE_NAME"
        echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
        exit 1
    fi
    cd "$WORKING_DIR"
}

# Building required Dependencies
install_or_build_dep "aws-c-common" "${AWS_C_COMMON_VERSION}" "a"
install_or_build_dep "aws-c-cal" "${AWS_C_CAL_VERSION}" "a"
install_or_build_dep "aws-c-io" "${AWS_C_IO_VERSION}" "a"
install_or_build_dep "aws-c-compression" "${AWS_C_COMPRESSION_VERSION}" "a"
install_or_build_dep "aws-c-http" "${AWS_C_HTTP_VERSION}" "a"
install_or_build_dep "s2n-tls" "${S2N_TLS_VERSION}" "s"

AWS_C_COMMON_DIR=$(python3 -c "import os, aws_c_common; print(os.path.dirname(aws_c_common.__file__))")
AWS_C_CAL_DIR=$(python3 -c "import os, aws_c_cal; print(os.path.dirname(aws_c_cal.__file__))")
S2N_TLS_DIR=$(python3 -c "import os, s2n_tls; print(os.path.dirname(s2n_tls.__file__))")
AWS_C_IO_DIR=$(python3 -c "import os, aws_c_io; print(os.path.dirname(aws_c_io.__file__))")
AWS_C_COMPRESSION_DIR=$(python3 -c "import os, aws_c_compression; print(os.path.dirname(aws_c_compression.__file__))")
AWS_C_HTTP_DIR=$(python3 -c "import os, aws_c_http; print(os.path.dirname(aws_c_http.__file__))")

# Export dependency library search path once for all test runs
export LD_LIBRARY_PATH="${AWS_C_COMMON_DIR}/lib64:${AWS_C_CAL_DIR}/lib64:${S2N_TLS_DIR}/lib64:${AWS_C_IO_DIR}/lib64:${AWS_C_COMPRESSION_DIR}/lib64:${AWS_C_HTTP_DIR}/lib64"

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

mkdir -p local/aws_c_mqtt
PREFIX="${SOURCE_DIR}/local/aws_c_mqtt"

if ! (cmake -S . -B build_cmake \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_C_FLAGS="${CPU_FLAGS}" \
        -DCMAKE_PREFIX_PATH="${AWS_C_COMMON_DIR};${AWS_C_CAL_DIR};${S2N_TLS_DIR};${AWS_C_IO_DIR};${AWS_C_COMPRESSION_DIR};${AWS_C_HTTP_DIR}" \
        -DCMAKE_INSTALL_PREFIX="${PREFIX}" \
        -DCMAKE_INSTALL_LIBDIR=lib64 \
        -DCMAKE_SKIP_BUILD_RPATH=ON \
        -DCMAKE_INSTALL_RPATH='$ORIGIN:$ORIGIN/../../aws_c_common/lib64:$ORIGIN/../../aws_c_cal/lib64:$ORIGIN/../../s2n_tls/lib64:$ORIGIN/../../aws_c_io/lib64:$ORIGIN/../../aws_c_compression/lib64:$ORIGIN/../../aws_c_http/lib64' \
        -DBUILD_SHARED_LIBS=ON \
        -DBUILD_TESTING=ON \
      && cmake --build build_cmake -j"$(nproc)" \
      && cmake --install build_cmake); then
    echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
    exit 1
fi

if ! (cd build_cmake && LD_LIBRARY_PATH="${SOURCE_DIR}/build_cmake:${LD_LIBRARY_PATH}" ctest --output-on-failure -j4); then
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
fi

touch local/aws_c_mqtt/__init__.py

# Prefer a local pyproject.toml (not yet committed upstream); fall back to GitHub
_PYPROJECT_SRC=""
if [ -f "${SCRIPT_PATH}/pyproject.toml" ]; then
    _PYPROJECT_SRC="${SCRIPT_PATH}/pyproject.toml"
elif [ -f "${WORKING_DIR}/pyproject.toml" ]; then
    _PYPROJECT_SRC="${WORKING_DIR}/pyproject.toml"
elif [ -f "${WORKING_DIR}/a/aws-c-mqtt/pyproject.toml" ]; then
    _PYPROJECT_SRC="${WORKING_DIR}/a/aws-c-mqtt/pyproject.toml"
fi

if [ -n "${_PYPROJECT_SRC}" ]; then
    cp "${_PYPROJECT_SRC}" pyproject.toml
elif ! wget -q -O pyproject.toml https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/a/aws-c-mqtt/pyproject.toml; then
    echo "pyproject.toml not found locally or on GitHub"
    echo "------------------$PACKAGE_NAME:Wheel_build_fails-------------------------------------"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Wheel_Build_Fails"
    exit 1
fi
sed -i "s/{PACKAGE_VERSION}/${PACKAGE_VERSION#v}/g" pyproject.toml

if ! python3 -m pip wheel . --no-build-isolation --no-deps -w dist \
   || ! python3 -m pip install --force-reinstall --no-deps dist/aws_c_mqtt-*.whl; then
    echo "------------------$PACKAGE_NAME:Wheel_build_fails-------------------------------------"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Wheel_Build_Fails"
    exit 1
fi

if ! python3 -c "import os, aws_c_mqtt; d = os.path.dirname(aws_c_mqtt.__file__); assert os.path.isfile(os.path.join(d, 'lib64', 'libaws-c-mqtt.so')); print('aws_c_mqtt import OK')"; then
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
fi

# Test the wheel: run the same upstream tests again, now against the libraries from the wheel
AWS_C_MQTT_WHEEL_DIR=$(python3 -c "import os, aws_c_mqtt; print(os.path.dirname(aws_c_mqtt.__file__))")
ldd "${AWS_C_MQTT_WHEEL_DIR}/lib64/libaws-c-mqtt.so" | grep -E 'aws|s2n'
if ldd "${AWS_C_MQTT_WHEEL_DIR}/lib64/libaws-c-mqtt.so" | grep -q "not found"; then
    echo "unresolved libraries for libaws-c-mqtt.so in the wheel"
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
fi
if ! (cd build_cmake && LD_LIBRARY_PATH="${AWS_C_MQTT_WHEEL_DIR}/lib64:${LD_LIBRARY_PATH}" ctest --output-on-failure -j4); then
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
fi

echo "------------------$PACKAGE_NAME:install_&_test_both_success-------------------------"
echo "$PACKAGE_URL $PACKAGE_NAME"
echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Pass | Both_Install_and_Test_Success"
exit 0
