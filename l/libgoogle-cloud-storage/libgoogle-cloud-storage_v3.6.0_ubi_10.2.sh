#!/bin/bash -e
# -----------------------------------------------------------------------------
#
# Package       : libgoogle-cloud-storage
# Version       : v3.6.0
# Source repo   : https://github.com/googleapis/google-cloud-cpp
# Tested on     : UBI:10.2
# Language      : C++
# Ci-Check      : True
# Script License: Apache License, Version 2 or later
# Maintainer    : Shivender Singh <shivender.singh2@ibm.com>
#
# Disclaimer: This script has been tested in root mode on the given
# ==========  platform using the mentioned version of the package.
#             It may not work as expected with newer versions of the
#             package and/or distribution. In such case, please
#             contact "Maintainer" of this script.
#
# -----------------------------------------------------------------------------

PACKAGE_NAME=libgoogle-cloud-storage
PACKAGE_DIR=google-cloud-cpp
SCRIPT_PACKAGE_VERSION=v3.6.0
PACKAGE_VERSION=${1:-${SCRIPT_PACKAGE_VERSION}}
PACKAGE_URL=https://github.com/googleapis/google-cloud-cpp
WORKING_DIR=$(pwd)
# Resolve the script's own directory now, before any cd (a relative $0 breaks after cd)
SCRIPT_DIR=$(dirname "$(realpath "$0")")
OS_NAME=$(grep ^PRETTY_NAME /etc/os-release | cut -d= -f2)

# Test dependency versions
JSON_VERSION=${JSON_VERSION:-v3.12.0}
JSON_SCRIPT=json_ubi_10.2.sh
OPENTELEMETRY_CPP_VERSION=${OPENTELEMETRY_CPP_VERSION:-v1.27.0}
OPENTELEMETRY_CPP_SCRIPT=opentelemetry-cpp_ubi_10.2.sh

IBM_WHEELS_ARGS="--only-binary=:all: --index-url https://wheels.developerfirst.ibm.com/ppc64le/linux/+simple/ --trusted-host wheels.developerfirst.ibm.com"

# Detect CPU generation and set optimization flags accordingly
if grep -q "POWER10" /proc/cpuinfo 2>/dev/null; then
    CPU_FLAGS="-mcpu=power10 -mtune=power10"
    echo "Detected POWER10 — applying power10 optimization flags"
else
    CPU_FLAGS=""
    echo "POWER10 not detected — no arch-specific flags applied"
fi

# Install dependencies
yum install -y --allowerasing \
    wget \
    git \
    cmake \
    make \
    gcc \
    gcc-c++ \
    openssl-devel \
    libcurl-devel \
    zlib-devel \
    python3 \
    python3-pip

# Apply CPU optimization flags
export CFLAGS="${CPU_FLAGS}"
export CXXFLAGS="${CPU_FLAGS}"

gcc --version
cmake --version

# Dependencies are IBM Power wheels already, so they are used in place via CMAKE_PREFIX_PATH (no extraction into /usr/local).
# Wheel names are not Python import names, so each wheel's root is located from pip metadata, not by importing.
# libprotobuf is listed first: it bundles the newer Abseil (2505) that protobuf/gRPC were built with, and CMake must find that one.
DEP_WHEELS="libprotobuf grpc_cpp abseil_cpp c_ares re2"
LOCATE_WHEELS='
import os, sys
import importlib.metadata as md
prefixes, libdirs, rpaths = [], [], []
for name in sys.argv[1:]:
    dist = md.distribution(name)
    for f in dist.files:
        i = next((n for n, p in enumerate(f.parts) if p in ("include", "lib", "lib64", "bin")), None)
        if i is not None:
            break
    else:
        sys.exit(name + ": no include/lib files found in wheel")
    base = str(dist.locate_file(""))
    prefix = os.path.normpath(os.path.join(base, *f.parts[:i]))
    prefixes.append(prefix)
    for sub in ("lib64", "lib"):
        d = os.path.join(prefix, sub)
        if os.path.isdir(d):
            libdirs.append(d)
            rpaths.append("$ORIGIN/../../" + os.path.relpath(d, base))
print(";".join(prefixes), ":".join(libdirs), ":".join(rpaths))'

# Download and install the dependency wheels, exit if any is not found
if ! python3 -m pip install --no-deps ${IBM_WHEELS_ARGS} ${DEP_WHEELS} \
   || ! DEP_INFO=$(python3 -c "${LOCATE_WHEELS}" ${DEP_WHEELS}); then
    echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
    exit 1
