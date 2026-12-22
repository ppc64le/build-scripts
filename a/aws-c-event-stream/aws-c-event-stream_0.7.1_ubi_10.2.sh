#!/bin/bash -e
# -----------------------------------------------------------------------------
#
# Package       : aws-c-event-stream
# Version       : v0.7.1
# Source repo   : https://github.com/awslabs/aws-c-event-stream
# Tested on     : UBI 10.2
# Language      : C
# Ci-Check      : True
# Script License: Apache License, Version 2 or later
# Maintainer    : Pratik Tonage <Pratik.Tonage@ibm.com>
#
# Disclaimer: This script has been tested in root mode on given
# ==========  platform using the mentioned version of the package.
#             It may not work as expected with newer versions of the
#             package and/or distribution. In such case, please
#             contact "Maintainer" of this script.
# -----------------------------------------------------------------------------

PACKAGE_NAME=aws-c-event-stream
PACKAGE_DIR=aws-c-event-stream
SCRIPT_PACKAGE_VERSION=v0.7.1
PACKAGE_VERSION=${1:-${SCRIPT_PACKAGE_VERSION}}
PACKAGE_URL=https://github.com/awslabs/aws-c-event-stream
WORKING_DIR=$(pwd)
OS_NAME=$(grep ^PRETTY_NAME /etc/os-release | cut -d= -f2)

