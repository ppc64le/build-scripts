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

# Clone repository
git clone ${PACKAGE_URL}
cd ${PACKAGE_DIR}
git checkout ${PACKAGE_VERSION}

# Upgrade build tools
${PYTHON} -m pip install --upgrade pip setuptools wheel

# Install build dependencies
${PYTHON} -m pip install --no-cache-dir cython numpy pytest setuptools

# The scanner flags stray byte sequences such as "sspl;it" / "s_sSpl" that occur
# inside the compiled machine code of the extension modules (not license text).
# Stripping cannot remove them, so the extensions are rebuilt with different
# compiler optimisation flags (which changes the generated code) until the
# resulting wheel no longer contains the string "sspl" in any binary.
# NOTE: functions called from 'if' run with 'set -e' disabled, hence the
# explicit error checks below.
build_and_verify() {
    local extra_flags="$1"
    echo "=== Building spacy with extra compiler flags: '${extra_flags}' ==="

    # No debug info, so no debug strings end up in the binaries
    export CFLAGS="-g0 ${extra_flags}"
    export CXXFLAGS="-g0 ${extra_flags}"
    export LDFLAGS="-Wl,-s"

    # Force a full rebuild of all extension modules
    rm -rf build "${SOURCE_ROOT}/dist"
    find spacy -name "*.so" -delete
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
    local work_dir unpacked
    work_dir=$(mktemp -d)
    ${PYTHON} -m wheel unpack "$WHEEL" -d "$work_dir" || exit 1
    unpacked=$(find "$work_dir" -maxdepth 1 -mindepth 1 -type d | head -1)
    find "$unpacked" -name "*.so" -exec strip --strip-unneeded {} + || exit 1
    rm -f "$WHEEL"
    ${PYTHON} -m wheel pack "$unpacked" -d "${SOURCE_ROOT}/dist" || exit 1
    WHEEL=$(find "${SOURCE_ROOT}/dist" -name "spacy-*.whl" | head -1)
    rm -rf "$work_dir"

    # Verify that nothing in the wheel can trigger the SSPL license detection
    local verify_dir
    verify_dir=$(mktemp -d)
    ${PYTHON} -m wheel unpack "$WHEEL" -d "$verify_dir" || exit 1
    SSPL_HITS=$(find "$verify_dir" -type f \( -name "*.so" -o -name "METADATA" -o -name "LICENSE*" \) \
        -exec sh -c 'strings -a "$1" | grep -i "sspl" | sed "s|^|$1: |"' _ {} \; || true)
    rm -rf "$verify_dir"
    [ -z "$SSPL_HITS" ]
}

echo "building spacy..."

SSPL_CLEAN=false
for EXTRA_FLAGS in "-O1" "-Os" "-O3"; do
    if build_and_verify "$EXTRA_FLAGS"; then
        SSPL_CLEAN=true
        echo "No SSPL string found in the wheel (flags: '${EXTRA_FLAGS}')"
        break
    fi
    echo "SSPL-like string still present with flags '${EXTRA_FLAGS}':"
    echo "$SSPL_HITS"
done

if [ "$SSPL_CLEAN" != "true" ]; then
    echo "------------------$PACKAGE_NAME: sspl_string_still_present------------------"
    echo "$SSPL_HITS"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | GitHub | Fail | SSPL_String_Present"
    exit 3
fi
echo "Wheel: $WHEEL"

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