fi
read -r DEP_PREFIXES DEP_LIBS DEP_RPATH <<< "${DEP_INFO}"
DEP_BINS=$(echo "${DEP_PREFIXES}" | sed 's#;#/bin:#g;s#$#/bin#')
export PATH="${DEP_BINS}:${PATH}"
export LD_LIBRARY_PATH="${DEP_LIBS}:${LD_LIBRARY_PATH:-}"
ldconfig
export CMAKE_PREFIX_PATH="${DEP_PREFIXES};/usr/local;/usr/local/lib64/cmake;/usr/local/lib/cmake;/usr/local/share/cmake"

# 1) Install the json wheel from the IBM DevFirst wheel index
echo "-------------------Installing json from DevFirst portal----------------------"
if python3 -m pip install --no-deps ${IBM_WHEELS_ARGS} "json==${JSON_VERSION#v}" 2>/dev/null \
   && JSON_WHEEL_INFO=$(python3 -c "${LOCATE_WHEELS}" json 2>/dev/null); then
    echo "json wheel installed from DevFirst"
    read -r JSON_PREFIX _ _ <<< "${JSON_WHEEL_INFO}"
    export CMAKE_PREFIX_PATH="${JSON_PREFIX};${CMAKE_PREFIX_PATH}"
# 2) Else build it with the existing json build script
elif mkdir -p "${WORKING_DIR}/json_build" && cd "${WORKING_DIR}/json_build" \
     && wget -q "https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/j/json/${JSON_SCRIPT}"; then
    echo "json wheel not on DevFirst, building with ${JSON_SCRIPT}"
    if ! bash "${JSON_SCRIPT}" "${JSON_VERSION}"; then
        echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
        echo "$PACKAGE_URL $PACKAGE_NAME"
        echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
        exit 1
    fi
    cd "${WORKING_DIR}"
    JSON_PREFIX=$(find / -path "*/local/nlohmann_json/share/cmake/nlohmann_json/nlohmann_jsonConfig.cmake" 2>/dev/null | head -1)
    if [ -n "${JSON_PREFIX}" ]; then
        JSON_PREFIX=$(dirname "$(dirname "$(dirname "$(dirname "${JSON_PREFIX}")")")")
        export CMAKE_PREFIX_PATH="${JSON_PREFIX};${CMAKE_PREFIX_PATH}"
    fi
    if [ -z "${JSON_PREFIX}" ]; then
        echo "ERROR: nlohmann_jsonConfig.cmake not found"
        exit 1
    fi
else
    echo "Failed to download ${JSON_SCRIPT}"
    exit 1
fi

# 1) Install the opentelemetry-cpp wheel from the IBM DevFirst wheel index
echo "-------------------Installing opentelemetry-cpp from DevFirst portal----------------------"
if python3 -m pip install --no-deps ${IBM_WHEELS_ARGS} "opentelemetry_cpp==${OPENTELEMETRY_CPP_VERSION#v}" 2>/dev/null \
   && OTEL_WHEEL_INFO=$(python3 -c "${LOCATE_WHEELS}" opentelemetry_cpp 2>/dev/null); then
    echo "opentelemetry-cpp wheel installed from DevFirst"
    read -r OTEL_PREFIX _ _ <<< "${OTEL_WHEEL_INFO}"
    OTEL_DIR=$(dirname "$(find "${OTEL_PREFIX}" -name "opentelemetry-cpp-config.cmake" 2>/dev/null | head -1)")
    export OPENTELEMETRY_CPP_DIR="${OTEL_DIR}"
    export CMAKE_PREFIX_PATH="${OPENTELEMETRY_CPP_DIR};${CMAKE_PREFIX_PATH}"