# Dependency versions
AWS_C_COMMON_VERSION=v0.14.0
AWS_C_COMMON_SCRIPT=aws-c-common_${AWS_C_COMMON_VERSION#v}_ubi_10.2.sh
AWS_CHECKSUMS_VERSION=v0.2.10
AWS_CHECKSUMS_SCRIPT=aws-checksums_${AWS_CHECKSUMS_VERSION#v}_ubi_10.2.sh
AWS_C_CAL_VERSION=v0.9.14
AWS_C_CAL_SCRIPT=aws-c-cal_${AWS_C_CAL_VERSION#v}_ubi_10.2.sh
AWS_C_IO_VERSION=v0.26.3
AWS_C_IO_SCRIPT=aws-c-io_${AWS_C_IO_VERSION#v}_ubi_10.2.sh
S2N_TLS_VERSION=v1.7.4
S2N_TLS_SCRIPT=s2n-tls_${S2N_TLS_VERSION#v}_ubi_10.2.sh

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

# Building required Dependencies

echo "-------------------Installing aws-c-common----------------------"
if python3 -m pip show aws-c-common 2>/dev/null | grep -q "^Version: ${AWS_C_COMMON_VERSION#v}$"; then
    echo "aws-c-common wheel already installed"
elif python3 -m pip install --only-binary=aws-c-common "aws-c-common==${AWS_C_COMMON_VERSION#v}" --index-url "${INDEX_URL_DEVPY}"; then
    echo "aws-c-common wheel installed from DevFirst"
elif wget -q "https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/a/aws-c-common/${AWS_C_COMMON_SCRIPT}"; then
    echo "aws-c-common wheel not on DevFirst, building with ${AWS_C_COMMON_SCRIPT}"
    if ! bash "${AWS_C_COMMON_SCRIPT}" "$AWS_C_COMMON_VERSION"; then
        echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
        echo "$PACKAGE_URL $PACKAGE_NAME"
        echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
        exit 1
    fi
else
    echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
    echo "aws-c-common build script not available"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
    exit 1
fi
cd "$WORKING_DIR"
AWS_C_COMMON_DIR=$(python3 -c "import os, aws_c_common; print(os.path.dirname(aws_c_common.__file__))")

echo "-------------------Installing aws-checksums----------------------"
if python3 -m pip show aws-checksums 2>/dev/null | grep -q "^Version: ${AWS_CHECKSUMS_VERSION#v}$"; then
    echo "aws-checksums wheel already installed"
elif python3 -m pip install --only-binary=aws-checksums "aws-checksums==${AWS_CHECKSUMS_VERSION#v}" --index-url "${INDEX_URL_DEVPY}"; then
    echo "aws-checksums wheel installed from DevFirst"
elif wget -q "https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/a/aws-checksums/${AWS_CHECKSUMS_SCRIPT}"; then
    echo "aws-checksums wheel not on DevFirst, building with ${AWS_CHECKSUMS_SCRIPT}"
    if ! bash "${AWS_CHECKSUMS_SCRIPT}" "$AWS_CHECKSUMS_VERSION"; then
        echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
        echo "$PACKAGE_URL $PACKAGE_NAME"
        echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
        exit 1
    fi
else
    echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
    echo "aws-checksums build script not available"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
    exit 1
fi
cd "$WORKING_DIR"
AWS_CHECKSUMS_DIR=$(python3 -c "import os, aws_checksums; print(os.path.dirname(aws_checksums.__file__))")

echo "-------------------Installing aws-c-cal----------------------"
if python3 -m pip show aws-c-cal 2>/dev/null | grep -q "^Version: ${AWS_C_CAL_VERSION#v}$"; then
    echo "aws-c-cal wheel already installed"
elif python3 -m pip install --only-binary=aws-c-cal "aws-c-cal==${AWS_C_CAL_VERSION#v}" --index-url "${INDEX_URL_DEVPY}"; then
    echo "aws-c-cal wheel installed from DevFirst"
elif wget -q "https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/a/aws-c-cal/${AWS_C_CAL_SCRIPT}"; then
    echo "aws-c-cal wheel not on DevFirst, building with ${AWS_C_CAL_SCRIPT}"
    if ! bash "${AWS_C_CAL_SCRIPT}" "$AWS_C_CAL_VERSION"; then
        echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
        echo "$PACKAGE_URL $PACKAGE_NAME"
        echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
        exit 1
    fi
else
    echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
    echo "aws-c-cal build script not available"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
    exit 1
fi
cd "$WORKING_DIR"
AWS_C_CAL_DIR=$(python3 -c "import os, aws_c_cal; print(os.path.dirname(aws_c_cal.__file__))")

echo "-------------------Installing s2n-tls----------------------"
if python3 -m pip show s2n-tls 2>/dev/null | grep -q "^Version: ${S2N_TLS_VERSION#v}$"; then
    echo "s2n-tls wheel already installed"
elif python3 -m pip install --only-binary=s2n-tls "s2n-tls==${S2N_TLS_VERSION#v}" --index-url "${INDEX_URL_DEVPY}"; then
    echo "s2n-tls wheel installed from DevFirst"
elif wget -q "https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/s/s2n-tls/${S2N_TLS_SCRIPT}"; then
    echo "s2n-tls wheel not on DevFirst, building with ${S2N_TLS_SCRIPT}"
    if ! bash "${S2N_TLS_SCRIPT}" "$S2N_TLS_VERSION"; then
        echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
        echo "$PACKAGE_URL $PACKAGE_NAME"
        echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
        exit 1
    fi
else
    echo "------------------$PACKAGE_NAME:install_fails (s2n-tls not available)----------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
    exit 1
fi

cd "$WORKING_DIR"
S2N_TLS_DIR=$(python3 -c "import os, s2n_tls; print(os.path.dirname(s2n_tls.__file__))")

echo "-------------------Installing aws-c-io----------------------"
if python3 -m pip show aws-c-io 2>/dev/null | grep -q "^Version: ${AWS_C_IO_VERSION#v}$"; then
    echo "aws-c-io wheel already installed"
elif python3 -m pip install --only-binary=aws-c-io "aws-c-io==${AWS_C_IO_VERSION#v}" --index-url "${INDEX_URL_DEVPY}"; then
    echo "aws-c-io wheel installed from DevFirst"
elif wget -q "https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/a/aws-c-io/${AWS_C_IO_SCRIPT}"; then
    echo "aws-c-io wheel not on DevFirst, building with ${AWS_C_IO_SCRIPT}"
    if ! bash "${AWS_C_IO_SCRIPT}" "$AWS_C_IO_VERSION"; then
        echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
        echo "$PACKAGE_URL $PACKAGE_NAME"
        echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
        exit 1
    fi
else
    echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
    echo "aws-c-io build script not available"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
    exit 1
fi
cd "$WORKING_DIR"
AWS_C_IO_DIR=$(python3 -c "import os, aws_c_io; print(os.path.dirname(aws_c_io.__file__))")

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

mkdir -p local/aws_c_event_stream
PREFIX="${SOURCE_DIR}/local/aws_c_event_stream"

if ! (cmake -S . -B build_cmake \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_C_FLAGS="${CPU_FLAGS}" \
        -DCMAKE_PREFIX_PATH="${AWS_C_COMMON_DIR};${AWS_CHECKSUMS_DIR};${AWS_C_CAL_DIR};${S2N_TLS_DIR};${AWS_C_IO_DIR}" \
        -DCMAKE_INSTALL_PREFIX="${PREFIX}" \
        -DCMAKE_INSTALL_LIBDIR=lib64 \
        -DCMAKE_SKIP_BUILD_RPATH=ON \
        -DCMAKE_INSTALL_RPATH='$ORIGIN:$ORIGIN/../../aws_c_common/lib64:$ORIGIN/../../aws_checksums/lib64:$ORIGIN/../../aws_c_cal/lib64:$ORIGIN/../../s2n_tls/lib64:$ORIGIN/../../aws_c_io/lib64' \
        -DBUILD_SHARED_LIBS=ON \
        -DBUILD_TESTING=ON \
      && cmake --build build_cmake -j"$(nproc)" \
      && cmake --install build_cmake); then
    echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
    exit 1
fi

export LD_LIBRARY_PATH="${SOURCE_DIR}/build_cmake:${AWS_C_COMMON_DIR}/lib64:${AWS_CHECKSUMS_DIR}/lib64:${AWS_C_CAL_DIR}/lib64:${S2N_TLS_DIR}/lib64:${AWS_C_IO_DIR}/lib64"
if ! (cd build_cmake && ctest --output-on-failure -j4); then
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
fi

touch local/aws_c_event_stream/__init__.py

_PYPROJECT_SRC=""
SCRIPT_PATH=$(dirname "$(realpath "$0")")
if [ -f "${SCRIPT_PATH}/pyproject.toml" ]; then
    _PYPROJECT_SRC="${SCRIPT_PATH}/pyproject.toml"
elif [ -f "${WORKING_DIR}/a/aws-c-event-stream/pyproject.toml" ]; then
    _PYPROJECT_SRC="${WORKING_DIR}/a/aws-c-event-stream/pyproject.toml"
fi

if [ -n "${_PYPROJECT_SRC}" ]; then
    cp "${_PYPROJECT_SRC}" pyproject.toml
else
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/a/aws-c-event-stream/pyproject.toml
fi
sed -i "s/{PACKAGE_VERSION}/${PACKAGE_VERSION#v}/g" pyproject.toml

if ! python3 -m pip wheel . --no-build-isolation --no-deps -w dist \
   || ! python3 -m pip install --force-reinstall --no-deps dist/aws_c_event_stream-*.whl; then
    echo "------------------$PACKAGE_NAME:Wheel_build_fails-------------------------------------"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Wheel_Build_Fails"
    exit 1
fi

if ! python3 -c "import os, aws_c_event_stream; d = os.path.dirname(aws_c_event_stream.__file__); assert os.path.isfile(os.path.join(d, 'lib64', 'libaws-c-event-stream.so')); print('aws_c_event_stream import OK')"; then
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
fi

# Test the wheel: run the same upstream tests again, now against the libraries from the
# installed aws_c_event_stream wheel and its dependency wheels
AWS_C_EVENT_STREAM_WHEEL_DIR=$(python3 -c "import os, aws_c_event_stream; print(os.path.dirname(aws_c_event_stream.__file__))")
export LD_LIBRARY_PATH="${AWS_C_EVENT_STREAM_WHEEL_DIR}/lib64:${AWS_C_COMMON_DIR}/lib64:${AWS_CHECKSUMS_DIR}/lib64:${AWS_C_CAL_DIR}/lib64:${AWS_C_IO_DIR}/lib64:${S2N_TLS_DIR}/lib64"
ldd "${AWS_C_EVENT_STREAM_WHEEL_DIR}/lib64/libaws-c-event-stream.so" | grep -E 'aws|s2n'
if ldd "${AWS_C_EVENT_STREAM_WHEEL_DIR}/lib64/libaws-c-event-stream.so" | grep -q "not found"; then
    echo "unresolved libraries for libaws-c-event-stream.so in the wheel"
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
fi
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

