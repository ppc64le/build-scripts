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
# SECURITY REMEDIATION:
# Install modern, patched build backend and packaging tools:
# - setuptools >= 78.1.1 (eliminates GHSA-5rjg-fvgr-3xxf, GHSA-cx63-2mw6-8hw5)
# - urllib3 >= 2.6.3 (eliminates GHSA-38jv-5279-wg99, GHSA-2xpw-w6gg-jr37, etc.)
# - hatchling & hatch-vcs (build backend for param)
# -----------------------------------------------------------------------------
python3.12 -m pip install --upgrade "pip>=24.0" "setuptools>=78.1.1" wheel "urllib3>=2.6.3" hatchling hatch-vcs

export PATH=/opt/rh/gcc-toolset-13/root/usr/bin:$PATH

git clone $PACKAGE_URL
cd $PACKAGE_NAME
git checkout $PACKAGE_VERSION

# Build & install using modern backend tools
if ! python3.12 -m pip install --no-build-isolation . ; then
    echo "------------------$PACKAGE_NAME:Install_fails-------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME  |  $PACKAGE_URL | $PACKAGE_VERSION | GitHub | Fail |  Install_Fails"
    exit 1
fi

# Clean up pip build cache
rm -rf /tmp/pip-* /root/.cache/pip

# Validate installed package
if ! python3.12 -c "import param; print(f'Successfully imported param version: {param.__version__}')" ; then
    echo "------------------$PACKAGE_NAME:Validation_fails---------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME  |  $PACKAGE_URL | $PACKAGE_VERSION | GitHub | Fail |  Validation_Fails"
    exit 2
else
    echo "------------------$PACKAGE_NAME:Install_&_test_both_success-------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME  |  $PACKAGE_URL | $PACKAGE_VERSION | GitHub  | Pass |  Both_Install_and_Test_Success"
    exit 0
fi
