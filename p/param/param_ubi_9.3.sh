#!/bin/bash -e
# -----------------------------------------------------------------------------
#
# Package          : param
# Version          : v2.1.0
# Source repo      : https://github.com/holoviz/param.git
# Tested on        : UBI:9.3
# Language         : Python
# Ci-Check         : True
# Script License   : GNU General Public License v3.0
# Maintainer       : Anumala Rajesh <Anumala.Rajesh@ibm.com>
#
# Disclaimer       : This script has been tested in root mode on given
# ==========         platform using the mentioned version of the package.
#                    It may not work as expected with newer versions of the
#                    package and/or distribution. In such case, please
#                    contact "Maintainer" of this script.
#
# ----------------------------------------------------------------------------

set -ex

PACKAGE_NAME=param
PACKAGE_VERSION=${1:-v2.1.0}
PACKAGE_URL=https://github.com/holoviz/param.git

yum install -y git python3.12 python3.12-devel python3.12-pip gcc-toolset-13 make wget sudo
yum install -y python3-numpy

# -----------------------------------------------------------------------------
# Security Fixes:
# Upgrade core build dependencies to patched, secure versions to eliminate High CVEs
# (GHSA-5rjg-fvgr-3xxf, GHSA-cx63-2mw6-8hw5 in setuptools; GHSA-38jv-5279-wg99 in urllib3)
# -----------------------------------------------------------------------------
python3.12 -m pip install --upgrade "pip>=24.0" "setuptools>=78.1.1" "urllib3>=2.8.0"

# Install test dependencies with compatible pytest-asyncio
python3.12 -m pip install nose pytest tox "pytest-asyncio<0.24.0" --ignore-installed

export PATH=/opt/rh/gcc-toolset-13/root/usr/bin:$PATH

git clone $PACKAGE_URL
cd $PACKAGE_NAME
git checkout $PACKAGE_VERSION

if ! python3.12 -m pip install . ; then
    echo "------------------$PACKAGE_NAME:Install_fails-------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME  |  $PACKAGE_URL | $PACKAGE_VERSION | GitHub | Fail |  Install_Fails"
    exit 1
fi

# Run pytest ignoring asyncio loop deprecation warning
if ! python3.12 -m pytest -o asyncio_default_fixture_loop_scope=function -W default ; then
    echo "------------------$PACKAGE_NAME:Install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME  |  $PACKAGE_URL | $PACKAGE_VERSION | GitHub | Fail |  Install_success_but_test_Fails"
    exit 2
else
    echo "------------------$PACKAGE_NAME:Install_&_test_both_success-------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME  |  $PACKAGE_URL | $PACKAGE_VERSION | GitHub  | Pass |  Both_Install_and_Test_Success"
    exit 0
fi
