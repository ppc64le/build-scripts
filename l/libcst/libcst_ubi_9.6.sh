#!/bin/bash -e
# -----------------------------------------------------------------------------
#
# Package       : libcst
# Version       : v1.9.0
# Source repo   : https://github.com/Instagram/LibCST
# Tested on     : UBI:9.6
# Language      : Python
# Ci-Check  : True
# Script License: MIT License
# Maintainer    : vrushanaik <Vrusha.Naik@ibm.com>
#
# Disclaimer: This script has been tested in root mode on given
# ==========  platform using the mentioned version of the package.
#             It may not work as expected with newer versions of the
#             package and/or distribution. In such case, please
#             contact "Maintainer" of this script.
#
# ----------------------------------------------------------------------------

set -ex

# Variables
PACKAGE_NAME=libcst
PACKAGE_VERSION=${1:-v1.9.0}
PACKAGE_URL=https://github.com/Instagram/LibCST
PACKAGE_DIR=LibCST

# Install dependencies
yum install -y git python3 python3-devel gcc-toolset-13 make wget sudo cargo rust
python3 -m pip install --upgrade pip
python3 -m pip install setuptools wheel setuptools-rust pytest hypothesis pyyaml hypothesmith black

export PATH=/opt/rh/gcc-toolset-13/root/usr/bin:$PATH
export LD_LIBRARY_PATH=/opt/rh/gcc-toolset-13/root/usr/lib64:$LD_LIBRARY_PATH

OS_NAME=$(grep ^PRETTY_NAME /etc/os-release | cut -d= -f2)
SOURCE=Github

# Clone repository
if [ -d "$PACKAGE_DIR" ]; then
    cd "$PACKAGE_DIR" || exit
else
    if ! git clone "$PACKAGE_URL" "$PACKAGE_DIR"; then
        echo "------------------$PACKAGE_NAME:clone_fails---------------------------------------"
        echo "$PACKAGE_URL $PACKAGE_NAME"
        echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | $SOURCE | Fail | Clone_Fails"
        exit 1
    fi
    cd "$PACKAGE_DIR" || exit
    git checkout "$PACKAGE_VERSION" || exit
fi

# Install the package
if ! python3 -m pip install -e .; then
    echo "------------------$PACKAGE_NAME:install_fails------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | $SOURCE | Fail | Install_Failed"
    exit 1
fi

# ------------------ Test Execution Block ------------------

test_status=1  # 0 = success, non-zero = failure

echo "Running pytest..."
if python3 -m pytest \
    --ignore=libcst/codegen/tests/test_codegen_clean.py \
    --ignore=libcst/metadata/tests/test_type_inference_provider.py \
    -k "not test_codemod_formatter_error_input"; then
    test_status=0
else
    test_status=$?
fi

# Final test result output
if [ $test_status -eq 0 ]; then
    echo "------------------$PACKAGE_NAME:install_and_test_both_success-------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | $SOURCE | Pass | Both_Install_and_Test_Success"
    exit 0
else
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | $SOURCE | Fail | Install_success_but_test_Fails"
    exit 2
fi
