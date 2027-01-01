#!/bin/bash -e
# -----------------------------------------------------------------------------
#
# Package       : tensorflow
# Version       : v2.22.0
# Source repo   : https://github.com/tensorflow/tensorflow
# Tested on     : UBI 10.2
# Language      : C, Python, C++
# Ci-Check      : False
# Script License: Apache License 2.0
# Maintainer    : Veenious D Geevarghese <Veenious.Geevarghese@ibm.com>
#
# Disclaimer: This script has been tested in root mode on given
# ==========  platform using the mentioned version of the package.
#             It may not work as expected with newer versions of the
#             package and/or distribution. In such case, please
#             contact "Maintainer" of this script.
#
# ----------------------------------------------------------------------------

set -ex 

PACKAGE_NAME=tensorflow
SCRIPT_PACKAGE_VERSION=v2.22.0
PACKAGE_VERSION=${1:-${SCRIPT_PACKAGE_VERSION}}
PACKAGE_URL=https://github.com/tensorflow/tensorflow
# DevFirst index provides pre-built ppc64le wheels for openblas, hdf5, abseil-cpp, h5py, ml_dtypes, numpy, etc.
export INDEX_URL_DEVPY=${INDEX_URL_DEVPY:-https://wheels.developerfirst.ibm.com/ppc64le/linux/+simple}
CURRENT_DIR=$(pwd)
SCRIPT_PATH=$(dirname "$(realpath "$0")")
PACKAGE_DIR=tensorflow
PATCH_FILE=tensorflow_2.22.0.patch

BAZEL_VERSION=7.7.0
BAZEL_BOOTSTRAP_VERSION=7.4.1

# install core dependencies
yum install -y wget python3 python3-pip python3-devel gcc-toolset-15 gcc-toolset-15-gcc gcc-toolset-15-binutils gcc-toolset-15-binutils-devel gcc-toolset-15-gcc-c++ git make cmake binutils which findutils diffutils patch file vim-common libjpeg-turbo-devel

yum install -y libffi-devel openssl-devel sqlite-devel zip unzip rsync

export PATH=/opt/rh/gcc-toolset-15/root/usr/bin:$PATH
export LD_LIBRARY_PATH=/opt/rh/gcc-toolset-15/root/usr/lib64:${LD_LIBRARY_PATH:-}
gcc --version

export GCC_HOME=/opt/rh/gcc-toolset-15/root/usr
export CC=$GCC_HOME/bin/gcc
export CXX=$GCC_HOME/bin/g++

OS_NAME=$(cat /etc/os-release | grep ^PRETTY_NAME | cut -d= -f2)

PYTHON_BIN=${PYTHON_BIN:-$(command -v python3 || command -v python)}
$PYTHON_BIN -m pip install --upgrade pip

INSTALL_ROOT="/install-deps"
mkdir -p $INSTALL_ROOT

for package in tensorflow ; do
    mkdir -p ${INSTALL_ROOT}/${package}
    export "${package^^}_PREFIX=${INSTALL_ROOT}/${package}"
    echo "Exported ${package^^}_PREFIX=${INSTALL_ROOT}/${package}"
done

$PYTHON_BIN -m pip install cython setuptools wheel ninja

yum install -y java-21-openjdk-devel java-21-openjdk java-21-openjdk-headless
export JAVA_HOME=/usr/lib/jvm/java-21-openjdk
export PATH=$PATH:$JAVA_HOME/bin

# installing patchelf from source
cd $CURRENT_DIR
yum install -y git autoconf automake libtool make
if command -v patchelf >/dev/null 2>&1; then
    echo "patchelf already installed"
elif [ -f "${CURRENT_DIR}/patchelf/src/patchelf" ]; then
    cp "${CURRENT_DIR}/patchelf/src/patchelf" /usr/local/bin/patchelf
    ln -sf /usr/local/bin/patchelf /usr/bin/patchelf
else
    rm -rf patchelf
    git clone https://github.com/NixOS/patchelf.git
    cd patchelf
    ./bootstrap.sh
    ./configure
    make
    make install
    ln -sf /usr/local/bin/patchelf /usr/bin/patchelf
fi
echo "-----------------------------------------------------Installed patchelf-----------------------------------------------------"

# Install openblas, hdf5, h5py, abseil-cpp, ml_dtypes from DevFirst wheels (manylinux_2_34, compatible with UBI 10.2)
cd $CURRENT_DIR
yum install -y zlib-ng-compat zlib-ng-compat-devel

# numpy and h5py versions that have ppc64le wheels on DevFirst for each interpreter
PY_MINOR=$($PYTHON_BIN -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")
case "${PY_MINOR}" in
    3.12) NUMPY_VERSION=2.0.2; H5PY_VERSION=3.13.0 ;;
    3.13) NUMPY_VERSION=2.2.6; H5PY_VERSION=3.15.1 ;;
    3.14) NUMPY_VERSION=2.4.4; H5PY_VERSION=3.15.1 ;;
    *) echo "Unsupported Python version: ${PY_MINOR}"; exit 1 ;;
