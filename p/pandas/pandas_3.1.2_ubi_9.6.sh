#!/bin/bash -e
# -----------------------------------------------------------------------------
#
# Package       : pandas
# Version       : v3.1.2
# Source repo   : https://github.com/pandas-dev/pandas.git
# Tested on     : UBI:9.6
# Language      : Python, C, Cython, HTML
# Ci-Check  : True
# Script License: Apache License, Version 2 or later
# Maintainer    : Sakshi Jain <sakshi.jain16@ibm.com>
#
# Disclaimer: This script has been tested in root mode on given
# ==========  platform using the mentioned version of the package.
#             It may not work as expected with newer versions of the
#             package and/or distribution. In such case, please
#             contact "Maintainer" of this script.
#
# -----------------------------------------------------------------------------
PACKAGE_NAME=pandas
PACKAGE_VERSION=${1:-v3.1.2}
PACKAGE_URL=https://github.com/pandas-dev/pandas.git
PACKAGE_DIR=pandas
CURRENT_DIR="${PWD}"
WHEEL_DIR="${CURRENT_DIR}/wheels"

mkdir -p "$WHEEL_DIR"

# Install system dependencies including SQLite and LZMA libraries
yum install -y git gcc gcc-c++ python3.12 python3.12-pip python3.12-devel \
    gzip tar make wget xz cmake yum-utils openssl-devel \
    bzip2-devel bzip2 zip unzip libffi-devel zlib-devel autoconf \
    automake libtool cargo pkgconf-pkg-config.ppc64le info.ppc64le fontconfig.ppc64le \
    fontconfig-devel.ppc64le sqlite-devel \
    gcc-toolset-13 gcc-toolset-13-gcc gcc-toolset-13-gcc-c++

# pandas 3.1.2 requires C++20, which the default UBI 9 gcc 11 does not fully support
source /opt/rh/gcc-toolset-13/enable
gcc --version

# pandas' meson.build runs generate_version.py with the first "python3" on PATH (find_program('python3')).
# On UBI 9 that is the system Python 3.9, which has none of the build packages (e.g. versioneer)
# installed for Python 3.12, so make python3 point to Python 3.12 (no more yum/dnf calls after this).
ln -sf /usr/bin/python3.12 /usr/bin/python3

# Clone the pandas repository and checkout the required version
git clone $PACKAGE_URL
cd $PACKAGE_DIR/
git checkout $PACKAGE_VERSION

# Initialize and update submodules
git submodule update --init --recursive

# Install dependencies
python3.12 -m pip install --upgrade pip
python3.12 -m pip install pytest hypothesis build meson meson-python
python3.12 -m pip install cython
python3.12 -m pip install --upgrade --force-reinstall setuptools
python3.12 -m pip install --upgrade six
python3.12 -m pip install patchelf==0.14.5
python3.12 -m pip install oldest-supported-numpy==2022.8.16
python3.12 -m pip install ninja
python3.12 -m pip install versioneer[toml]
# pandas 3.1.2 build needs meson-python>=0.19 and meson>=1.2.3, so they are not pinned to older versions.
# numpy 2.4.6 supports Python 3.11-3.14; pandas excludes numpy 2.5.0 as a build dependency (GH#66086)
python3.12 -m pip install numpy==2.4.6

# Install pandas package
if ! (python3.12 -m pip install .); then
     echo "------------------$PACKAGE_NAME:Install_fails-------------------------------------"
     echo "$PACKAGE_URL $PACKAGE_NAME"
     echo "$PACKAGE_NAME  |  $PACKAGE_URL | $PACKAGE_VERSION | Python $PYTHON_VERSION | GitHub | Fail | Install_Fails"
     exit 1
fi

# Create pandas wheel - same approach as numpy
if ! python3.12 -m build --wheel --no-isolation --outdir="$CURRENT_DIR/"; then
        echo "============ Wheel Creation Failed for Python $PYTHON_VERSION (without isolation) ================="
        echo "Attempting to build with isolation..."

        if ! python3.12 -m build --wheel --outdir="$CURRENT_DIR/"; then
            echo "============ Wheel Creation Failed for Python $PYTHON_VERSION ================="
        fi
fi

cd ..

# Test pandas package
if ! (python3.12 -c "import pandas; print(pandas.__version__)"); then
    echo "------------------$PACKAGE_NAME:Install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME  |  $PACKAGE_URL | $PACKAGE_VERSION | Python $PYTHON_VERSION | GitHub | Fail | Install_Success_But_Test_Fails"
    exit 2
else
   echo "------------------$PACKAGE_NAME:Install_and_test_success---------------------------"
   echo "$PACKAGE_URL $PACKAGE_NAME"
   echo "$PACKAGE_NAME  |  $PACKAGE_URL | $PACKAGE_VERSION | Python $PYTHON_VERSION | GitHub | Pass | Install_and_Test_Success"
   exit 0
fi