# 2) Else build it with the existing opentelemetry-cpp build script
elif mkdir -p "${WORKING_DIR}/otel_build" && cd "${WORKING_DIR}/otel_build" \
     && wget -q "https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/o/opentelemetry-cpp/${OPENTELEMETRY_CPP_SCRIPT}"; then
    echo "opentelemetry-cpp wheel not on DevFirst, building with ${OPENTELEMETRY_CPP_SCRIPT}"
    if ! bash "${OPENTELEMETRY_CPP_SCRIPT}" "${OPENTELEMETRY_CPP_VERSION}"; then
        echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
        echo "$PACKAGE_URL $PACKAGE_NAME"
        echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
        exit 1
    fi
    cd "${WORKING_DIR}"
    OTEL_DIR=$(dirname "$(find / \
        -path "*/local/opentelemetry_cpp/lib64/cmake/opentelemetry-cpp/opentelemetry-cpp-config.cmake" \
        2>/dev/null | head -1)")
    export OPENTELEMETRY_CPP_DIR="${OTEL_DIR}"
    export CMAKE_PREFIX_PATH="${OPENTELEMETRY_CPP_DIR};${CMAKE_PREFIX_PATH}"
    if [ -z "${OPENTELEMETRY_CPP_DIR}" ] || [ ! -f "${OPENTELEMETRY_CPP_DIR}/opentelemetry-cpp-config.cmake" ]; then
        echo "ERROR: opentelemetry-cpp-config.cmake not found"
        exit 1
    fi
else
    echo "Failed to download ${OPENTELEMETRY_CPP_SCRIPT}"
    exit 1
fi

# Clone source
rm -rf "$PACKAGE_DIR"
if ! git clone --depth 1 --branch "$PACKAGE_VERSION" "$PACKAGE_URL" "$PACKAGE_DIR"; then
    echo "------------------$PACKAGE_NAME:clone_fails---------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Clone_Fails"
    exit 1
fi
cd "$PACKAGE_DIR"
echo "Resolved commit: $(git rev-parse HEAD)"
SOURCE_DIR=$(pwd)

# Local prefix used for wheel packaging
mkdir -p local/libgoogle_cloud_storage
PREFIX="${SOURCE_DIR}/local/libgoogle_cloud_storage"

# Build and install google-cloud-cpp storage components (storage + storage_grpc)
if ! (cmake -S . -B build \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_CXX_FLAGS="${CPU_FLAGS}" \
        -DCMAKE_PREFIX_PATH="${CMAKE_PREFIX_PATH}" \
        -DCMAKE_INSTALL_PREFIX="${PREFIX}" \
        -DCMAKE_INSTALL_LIBDIR=lib64 \
        -DCMAKE_INSTALL_RPATH="\$ORIGIN:${DEP_RPATH}" \
        -Dopentelemetry-cpp_DIR="${OPENTELEMETRY_CPP_DIR}" \
        -DBUILD_SHARED_LIBS=ON \
        -DBUILD_TESTING=ON \
        -DGOOGLE_CLOUD_CPP_ENABLE_EXAMPLES=OFF \
        -DGOOGLE_CLOUD_CPP_ENABLE_WERROR=OFF \
        -DGOOGLE_CLOUD_CPP_ENABLE_GRPC=ON \
        -DGOOGLE_CLOUD_CPP_ENABLE_REST=ON \
        -DGOOGLE_CLOUD_CPP_ENABLE="storage,storage_grpc" \
      && cmake --build build -j"$(nproc)" \
      && cmake --install build); then
    echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
    exit 1
fi

# Copy OpenTelemetry libraries and headers into PREFIX so libgoogle_cloud_storage wheel is self-contained
OTEL_PREFIX=$(dirname "$(dirname "$(dirname "${OPENTELEMETRY_CPP_DIR}")")")
if [ -d "${OTEL_PREFIX}/lib64" ]; then
    cp -d "${OTEL_PREFIX}/lib64"/libopentelemetry*.so* "${PREFIX}/lib64/" 2>/dev/null || true
fi
if [ -d "${OTEL_PREFIX}/include/opentelemetry" ]; then
    cp -rf "${OTEL_PREFIX}/include/opentelemetry" "${PREFIX}/include/" 2>/dev/null || true
fi
if [ -d "${JSON_PREFIX}/include/nlohmann" ]; then
    cp -rf "${JSON_PREFIX}/include/nlohmann" "${PREFIX}/include/" 2>/dev/null || true
fi

# Test the build (run unit tests, skip integration / emulator / benchmark tests that need network or credentials)
export LD_LIBRARY_PATH="${PREFIX}/lib64:${LD_LIBRARY_PATH}"

if ! (cd build && ctest --output-on-failure -j"$(nproc)" \
        -R "^storage_" \
        -LE "integration-test|integration-test-emulator|integration-test-production|integration-test-gha|quickstart" \
        -E "integration|emulator|benchmark|samples|quickstart"); then
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
fi

