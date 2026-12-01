#!/bin/bash -e
# -----------------------------------------------------------------------------
#
# Package       : litellm
# Version       : v1.111.0
# Source repo   : https://github.com/BerriAI/litellm
# Tested on     : UBI:9.8
# Language      : Python
# Ci-Check      : True
# Script License: Apache License, Version 2 or later
# Maintainer    : Amit Kumar <amit.kumar282@ibm.com>
#
# Disclaimer: This script has been tested in root mode on given
# ==========  platform using the mentioned version of the package.
#             It may not work as expected with newer versions of the
#             package and/or distribution. In such case, please
#             contact "Maintainer" of this script.
#
# ----------------------------------------------------------------------------

PACKAGE_NAME="litellm"
SCRIPT_PACKAGE_VERSION="v1.111.0"
PACKAGE_VERSION=${1:-${SCRIPT_PACKAGE_VERSION}}
PACKAGE_URL="https://github.com/BerriAI/litellm"
PACKAGE_DIR="litellm"
BUILD_HOME=$(pwd)
SCRIPT_PATH=$(dirname "$(realpath "$0")")

# IBM ppc64le wheel index — fallback for missing PyPI binary wheels
IBM_WHEEL_INDEX="https://wheels.developerfirst.ibm.com/ppc64le/linux"

echo "Building ${PACKAGE_NAME} ${PACKAGE_VERSION}"

# ---------------------------------------------------------------------------
# 1. System dependencies
# ---------------------------------------------------------------------------
echo "Installing dependencies..."
dnf install -y --allowerasing git gcc gcc-c++ gcc-toolset-13 make cmake \
    python3.12 python3.12-pip python3.12-devel \
    libsndfile openssl openssl-devel libffi libffi-devel \
    sqlite sqlite-devel pkgconf-pkg-config wget

# Activate gcc-toolset-13 for newer GCC (required by Rust/maturin on UBI 9.8)
source /opt/rh/gcc-toolset-13/enable

# ---------------------------------------------------------------------------
# 2. Rust toolchain (required by litellm Rust extension and C-extension deps)
# ---------------------------------------------------------------------------
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal
export PATH="$HOME/.cargo/bin:$PATH"
rustc --version
cargo --version

# ---------------------------------------------------------------------------
# 3. Create a virtualenv 
# ---------------------------------------------------------------------------
python3.12 -m pip install --upgrade pip
python3.12 -m venv "${BUILD_HOME}/venv"
source "${BUILD_HOME}/venv/bin/activate"

# Install build tools inside the venv
if ! pip install --upgrade pip setuptools wheel build cffi "maturin==1.15.0"; then
    echo "------------------${PACKAGE_NAME}:build_requirements_install_fails------------------"
    exit 1
fi

# ---------------------------------------------------------------------------
# 4. Clone and checkout
# ---------------------------------------------------------------------------
rm -rf "${PACKAGE_DIR}"
if ! git clone "${PACKAGE_URL}" "${PACKAGE_DIR}"; then
    echo "------------------${PACKAGE_NAME}:clone_fails---------------------------------------"
    exit 1
fi
cd "${PACKAGE_DIR}"
git checkout "${PACKAGE_VERSION}"
git submodule update --init --depth 1

# ---------------------------------------------------------------------------
# 5. Apply watsonx pass-through patch
# ---------------------------------------------------------------------------
PATCH_FILE="${PACKAGE_NAME}_${PACKAGE_VERSION}_ubi_9.8.patch"
if [ -f "${SCRIPT_PATH}/${PATCH_FILE}" ]; then
    if ! git apply --check "${SCRIPT_PATH}/${PATCH_FILE}" 2>/dev/null; then
        echo "------------------${PACKAGE_NAME}:patch_fails---------------------------------------"
        echo "Patch ${PATCH_FILE} does not apply cleanly."
        exit 1
    fi
    git apply "${SCRIPT_PATH}/${PATCH_FILE}"
    echo "Patch ${PATCH_FILE} applied successfully."
else
    echo "WARNING: ${PATCH_FILE} not found alongside script — skipping watsonx patch."
fi

# ---------------------------------------------------------------------------
# 6. Build + install litellm
# ---------------------------------------------------------------------------
if ! pip install -e . --no-build-isolation; then
    echo "------------------${PACKAGE_NAME}:install_fails-------------------------------------"
    exit 1
fi

cd "${BUILD_HOME}"

# ---------------------------------------------------------------------------
# 7. Install runtime / test dependencies
# ---------------------------------------------------------------------------
pip install numpy pynacl uvloop orjson polars-runtime-32 \
    --index-url "${IBM_WHEEL_INDEX}" \
    --extra-index-url https://pypi.org/simple

# Test / proxy extras
if ! pip install \
    pytest pytest-asyncio pytest-timeout pytest-socket respx websockets \
    "litellm[proxy]"; then
    echo "------------------${PACKAGE_NAME}:test_requirements_install_fails------------------"
    exit 1
fi

# ---------------------------------------------------------------------------
# 8. Run tests
# ---------------------------------------------------------------------------
echo "=== Running Tests ==="

# 8a. Quick import / version check
if ! python -c "import importlib.metadata; print('litellm version:', importlib.metadata.version('litellm'))"; then
    echo "------------------${PACKAGE_NAME}:import_check_fails---------------------------------------"
    exit 2
fi

# 8b. Upstream unit tests — avoids tests requiring live API keys / services
cd "${PACKAGE_DIR}"
python -m pytest \
    tests/unit/test_filter_out_litellm_params.py \
    tests/unit/test_model_cost_aliases.py \
    tests/unit/test_count_tokens_public_api.py \
    tests/unit/test_cost_calculator.py \
    tests/unit/test_exception_mapping_request_attribute.py \
    -v \
    --timeout=60 \
    -k "not test_extract_cache" \
    -x

TEST_EXIT=$?
cd "${BUILD_HOME}"

if [ "${TEST_EXIT}" -ne 0 ]; then
    echo "------------------${PACKAGE_NAME}:install_success_but_test_fails---------------------"
    exit 2
fi

echo "------------------${PACKAGE_NAME}:install_&_test_both_success-------------------------"
exit 0
