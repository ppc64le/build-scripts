#!/bin/bash
# -----------------------------------------------------------------------------
#
# Package       : bitsandbytes
# Version       : 0.50.2
# Source repo   : https://github.com/bitsandbytes-foundation/bitsandbytes
# Tested on     : UBI: 9.8
# Language      : Python, C++
# Ci-Check      : True
# Script License: Apache License, Version 2 or later
# Maintainer    : Saloni Bhosale <Saloni.Bhosale@ibm.com>
#
# Disclaimer: This script has been tested in root mode on given
# ==========  platform using the mentioned version of the package.
#             It may not work as expected with newer versions of the
#             package and/or distribution. In such case, please
#             contact "Maintainer" of this script.
#
# -----------------------------------------------------------------------------

set -ex

PACKAGE_NAME=bitsandbytes
PACKAGE_VERSION=${1:-0.50.2}
PACKAGE_URL=https://github.com/bitsandbytes-foundation/bitsandbytes
IBM_INDEX=https://wheels.developerfirst.ibm.com/ppc64le/linux

# Install dependencies
dnf install -y \
    git \
    gcc \
    gcc-c++ \
    make \
    cmake \
    ninja-build \
    python3.11 \
    python3.11-pip \
    python3.11-devel \
    procps-ng

python3.11 -m pip install --upgrade \
    pip \
    "setuptools>=77.0.3" \
    wheel \
    build \
    scikit-build-core \
    "trove-classifiers>=2025.8.6.13"

git clone $PACKAGE_URL
cd $PACKAGE_NAME

git checkout $PACKAGE_VERSION

cmake -DCOMPUTE_BACKEND=cpu .

cmake --build . --config Release

# Install bitsandbytes (editable) with test extras
if ! python3.11 -m pip install --prefer-binary \
    --extra-index-url $IBM_INDEX \
    -e ".[test]" -v; then
    echo "------------------$PACKAGE_NAME:build_fails---------------------"
    echo "$PACKAGE_VERSION $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_VERSION | GitHub | Fail | Build_Fails"
    exit 1
fi

# Validation
if ! python3.11 -m pytest --durations=100; then
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_VERSION | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
else
    echo "------------------$PACKAGE_NAME:install_and_test_success-------------------------"
    echo "$PACKAGE_VERSION $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_VERSION | GitHub | Pass | Install_and_Test_Success"
    exit 0
fi
