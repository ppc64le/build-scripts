    #!/bin/bash -e
    # -----------------------------------------------------------------------------
    #
    # Package       : aws-sdk-cpp
    # Version       : 1.11.833
    # Source repo   : https://github.com/aws/aws-sdk-cpp
    # Tested on     : UBI 10.2
    # Language      : C++
    # Ci-Check      : True
    # Script License: Apache License, Version 2 or later
    # Maintainer    : Pratik Tonage <Pratik.Tonage@ibm.com>
    #
    # Disclaimer: This script has been tested in root mode on the given
    # ==========  platform using the mentioned version of the package.
    #             It may not work as expected with newer versions of the
    #             package and/or distribution. In such case, please
    #             contact "Maintainer" of this script.
    #
    # -----------------------------------------------------------------------------
    
    PACKAGE_NAME=aws-sdk-cpp
    PACKAGE_DIR=aws-sdk-cpp
    PACKAGE_URL=https://github.com/aws/aws-sdk-cpp
    # Upstream tags have no "v" prefix (1.11.833); accept both forms as $1.
    PACKAGE_VERSION=${1:-1.11.833}
    PACKAGE_TAG=${PACKAGE_VERSION#v}
    WORKING_DIR=$(pwd)
    OS_NAME=$(grep ^PRETTY_NAME /etc/os-release | cut -d= -f2)
    
    # Optional gtest filter for the core unit tests (e.g. to skip tests that need network).
    CORE_TEST_FILTER="${AWS_SDK_CORE_TEST_FILTER:-}"
    
    # ctest tests excluded from the run. These three S3 unit tests fail at EXPECT_TRUE(response.IsSuccess())
    # in S3UnitTests.cpp. They are the only ones that build their own S3TestClient without explicit
    # credentials (the fixture client uses mock credentials).
    CTEST_EXCLUDE='S3UnitTest\.RequestShouldNotIncludeAChecksumIf(NotRequired|NotRequiredWithMD5Header|RequiredWithMD5Header)$'
    
    # Detect CPU generation and set optimization flags accordingly
    if grep -q "POWER10" /proc/cpuinfo 2>/dev/null; then
        CPU_FLAGS="-mcpu=power10 -mtune=power10"
        echo "Detected POWER10 - applying power10 optimization flags"
    else
        CPU_FLAGS=""
        echo "POWER10 not detected - no arch-specific flags applied"
    fi
    
    # Install dependencies (README: headers for libcurl and openssl; zlib for request compression)
    yum install -y --allowerasing \
        wget git cmake make gcc gcc-c++ \
        libcurl-devel openssl-devel zlib-devel \
        pkg-config tar unzip perl-FindBin perl-File-Compare ca-certificates \
        python3 python3-pip python3-devel
    
    export CFLAGS="${CPU_FLAGS}"
    export CXXFLAGS="${CPU_FLAGS}"
    
    gcc --version
    cmake --version
    
    # Clone source (the CRT dependency is the crt/aws-crt-cpp submodule, which has its own submodules)
    rm -rf "$PACKAGE_DIR"
    if ! git clone --branch "$PACKAGE_TAG" "$PACKAGE_URL" "$PACKAGE_DIR"; then
        echo "------------------$PACKAGE_NAME:clone_fails---------------------------------------"
        echo "$PACKAGE_URL $PACKAGE_NAME"
        echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Clone_Fails"
        exit 1
    fi
    cd "$PACKAGE_DIR"
    if ! git submodule update --init --recursive; then
        echo "------------------$PACKAGE_NAME:clone_fails---------------------------------------"
        echo "$PACKAGE_URL $PACKAGE_NAME"
        echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Submodule_Fails"
        exit 1
    fi
    SOURCE_DIR=$(pwd)
    
    INSTALL_PREFIX="${SOURCE_DIR}/local/install_stage"
    mkdir -p "${INSTALL_PREFIX}"
    
    # Upstream builds all ~430 service clients by default, which takes approx. 1hr to build. This is a
    # placeholder subset: As per the package's consumers requirement we can use/set which services they need.
    # Override with AWS_SDK_BUILD_ONLY="s3;dynamodb;..." (semicolon separated); "core" is
    # always built and listed services pull in their dependencies. Set it to "" to build everything.
    # SDK_BUILD_ONLY="${AWS_SDK_BUILD_ONLY-core;s3;dynamodb;sqs;sts}" (-DBUILD_ONLY="${SDK_BUILD_ONLY}")
    
    # Configure, build and install.
    if ! (cmake -S . -B build \
            -DCMAKE_BUILD_TYPE=Release \
            -DCMAKE_INSTALL_PREFIX="${INSTALL_PREFIX}" \
            -DCMAKE_INSTALL_LIBDIR=lib64 \
            -DCMAKE_SKIP_BUILD_RPATH=ON \
            -DCMAKE_C_FLAGS="${CPU_FLAGS}" \
            -DCMAKE_CXX_FLAGS="${CPU_FLAGS}" \
            -DBUILD_SHARED_LIBS=ON \
            -DBUILD_DEPS=ON \
            -DENABLE_TESTING=ON \
            -DAUTORUN_UNIT_TESTS=OFF \
            -DAWS_SDK_WARNINGS_ARE_ERRORS=OFF \
          && cmake --build build -j"$(nproc)" \
          && cmake --install build); then
        echo "------------------$PACKAGE_NAME:install_fails-------------------------------------"
        echo "$PACKAGE_URL $PACKAGE_NAME"
        echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Fails"
        exit 1
    fi
    
    echo "Installed shared libraries:"
    find "${INSTALL_PREFIX}" -name "libaws-cpp-sdk-core.so*" -o -name "libaws-crt-cpp.so*" -o -name "libaws-c-common.so*"
    
    # Runs the upstream unit tests against whatever LD_LIBRARY_PATH currently points to.
    #  - aws-cpp-sdk-core-tests is a plain gtest binary; it reads resource files from its own
    #    directory, so it must run with that directory as cwd.
    #  - the other unit-test projects (s3/dynamodb/sqs) register their tests with ctest.
    #  - the generated per-service "*-gen-tests" binaries are only run by the post-build
    #    autorun step (disabled above), so run them directly.
    #    Integration-test projects register no tests and need AWS credentials, so they are not run.
    run_unit_tests() {
        local core_test
        core_test=$(find "${SOURCE_DIR}/build" -type f -name aws-cpp-sdk-core-tests | head -1)
        if [ -z "${core_test}" ]; then
            echo "ERROR: aws-cpp-sdk-core-tests binary not found"
            return 1
        fi
        (cd "$(dirname "${core_test}")" && "${core_test}" --gtest_brief=1 ${CORE_TEST_FILTER:+--gtest_filter="${CORE_TEST_FILTER}"}) || return 1
    
        local d
        for d in $(find "${SOURCE_DIR}/build/tests" -name CTestTestfile.cmake -printf '%h\n' | sort -u); do
            (cd "$d" && ctest --output-on-failure -j"$(nproc)" -E "${CTEST_EXCLUDE}") || return 1
        done
    
        local t
        for t in $(find "${SOURCE_DIR}/build/generated/tests" -type f -executable -name "*-gen-tests" | sort); do
            echo "Running generated tests: $(basename "$t")"
            (cd "$(dirname "$t")" && "$t" --gtest_brief=1) || return 1
        done
    }
    
    report_test_fail() {
        echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
        echo "$PACKAGE_URL $PACKAGE_NAME"
        echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_success_but_test_Fails"
    }
    
    # Test the build: staged install first, then every build-tree dir that holds a shared
    # library (test-only helper libraries may not be installed).
    BUILD_LIB_DIRS=$(find "${SOURCE_DIR}/build" -name "*.so*" -printf '%h\n' | sort -u | paste -sd:)
    export LD_LIBRARY_PATH="${INSTALL_PREFIX}/lib64:${INSTALL_PREFIX}/lib:${BUILD_LIB_DIRS}"
    if ! run_unit_tests; then
        report_test_fail
        exit 2
    fi
    echo "C++ build and tests passed."
    
    cd "$SOURCE_DIR"
    
    # Prepare the Python wheel package structure (only what this build produced).
    echo "Preparing wheel structure..."
    LOCAL_PKG="${SOURCE_DIR}/local/aws_sdk_cpp"
    mkdir -p "${LOCAL_PKG}/lib64" "${LOCAL_PKG}/include"
    
    # Shared libraries, pkg-config and CMake config files all live under lib64.
    cp -a "${INSTALL_PREFIX}/lib64/." "${LOCAL_PKG}/lib64/"
    if [ -d "${INSTALL_PREFIX}/lib" ]; then
        mkdir -p "${LOCAL_PKG}/lib"
        cp -a "${INSTALL_PREFIX}/lib/." "${LOCAL_PKG}/lib/"
    fi
    cp -a "${INSTALL_PREFIX}/include/." "${LOCAL_PKG}/include/"
    
    # Ensure the Python package has an initializer.
    touch "${LOCAL_PKG}/__init__.py"
    
    # Install Python build tools.
    python3 -m pip install --upgrade pip setuptools wheel build
    
    # Locate the Python project configuration.
    _PYPROJECT_SRC=""
    if [ -n "${BUILD_SCRIPT_PATH:-}" ] && [ -f "$(dirname "$BUILD_SCRIPT_PATH")/pyproject.toml" ]; then
        _PYPROJECT_SRC="$(dirname "$BUILD_SCRIPT_PATH")/pyproject.toml"
    elif [ -f "${WORKING_DIR}/a/aws-sdk-cpp/pyproject.toml" ]; then
        _PYPROJECT_SRC="${WORKING_DIR}/a/aws-sdk-cpp/pyproject.toml"
    fi
    
    if [ -n "${_PYPROJECT_SRC}" ]; then
        cp "${_PYPROJECT_SRC}" "${SOURCE_DIR}/pyproject.toml"
    else
        wget -O "${SOURCE_DIR}/pyproject.toml" \
            https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/a/aws-sdk-cpp/pyproject.toml
    fi
    sed -i "s/{PACKAGE_VERSION}/${PACKAGE_TAG}/g" "${SOURCE_DIR}/pyproject.toml"
    
    # Build the wheel.
    mkdir -p "${WORKING_DIR}/dist"
    if ! python3 -m build --wheel --outdir "${WORKING_DIR}/dist" "${SOURCE_DIR}"; then
        echo "------------------$PACKAGE_NAME:Wheel_build_fails-------------------------------------"
        echo "$PACKAGE_URL $PACKAGE_NAME"
        echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Wheel_Build_Fails"
        exit 1
    fi
    
    cd "${WORKING_DIR}"
    
    WHEEL_FILE=$(find "${WORKING_DIR}/dist" -name "aws_sdk_cpp-*.whl" | head -1)
    if [ -z "${WHEEL_FILE}" ]; then
        echo "ERROR: Expected aws_sdk_cpp wheel was not produced"
        echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Wheel_Not_Found"
        exit 1
    fi
    echo "Wheel created: ${WHEEL_FILE}"
    
    # Install the wheel in an isolated venv.
    rm -rf /tmp/aws-sdk-cpp-test-env
    python3 -m venv /tmp/aws-sdk-cpp-test-env
    source /tmp/aws-sdk-cpp-test-env/bin/activate
    python3 -m pip install --upgrade pip
    if ! pip install --force-reinstall --no-deps "${WHEEL_FILE}"; then
        echo "------------------$PACKAGE_NAME:Wheel_install_fails-----------------------------------"
        deactivate || true
        echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Wheel_Install_Fails"
        exit 1
    fi
    
    # Smoke test: package version matches, and the installed wheel ships the SDK core library,
    # the CRT C++ library and the C common library. Run from /tmp so Python imports the
    # installed wheel, not the source tree.
    echo "Running Python wheel smoke test..."
    cd /tmp
    if ! python3 -c "
    import glob, os
    from importlib.metadata import version
    import aws_sdk_cpp
    
    assert version('aws-sdk-cpp') == '${PACKAGE_TAG}', 'Package version mismatch'
    d = os.path.dirname(aws_sdk_cpp.__file__)
    for lib in ('libaws-cpp-sdk-core.so', 'libaws-crt-cpp.so', 'libaws-c-common.so'):
        assert glob.glob(os.path.join(d, 'lib64', lib + '*')) or glob.glob(os.path.join(d, 'lib', lib + '*')), 'missing ' + lib + ' in wheel'
    assert os.path.isfile(os.path.join(d, 'include', 'aws', 'core', 'VersionConfig.h')), 'missing headers in wheel'
    print('aws_sdk_cpp import OK')
    "; then
        report_test_fail
        cd "$WORKING_DIR"
        deactivate || true
        exit 2
    fi
    
# Wheel test: re-run the upstream tests, now against the libraries from the installed wheel.
# The wheel libraries are first in LD_LIBRARY_PATH so all SDK and CRT libraries resolve from
# the wheel. Test-only scaffolding directories under build/tests (which hold test utilities like
# libaws_test_main.so and libtesting-resources.so that are never packaged) are appended at the end.
WHEEL_LIB_DIR=$(python3 -c "import os, aws_sdk_cpp; print(os.path.dirname(aws_sdk_cpp.__file__))")
TEST_LIB_DIRS=$(find "${SOURCE_DIR}/build/tests" -name "*.so*" -printf '%h\n' | sort -u | paste -sd:)
export LD_LIBRARY_PATH="${WHEEL_LIB_DIR}/lib64:${WHEEL_LIB_DIR}/lib${TEST_LIB_DIRS:+:${TEST_LIB_DIRS}}"
cd "${SOURCE_DIR}"
if ! run_unit_tests; then
    report_test_fail
    cd "$WORKING_DIR"
    deactivate || true
    exit 2
fi
    
    cd "$WORKING_DIR"
    deactivate
    
    echo "------------------$PACKAGE_NAME:Install_&_test_both_success-------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Pass | Both_Install_and_Test_Success"
    
    exit 0
    