esac

echo "Installing Numpy and DevFirst dependencies"
$PYTHON_BIN -m pip install numpy==${NUMPY_VERSION} --extra-index-url ${INDEX_URL_DEVPY}

$PYTHON_BIN -m pip install --no-deps --index-url ${INDEX_URL_DEVPY} openblas==0.3.29 hdf5==1.12.1 abseil-cpp==20240116.2
$PYTHON_BIN -m pip install --no-deps --index-url ${INDEX_URL_DEVPY} h5py==${H5PY_VERSION} ml_dtypes==0.5.4

# The wheels unpack into site-packages (system or virtualenv); point the prefixes there
PY_SITE_DIRS=$($PYTHON_BIN -c "import sysconfig; print(' '.join({sysconfig.get_path('purelib'), sysconfig.get_path('platlib')}))")
OPENBLAS_PREFIX=$(find /usr/local/lib /usr/local/lib64 ${PY_SITE_DIRS} -maxdepth 3 -type d -path '*/site-packages/openblas' 2>/dev/null | head -1)
HDF5_PREFIX=$(find /usr/local/lib /usr/local/lib64 ${PY_SITE_DIRS} -maxdepth 3 -type d -path '*/site-packages/hdf5' 2>/dev/null | head -1)
ABSEIL_PREFIX=$(find /usr/local/lib /usr/local/lib64 ${PY_SITE_DIRS} -maxdepth 3 -type d -path '*/site-packages/abseilcpp' 2>/dev/null | head -1)
export OPENBLAS_PREFIX HDF5_PREFIX ABSEIL_PREFIX
echo "OPENBLAS_PREFIX=${OPENBLAS_PREFIX} HDF5_PREFIX=${HDF5_PREFIX} ABSEIL_PREFIX=${ABSEIL_PREFIX}"
test -f ${OPENBLAS_PREFIX}/lib/libopenblas.so && test -f ${HDF5_PREFIX}/lib/libhdf5.so && test -f ${ABSEIL_PREFIX}/lib/libabsl_base.so
export LD_LIBRARY_PATH=${OPENBLAS_PREFIX}/lib:${HDF5_PREFIX}/lib:${ABSEIL_PREFIX}/lib:$LD_LIBRARY_PATH
$PYTHON_BIN -c "import h5py, ml_dtypes; print('h5py:', h5py.__version__, '| ml_dtypes:', ml_dtypes.__version__)"
echo "-----------------------------------------------------Installed openblas, hdf5, h5py and abseil-cpp from wheels-----------------------------------------------------"

# Build bazel 7.7.0 from source (two stages: bootstrap 7.4.1 then build stamped 7.7.0)
cd $CURRENT_DIR
if bazel --version 2>/dev/null | grep -q "bazel ${BAZEL_VERSION}"; then
    echo "Bazel ${BAZEL_VERSION} already installed at $(which bazel)"
elif [ -f "${CURRENT_DIR}/bazel/stage2/bazel-bin/src/bazel_nojdk" ]; then
    echo "Found pre-built Bazel ${BAZEL_VERSION} in stage2, copying to /usr/local/bin/bazel"
    cp "${CURRENT_DIR}/bazel/stage2/bazel-bin/src/bazel_nojdk" /usr/local/bin/bazel
    export PATH=/usr/local/bin:$PATH
    bazel --version
