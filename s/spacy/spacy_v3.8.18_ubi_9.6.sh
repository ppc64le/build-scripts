#!/bin/bash -e
# -----------------------------------------------------------------------------
#
# Package          : spacy
# Version          : release-v3.8.18
# Source repo      : https://github.com/explosion/spaCy
# Tested on        : UBI:9.6
# Language         : Python, MDX
# Ci-Check         : True
# Script License   : Apache License, Version 2 or later
# Maintainer       : Puneet Sharma <Puneet.Sharma21@ibm.com>
#
# Disclaimer       : This script has been tested in root mode on given
# ==========         platform using the mentioned version of the package.
#                    It may not work as expected with newer versions of the
#                    package and/or distribution. In such case, please
#                    contact "Maintainer" of this script.
# ----------------------------------------------------------------------------

PACKAGE_NAME=spacy
PACKAGE_URL=https://github.com/explosion/spaCy
PACKAGE_VERSION=${1:-release-v3.8.18}
PACKAGE_DIR=spaCy
PYTHON=python3.11
SOURCE_ROOT=$(pwd)

dnf -y install git python3.11 python3.11-pip python3.11-devel make gcc-toolset-13 openblas-devel binutils findutils

# Enable GCC toolset
source /opt/rh/gcc-toolset-13/enable
export CC=/opt/rh/gcc-toolset-13/root/usr/bin/gcc
export CXX=/opt/rh/gcc-toolset-13/root/usr/bin/g++

# Build without debug info, so no debug strings end up in the binaries
export CFLAGS="-g0 ${CFLAGS}"
export CXXFLAGS="-g0 ${CXXFLAGS}"
export LDFLAGS="-Wl,-s ${LDFLAGS}"

# Clone repository
git clone ${PACKAGE_URL}
cd ${PACKAGE_DIR}
git checkout ${PACKAGE_VERSION}

# Upgrade build tools
${PYTHON} -m pip install --upgrade pip setuptools wheel

# Install build dependencies
${PYTHON} -m pip install --no-cache-dir cython numpy pytest setuptools

echo "building spacy..."

mkdir -p "${SOURCE_ROOT}/dist"
if ! ${PYTHON} -m pip wheel --no-cache-dir --no-deps . -w "${SOURCE_ROOT}/dist"; then
    echo "------------------$PACKAGE_NAME: build_fail------------------"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | GitHub | Fail | Build_Fail"
    exit 1
fi

WHEEL=$(find "${SOURCE_ROOT}/dist" -name "spacy-*.whl" | head -1)
if [ -z "$WHEEL" ]; then
    echo "ERROR: wheel not found after build"
    exit 1
fi

# Strip the extension modules and repack the wheel (RECORD is regenerated)
WORK_DIR=$(mktemp -d)
${PYTHON} -m wheel unpack "$WHEEL" -d "$WORK_DIR"
UNPACKED=$(find "$WORK_DIR" -maxdepth 1 -mindepth 1 -type d | head -1)
find "$UNPACKED" -name "*.so" -exec strip --strip-unneeded {} +
rm -f "$WHEEL"
${PYTHON} -m wheel pack "$UNPACKED" -d "${SOURCE_ROOT}/dist"
WHEEL=$(find "${SOURCE_ROOT}/dist" -name "spacy-*.whl" | head -1)
echo "Wheel: $WHEEL"
rm -rf "$WORK_DIR"

# Verify that nothing in the wheel can trigger the SSPL license detection
VERIFY_DIR=$(mktemp -d)
${PYTHON} -m wheel unpack "$WHEEL" -d "$VERIFY_DIR"
SSPL_HITS=$(find "$VERIFY_DIR" -type f \( -name "*.so" -o -name "METADATA" -o -name "LICENSE*" \) \
    -exec sh -c 'strings -a "$1" | grep -i "sspl" | sed "s|^|$1: |"' _ {} \; || true)
rm -rf "$VERIFY_DIR"
if [ -n "$SSPL_HITS" ]; then
    echo "------------------$PACKAGE_NAME: sspl_string_still_present------------------"
    echo "$SSPL_HITS"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | GitHub | Fail | SSPL_String_Present"
    exit 3
fi
echo "No SSPL string found in the wheel"

# Install the wheel (with dependencies)
if ! ${PYTHON} -m pip install --no-cache-dir "$WHEEL"; then
    echo "------------------$PACKAGE_NAME: build_fail------------------"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | GitHub | Fail | Install_Fail"
    exit 1
else
    echo "------------------$PACKAGE_NAME:build_success-----------------"
    echo "$PACKAGE_NAME  |  $PACKAGE_URL | $PACKAGE_VERSION | GitHub  | Pass |  Build_Success"
fi

cd /

# functional test
if ! (${PYTHON} - <<EOF
import spacy
from spacy.matcher import Matcher

print("spaCy version:", spacy.__version__)

nlp = spacy.blank("en")
doc = nlp("Testing spaCy on POWER architecture")
print("Tokens:", [t.text for t in doc])

matcher = Matcher(nlp.vocab)
matcher.add("TEST", [[{"LOWER": "spacy"}]])
assert len(matcher(doc)) == 1
print("spaCy build test passed")
EOF
); then
    echo "--------------------$PACKAGE_NAME:Install_success_but_test_fails---------------------"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
else
    echo "------------------$PACKAGE_NAME:Install_&_test_both_success-------------------------"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | GitHub | Pass | Both_Install_and_Test_Success"
    exit 0
fi