# Create __init__.py so setuptools recognises local/libgoogle_cloud_storage as a Python package
touch local/libgoogle_cloud_storage/__init__.py

# Build Python wheel
python3 -m pip install --upgrade setuptools wheel

# Locate pyproject.toml — try two known repo-relative paths before wget:
_PYPROJECT_SRC=""
if [ -n "${BUILD_SCRIPT_PATH:-}" ] && [ -f "$(dirname "$BUILD_SCRIPT_PATH")/pyproject.toml" ]; then
    _PYPROJECT_SRC="$(dirname "$BUILD_SCRIPT_PATH")/pyproject.toml"
elif [ -f "${SCRIPT_DIR}/pyproject.toml" ]; then
    _PYPROJECT_SRC="${SCRIPT_DIR}/pyproject.toml"
elif [ -f "${WORKING_DIR}/l/libgoogle-cloud-storage/pyproject.toml" ]; then
    _PYPROJECT_SRC="${WORKING_DIR}/l/libgoogle-cloud-storage/pyproject.toml"
fi

if [ -n "${_PYPROJECT_SRC}" ]; then
    cp "${_PYPROJECT_SRC}" pyproject.toml
else
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/l/libgoogle-cloud-storage/pyproject.toml
fi
sed -i "s/{PACKAGE_VERSION}/${PACKAGE_VERSION#v}/g" pyproject.toml

if ! python3 -m pip wheel . --no-build-isolation --no-deps -w dist; then
    echo "------------------$PACKAGE_NAME:Wheel_build_fails-------------------------------------"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Wheel_Build_Fails"
    exit 1
fi
cp dist/libgoogle_cloud_storage-*.whl "${WORKING_DIR}/"

# Install the wheel (and its dependency wheels) into a clean venv
rm -rf "${WORKING_DIR}/venv"
python3 -m pip install --upgrade virtualenv 2>/dev/null || true
python3 -m venv "${WORKING_DIR}/venv" 2>/dev/null || python3 -m virtualenv "${WORKING_DIR}/venv" 2>/dev/null || true
VENV_PYTHON=$(find "${WORKING_DIR}/venv" -name "python3" -o -name "python" 2>/dev/null | grep -E '/bin/python3?$' | head -1)
[ -n "${VENV_PYTHON}" ] && [ -x "${VENV_PYTHON}" ] || VENV_PYTHON="python3"

if ! "${VENV_PYTHON}" -m pip install ${IBM_WHEELS_ARGS} --no-deps dist/libgoogle_cloud_storage-*.whl ${DEP_WHEELS}; then
    echo "------------------$PACKAGE_NAME:Wheel_build_fails-------------------------------------"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Wheel_Build_Fails"
    exit 1
fi

# Smoke test: the installed wheel is importable and ships the shared libraries
if ! "${VENV_PYTHON}" -c "import os, glob, libgoogle_cloud_storage; d = os.path.dirname(libgoogle_cloud_storage.__file__); assert glob.glob(os.path.join(d, 'lib64', 'libgoogle_cloud_cpp_storage.so*')); assert glob.glob(os.path.join(d, 'lib64', 'libgoogle_cloud_cpp_common.so*')); assert glob.glob(os.path.join(d, 'lib64', 'libopentelemetry_common.so*')); assert os.path.isfile(os.path.join(d, 'include', 'google', 'cloud', 'storage', 'client.h')); print('libgoogle_cloud_storage import OK')"; then
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
fi

# Test the wheel: run the same upstream storage unit tests again, now against the libraries from the venv-installed wheels
cd "$SOURCE_DIR"
VENV_INFO=$("${VENV_PYTHON}" -c "${LOCATE_WHEELS}" libgoogle_cloud_storage ${DEP_WHEELS})
read -r _ VENV_LIBS _ <<< "${VENV_INFO}"
export LD_LIBRARY_PATH="${VENV_LIBS}:${LD_LIBRARY_PATH:-}"
if ! (cd build && ctest --output-on-failure -j"$(nproc)" \
        -R "^storage_" \
        -LE "integration-test|integration-test-emulator|integration-test-production|integration-test-gha|quickstart" \
        -E "integration|emulator|benchmark|samples|quickstart"); then
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_success_but_test_Fails"
    exit 2
fi

echo "------------------$PACKAGE_NAME:install_&_test_both_success-------------------------"
echo "$PACKAGE_URL $PACKAGE_NAME"
echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Pass | Both_Install_and_Test_Success"

exit 0