else
    rm -rf bazel
    mkdir bazel
    cd bazel
    mkdir stage1
    cd stage1
    wget https://github.com/bazelbuild/bazel/releases/download/${BAZEL_BOOTSTRAP_VERSION}/bazel-${BAZEL_BOOTSTRAP_VERSION}-dist.zip
    unzip -q bazel-${BAZEL_BOOTSTRAP_VERSION}-dist.zip
    env BAZEL_CXXOPTS="-std=c++17:-include:cstdint" EXTRA_BAZEL_ARGS="--tool_java_runtime_version=local_jdk" bash ./compile.sh
    cp output/bazel /usr/local/bin/bazel
    export PATH=/usr/local/bin:$PATH
    bazel --version
    cd ..
    mkdir stage2
    cd stage2
    wget https://github.com/bazelbuild/bazel/releases/download/${BAZEL_VERSION}/bazel-${BAZEL_VERSION}-dist.zip
    unzip -q bazel-${BAZEL_VERSION}-dist.zip
    bazel --output_user_root=/tmp/bazel_bootstrap_root build --stamp --embed_label=${BAZEL_VERSION} \
        --tool_java_runtime_version=local_jdk --java_runtime_version=local_jdk //src:bazel_nojdk
    cp bazel-bin/src/bazel_nojdk /usr/local/bin/bazel
    bazel --version | grep -q "bazel ${BAZEL_VERSION}"
    bazel --version
    bazel --output_user_root=/tmp/bazel_bootstrap_root shutdown || true
fi
cd $CURRENT_DIR
echo "-----------------------------------------------------Installed bazel-----------------------------------------------------"

# Detect CPU generation and set optimization flags accordingly
if grep -iq "POWER10" /proc/cpuinfo 2>/dev/null || lscpu | grep -iq "POWER10"; then
    CPU_FLAGS="-mcpu=power10 -mtune=power10"
    echo "Detected POWER10 — applying power10 optimization flags"
    USE_MMA=1
else
    CPU_FLAGS=""
    echo "POWER10 not detected — no arch-specific flags applied"
    USE_MMA=0
fi

export CFLAGS="${CPU_FLAGS}"
export CXXFLAGS="${CPU_FLAGS}"

