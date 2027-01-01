#!/bin/bash -e

# -----------------------------------------------------------------------------
#
# Package          : onnx
# Version          : v1.24.0
# Source repo      : https://github.com/onnx/onnx
# Tested on        : UBI:10.2
# Language         : Python
# Ci-Check         : True
# Script License   : Apache License, Version 2 or later
# Maintainer       : vrushanaik <Vrusha.Naik@ibm.com>
#
# Disclaimer: This script has been tested in root mode on given
# ==========  platform using the mentioned version of the package.
#             It may not work as expected with newer versions of the
#             package and/or distribution. In such case, please
#             contact "Maintainer" of this script.
#
# -----------------------------------------------------------------------------

set -e

PACKAGE_NAME=onnx
PACKAGE_VERSION=${1:-v1.24.0}
PACKAGE_URL=https://github.com/onnx/onnx
CURRENT_DIR=$(pwd)
WHEEL_DIR="${CURRENT_DIR}/wheels"
PYTHON=python3.14

mkdir -p "${WHEEL_DIR}"

# ---------------------------------------------------------------------------
# System dependencies
# (onnx 1.24.0 requires cmake >= 3.26 and a C++17 compiler)
# ---------------------------------------------------------------------------
yum install -y python3.14 python3.14-devel python3.14-pip \
    gcc gcc-c++ make cmake ninja-build git

# ---------------------------------------------------------------------------
# Python dependencies
#
# Build (pyproject.toml [build-system]): scikit-build-core>=0.11, protobuf==6.31.1
# Build (CMake, avoids git fetch):       nanobind (2.15.0 per sbom.cdx.json)
# Runtime (pyproject.toml):              numpy>=1.26, protobuf>=6.31.1, ml_dtypes>=0.5.4
# Tests (tool.cibuildwheel test-requires): pytest, Pillow, packaging
#
# --no-isolation is used for the wheel build, so the build requirements must
# be installed in the environment. protobuf must be exactly 6.31.1.
# ---------------------------------------------------------------------------
${PYTHON} -m pip install --upgrade pip setuptools wheel build
${PYTHON} -m pip install \
    "scikit-build-core>=0.11" \
    "protobuf==6.31.1" \
    "nanobind==2.15.0" \
    "numpy>=1.26" \
    "ml_dtypes>=0.5.4" \
    pytest Pillow packaging

# ---------------------------------------------------------------------------
# Clone source
# ---------------------------------------------------------------------------
cd "${CURRENT_DIR}"
git clone --depth 1 --branch "${PACKAGE_VERSION}" "${PACKAGE_URL}" "${PACKAGE_NAME}"
cd "${PACKAGE_NAME}"

# ---------------------------------------------------------------------------
# Build onnx wheel
#
# CMake fetches protobuf 31.1 and abseil via FetchContent (per sbom.cdx.json),
# so no system protobuf is needed.
# ---------------------------------------------------------------------------
export CMAKE_BUILD_PARALLEL_LEVEL=$(nproc)

if ! ${PYTHON} -m build --wheel --no-isolation --outdir="${WHEEL_DIR}"; then
    echo "------------------$PACKAGE_NAME:Build_fails-------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME  |  $PACKAGE_URL | $PACKAGE_VERSION | GitHub | Fail |  Build_Fails"
    exit 1
fi

# ---------------------------------------------------------------------------
# Install built wheel
# ---------------------------------------------------------------------------
WHL=$(ls "${WHEEL_DIR}"/onnx-*.whl | head -1)
${PYTHON} -m pip install --no-deps --force-reinstall "${WHL}"

# ---------------------------------------------------------------------------
# Run tests
# Use the `pytest` entry point (not `python -m pytest`) so the source tree in
# the current directory does not shadow the installed onnx package.
# ---------------------------------------------------------------------------
if ! pytest tests/python; then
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