export TF_PYTHON_VERSION=$($PYTHON_BIN -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")
export HERMETIC_PYTHON_VERSION=$($PYTHON_BIN -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")
export GCC_HOST_COMPILER_PATH=$(which gcc)
export CC=$GCC_HOST_COMPILER_PATH

# set the variable, when grpcio fails to compile on the system.
export GRPC_PYTHON_BUILD_SYSTEM_OPENSSL=true
export HDF5_DIR=${HDF5_PREFIX}
export CFLAGS="${CFLAGS} -I${HDF5_DIR}/include"
export LDFLAGS="-L${HDF5_DIR}/lib"

# clone source repository
cd $CURRENT_DIR
rm -rf $PACKAGE_DIR
if ! git clone $PACKAGE_URL $PACKAGE_DIR; then
    echo "------------------$PACKAGE_NAME:clone_fails---------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Clone_Fails"
    exit 1
fi
cd $PACKAGE_DIR
if ! git checkout $PACKAGE_VERSION; then
    echo "------------------$PACKAGE_NAME:clone_fails---------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Clone_Fails"
    exit 1
fi

# Apply patch (checked first, so a patch that does not apply is reported)
if [ -f "${SCRIPT_PATH}/${PATCH_FILE}" ]; then
    PATCH_PATH="${SCRIPT_PATH}/${PATCH_FILE}"
elif [ -f "${CURRENT_DIR}/${PATCH_FILE}" ]; then
    PATCH_PATH="${CURRENT_DIR}/${PATCH_FILE}"
else
    wget "https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/tensorflow/${PATCH_FILE}" || true
    PATCH_PATH="${PATCH_FILE}"
fi
if ! git apply --check "${PATCH_PATH}" || ! git apply "${PATCH_PATH}"; then
    echo "------------------$PACKAGE_NAME:patch_fails---------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Patch_Fails"
    exit 1
fi

cat > /etc/pip.conf << EOF
[global]
extra-index-url = ${INDEX_URL_DEVPY}
EOF

# Python interpreter and library paths used by Bazel
export PYTHON_BIN_PATH=$(which $PYTHON_BIN)
export PYTHON_LIB_PATH=$($PYTHON_BIN -c "import site; print(site.getsitepackages()[0])" 2>/dev/null || $PYTHON_BIN -c "import sysconfig; print(sysconfig.get_path('purelib'))")
export USE_DEFAULT_PYTHON_LIB_PATH=1

# Build the bazelrc
BAZEL_RC_DIR=$(pwd)/tensorflow
XNNPACK_STATUS=true
if [ -n "${CPU_FLAGS}" ]; then
    CPU_ARCH_OPTION="build:opt --copt=-mcpu=power10
build:opt --host_copt=-mcpu=power10
build:opt --copt=-mtune=power10
build:opt --host_copt=-mtune=power10"
else
    CPU_ARCH_OPTION=""
fi
echo "--------------------------------Bazelrc dir : ${BAZEL_RC_DIR}----------------------------------"
TENSORFLOW_PREFIX=/install-deps/tensorflow

cat > $BAZEL_RC_DIR/python_configure.bazelrc << EOF
build --action_env PYTHON_BIN_PATH="$PYTHON_BIN_PATH"
build --action_env PYTHON_LIB_PATH="$PYTHON_LIB_PATH"
build --python_path="$PYTHON_BIN_PATH"
EOF

SYSTEM_LIBS_PREFIX=$TENSORFLOW_PREFIX
cat >> $BAZEL_RC_DIR/tensorflow.bazelrc << EOF
import %workspace%/tensorflow/python_configure.bazelrc
build:xla --define with_xla_support=true
build --config=xla
${CPU_ARCH_OPTION}
build:opt --define with_default_optimizations=true
build --repo_env=HERMETIC_PYTHON_VERSION=$HERMETIC_PYTHON_VERSION
build --action_env TF_PYTHON_VERSION="$TF_PYTHON_VERSION"

build --action_env TF_CONFIGURE_IOS="0"
build --action_env TF_SYSTEM_LIBS="org_sqlite"
build --action_env GCC_HOME="/opt/rh/gcc-toolset-15/root/usr"
build --action_env RULES_PYTHON_PIP_ISOLATED="0"
build --define=PREFIX="$SYSTEM_LIBS_PREFIX"
build --define=LIBDIR="$SYSTEM_LIBS_PREFIX/lib"
build --define=INCLUDEDIR="$SYSTEM_LIBS_PREFIX/include"
build --define=tflite_with_xnnpack="$XNNPACK_STATUS"
build --copt="-DEIGEN_ALTIVEC_ENABLE_MMA_DYNAMIC_DISPATCH=$USE_MMA"
build --cxxopt=-include
build --cxxopt=cstdint
build --host_cxxopt=-include
build --host_cxxopt=cstdint
build --strip=always
build --color=yes
build --verbose_failures
build --spawn_strategy=standalone
EOF

echo "----------------------------------Created bazelrc-----------------------------------"

export BUILD_TARGET="//tensorflow/tools/pip_package:wheel"

# Build wheel package
BAZEL_USER_ROOT=${BAZEL_USER_ROOT:-$(pwd)/../bazel-cache}
BAZEL_JOBS=${BAZEL_JOBS:-4}
BAZEL_OPTS="--jobs=${BAZEL_JOBS} --local_cpu_resources=HOST_CPUS --local_ram_resources=HOST_RAM*0.75 --config=opt"
if ! (bazel --output_user_root=${BAZEL_USER_ROOT} --bazelrc=$BAZEL_RC_DIR/tensorflow.bazelrc build ${BAZEL_OPTS} ${BUILD_TARGET}) ; then
    echo "------------------$PACKAGE_NAME:Install_fails-------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME  |  $PACKAGE_URL | $PACKAGE_VERSION | GitHub | Fail |  Install_Fails"
    exit 1
fi

echo "-------------------------------tensorflow installation successful-------------------------------------"

find ./bazel-bin/tensorflow/tools/pip_package/wheel_house -iname "*.whl" -exec cp {} $CURRENT_DIR  \;

# Run explicit TensorFlow unit tests
TEST_TARGETS=${TEST_TARGETS:-"//tensorflow/core/framework:tensor_test //tensorflow/core/kernels:bias_op_test //tensorflow/core/kernels:matmul_op_test_cpu //tensorflow/tools/pip_package:import_api_packages_test_cpu"}

# Test command reusing bazelrc and build options
BAZEL_TEST_CMD="bazel --output_user_root=${BAZEL_USER_ROOT} --bazelrc=$BAZEL_RC_DIR/tensorflow.bazelrc test ${BAZEL_OPTS} --test_output=errors"
BAZEL_TEST_LOG=${CURRENT_DIR}/bazel_test.log

# Execute bazel test and capture return code
set +e
${BAZEL_TEST_CMD} -k ${TEST_TARGETS} 2>&1 | tee ${BAZEL_TEST_LOG}
TEST_RC=${PIPESTATUS[0]}
set -e

if [ ${TEST_RC} -eq 0 ]; then
    # Tests ran successfully
    echo "------------------$PACKAGE_NAME:install_&_test_both_success------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Pass | Both_Install_and_Test_Success"
    exit 0
elif [ ${TEST_RC} -eq 4 ] && grep -q "No test targets were found" ${BAZEL_TEST_LOG}; then
    echo "------------------$PACKAGE_NAME:no_test_targets_found---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Pass | No_Test_Targets_Found"
    exit 0
else
    # Handle actual test errors
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Success_But_Test_Fails"
    exit 2
fi
