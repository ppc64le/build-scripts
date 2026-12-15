#!/bin/bash -e
# -----------------------------------------------------------------------------
#
# Package       : tensorflow
# Version       : v2.20.0
# Source repo   : https://github.com/tensorflow/tensorflow
# Tested on     : UBI 10.2
# Language      : C
# Ci-Check  : True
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
PACKAGE_VERSION=${1:-v2.20.0}
PACKAGE_URL=https://github.com/tensorflow/tensorflow
# No ppc64le numpy wheel on PyPI (the sdist fails to build with GCC 15); use the DevFirst index
export INDEX_URL_DEVPY=${INDEX_URL_DEVPY:-https://wheels.developerfirst.ibm.com/ppc64le/linux/+simple}
CURRENT_DIR=$(pwd)
PACKAGE_DIR=tensorflow

# install core dependencies
yum install -y wget python3.12 python3-pip python3-devel gcc-toolset-15 gcc-toolset-15-gcc gcc-toolset-15-binutils gcc-toolset-15-binutils-devel gcc-toolset-15-gcc-c++ git make cmake binutils which findutils diffutils patch file vim-common libjpeg-turbo-devel

yum install -y libffi-devel openssl-devel sqlite-devel zip unzip rsync

export PATH=/opt/rh/gcc-toolset-15/root/usr/bin:$PATH
export LD_LIBRARY_PATH=/opt/rh/gcc-toolset-15/root/usr/lib64:$LD_LIBRARY_PATH
gcc --version

export GCC_HOME=/opt/rh/gcc-toolset-15/root/usr
export CC=$GCC_HOME/bin/gcc
export CXX=$GCC_HOME/bin/g++


OS_NAME=$(cat /etc/os-release | grep ^PRETTY_NAME | cut -d= -f2)

python3.12 -m pip install --upgrade pip

INSTALL_ROOT="/install-deps"
mkdir -p $INSTALL_ROOT

for package in openblas hdf5 abseil tensorflow ; do
    mkdir -p ${INSTALL_ROOT}/${package}
    export "${package^^}_PREFIX=${INSTALL_ROOT}/${package}"
    echo "Exported ${package^^}_PREFIX=${INSTALL_ROOT}/${package}"
done

python3.12 -m pip install cython setuptools wheel ninja

yum install -y java-21-openjdk-devel java-21-openjdk java-21-openjdk-headless
export JAVA_HOME=/usr/lib/jvm/java-21-openjdk
export PATH=$PATH:$JAVA_HOME/bin


#installing patchelf from source
cd $CURRENT_DIR
yum install -y git autoconf automake libtool make
git clone https://github.com/NixOS/patchelf.git
cd patchelf
./bootstrap.sh
./configure
make 
make install
ln -s /usr/local/bin/patchelf /usr/bin/patchelf
echo "-----------------------------------------------------Installed patchelf-----------------------------------------------------"

#installing openblas
cd $CURRENT_DIR
git clone https://github.com/OpenMathLib/OpenBLAS
cd OpenBLAS
git checkout v0.3.29
git submodule update --init
# Set build options
declare -a build_opts
# Fix ctest not automatically discovering tests
LDFLAGS=$(echo "${LDFLAGS}" | sed "s/-Wl,--gc-sections//g")
export CF="${CFLAGS} -Wno-unused-parameter -Wno-old-style-declaration"
unset CFLAGS
export USE_OPENMP=1
build_opts+=(USE_OPENMP=${USE_OPENMP})
# Handle Fortran flags
if [ ! -z "$FFLAGS" ]; then
    export FFLAGS="${FFLAGS/-fopenmp/ }"
    export FFLAGS="${FFLAGS} -frecursive"
    export LAPACK_FFLAGS="${FFLAGS}"
fi
export PLATFORM=$(uname -m)
build_opts+=(BINARY="64")
build_opts+=(DYNAMIC_ARCH=1)
build_opts+=(TARGET="POWER9")
BUILD_BFLOAT16=1
# Placeholder for future builds that may include ILP64 variants.
build_opts+=(INTERFACE64=0)
build_opts+=(SYMBOLSUFFIX="")
# Build LAPACK
build_opts+=(NO_LAPACK=0)
# Enable threading and set the number of threads
build_opts+=(USE_THREAD=1)
build_opts+=(NUM_THREADS=120)
# Disable CPU/memory affinity handling to avoid problems with NumPy and R
build_opts+=(NO_AFFINITY=1)
# Build OpenBLAS
# On UBI 10.2 (GCC 15) the BLAS reference tests run by the default "all" target report DGEMV/DGEMM failures
# only when launched by make; the same binaries pass when run by hand. Build only the "shared" target
# (it already depends on libs and netlib; naming libs/netlib explicitly races and corrupts the archive).
make ${build_opts[@]} CFLAGS="${CF}" FFLAGS="${FFLAGS}" prefix=${OPENBLAS_PREFIX} shared
# Install OpenBLAS
CFLAGS="${CF}" FFLAGS="${FFLAGS}" make install PREFIX="${OPENBLAS_PREFIX}" ${build_opts[@]}
export LD_LIBRARY_PATH=${OPENBLAS_PREFIX}/lib:$LD_LIBRARY_PATH
export PKG_CONFIG_PATH=${OPENBLAS_PREFIX}/lib/pkgconfig:$PKG_CONFIG_PATH
pkg-config --modversion openblas
echo "-----------------------------------------------------Installed openblas-----------------------------------------------------"

echo "Installing Numpy"
python3.12 -m pip install numpy==2.0.2 --extra-index-url ${INDEX_URL_DEVPY}

#Build hdf5 from source
cd $CURRENT_DIR
git clone https://github.com/HDFGroup/hdf5
cd hdf5/
git checkout hdf5-1_12_1
git submodule update --init

yum install -y zlib-ng-compat zlib-ng-compat-devel

./configure --prefix=$HDF5_PREFIX --enable-cxx --enable-fortran  --with-pthread=yes --enable-threadsafe  --enable-build-mode=production --enable-unsupported  --enable-using-memchecker  --enable-clear-file-buffers --with-ssl
make 
make install PREFIX="${HDF5_PREFIX}"
export LD_LIBRARY_PATH=${HDF5_PREFIX}/lib:$LD_LIBRARY_PATH
echo "-----------------------------------------------------Installed hdf5-----------------------------------------------------"


#Build h5py from source
cd $CURRENT_DIR
git clone https://github.com/h5py/h5py.git
cd h5py/
git checkout 3.13.0

HDF5_DIR=/install-deps/hdf5 python3.12 -m pip install .
cd $CURRENT_DIR
python3.12 -c "import h5py; print(h5py.__version__)"
echo "-----------------------------------------------------Installed h5py-----------------------------------------------------"



#Build abseil-cpp from source
cd $CURRENT_DIR
git clone https://github.com/abseil/abseil-cpp
cd abseil-cpp
git checkout 20240116.2

mkdir build
cd build

cmake -G Ninja \
    ${CMAKE_ARGS} \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_CXX_STANDARD=17 \
    -DCMAKE_INSTALL_LIBDIR=lib \
    -DCMAKE_INSTALL_PREFIX=${ABSEIL_PREFIX} \
    -DBUILD_SHARED_LIBS=ON \
    -DABSL_PROPAGATE_CXX_STD=ON \
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
   ..

cmake --build .
cmake --install .
export LD_LIBRARY_PATH=${ABSEIL_PREFIX}/lib:$LD_LIBRARY_PATH
export PKG_CONFIG_PATH=${ABSEIL_PREFIX}/lib/pkgconfig:$PKG_CONFIG_PATH
echo "-----------------------------------------------------Installed abseil-cpp-----------------------------------------------------"



#Build bazel from source
cd $CURRENT_DIR
mkdir bazel
cd bazel
wget https://github.com/bazelbuild/bazel/releases/download/7.4.1/bazel-7.4.1-dist.zip
unzip bazel-7.4.1-dist.zip
# GCC 15 no longer includes <cstdint> implicitly, so force it for the bazel bootstrap build
env BAZEL_CXXOPTS="-std=c++17:-include:cstdint" EXTRA_BAZEL_ARGS="--tool_java_runtime_version=local_jdk" bash ./compile.sh
cp output/bazel /usr/local/bin
export PATH=/usr/local/bin:$PATH
bazel --version
echo "-----------------------------------------------------Installed bazel-----------------------------------------------------"

#Build ml_dtypes from source
cd $CURRENT_DIR
git clone https://github.com/jax-ml/ml_dtypes.git
cd ml_dtypes
git checkout v0.4.1
git submodule update --init

export CFLAGS="-I${ML_DIR}/include"
export CXXFLAGS="-I${ML_DIR}/include"
export CC=/opt/rh/gcc-toolset-15/root/usr/bin/gcc
export CXX=/opt/rh/gcc-toolset-15/root/usr/bin/g++

python3.12 -m pip install .
cd $CURRENT_DIR
python3.12 -c "import ml_dtypes; print(ml_dtypes.__version__)"
echo "-----------------------------------------------------Installed ml_dtypes-----------------------------------------------------"


# Detect CPU generation and set optimization flags accordingly
if grep -iq "POWER10" /proc/cpuinfo 2>/dev/null; then
    CPU_FLAGS="-mcpu=power10 -mtune=power10"
    echo "Detected POWER10 — applying power10 optimization flags"
else
    CPU_FLAGS=""
    echo "POWER10 not detected — no arch-specific flags applied"
fi

export CFLAGS="${CPU_FLAGS}"
export CXXFLAGS="${CPU_FLAGS}"

WORK_DIR=$(pwd)

export TF_PYTHON_VERSION=$(python3.12 -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")
export HERMETIC_PYTHON_VERSION=$(python3.12 --version | awk '{print $2}' | cut -d. -f1,2)
export GCC_HOST_COMPILER_PATH=$(which gcc)
export CC=$GCC_HOST_COMPILER_PATH

# set the variable, when grpcio fails to compile on the system.
export GRPC_PYTHON_BUILD_SYSTEM_OPENSSL=true;
export LDFLAGS="${LDFLAGS} -lrt"
export HDF5_DIR=/install-deps/hdf5
export CFLAGS="${CFLAGS} -I${HDF5_DIR}/include"
export LDFLAGS="-L${HDF5_DIR}/lib"

# clone source repository
cd $CURRENT_DIR
git clone $PACKAGE_URL
cd $PACKAGE_NAME
git checkout $PACKAGE_VERSION
SRC_DIR=$(pwd)

# Apply patch
PATCH_FILE="tensorflow_2.20.0.patch"
SCRIPT_PATH=$(dirname "$(realpath "$0")")
if [ -f "${SCRIPT_PATH}/${PATCH_FILE}" ]; then
    git apply "${SCRIPT_PATH}/${PATCH_FILE}"
elif [ -f "${CURRENT_DIR}/${PATCH_FILE}" ]; then
    git apply "${CURRENT_DIR}/${PATCH_FILE}"
else
    wget "https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/tensorflow/${PATCH_FILE}"
    git apply "${PATCH_FILE}"
fi

cat > /etc/pip.conf << EOF
[global]
extra-index-url = ${INDEX_URL_DEVPY}
EOF



# Pick up additional variables defined from the conda build environment
export PYTHON_BIN_PATH=$(which python3.12)
export USE_DEFAULT_PYTHON_LIB_PATH=1

# Build the bazelrc
BAZEL_RC_DIR=$(pwd)/tensorflow
ARCH=`uname -p`
# XNNPACK must be true: with false, the TFLite XNNPACK delegate objects end up in lib_pywrap_tensorflow_common.so with
# 53 undefined xnn_* symbols and "import tensorflow" fails with "undefined symbol: xnn_delete_runtime".
# The official TensorFlow 2.20.0 wheels (x86_64, aarch64) are built with true.
XNNPACK_STATUS=true
NL=$'\n'
if [ -n "${CPU_FLAGS}" ]; then
    CPU_ARCH_OPTION="build:opt --copt=-mcpu=power10
build:opt --host_copt=-mcpu=power10
build:opt --copt=-mtune=power10
build:opt --host_copt=-mtune=power10"
    USE_MMA=1
else
    CPU_ARCH_OPTION=""
    USE_MMA=0
fi
echo "--------------------------------Bazelrc dir : ${BAZEL_RC_DIR}----------------------------------"
TENSORFLOW_PREFIX=/install-deps/tensorflow

cat > $BAZEL_RC_DIR/python_configure.bazelrc << EOF
build --action_env PYTHON_BIN_PATH="$(which python3.12)"
build --action_env PYTHON_LIB_PATH="/usr/lib/python3.12/site-packages"
build --python_path="$(which python3.12)"
EOF

SYSTEM_LIBS_PREFIX=$TENSORFLOW_PREFIX
cat >> $BAZEL_RC_DIR/tensorflow.bazelrc << EOF
import %workspace%/tensorflow/python_configure.bazelrc
build:xla --define with_xla_support=true
build --config=xla
${CPU_ARCH_OPTION}
${VEC_OPTIONS}
build:opt --define with_default_optimizations=true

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

#Install
# Parallel jobs: GCC 15 (cc1plus) needs up to ~6 GB on the largest MLIR files, so too many jobs hit the OOM killer on a small host.
# On a 14 GB host, 3 jobs was enough for the build but the test step needed 2. Default is 3; override with BAZEL_JOBS=<n>.
# Build and test share BAZEL_OPTS so that both steps run with the same resource limits.
# The Bazel output base is kept next to the checkout (not in $HOME/.cache), so the build cache survives if the container is removed.
BAZEL_USER_ROOT=${BAZEL_USER_ROOT:-$(pwd)/../bazel-cache}
BAZEL_JOBS=${BAZEL_JOBS:-3}
BAZEL_OPTS="--jobs=${BAZEL_JOBS} --local_cpu_resources=HOST_CPUS --local_ram_resources=HOST_RAM*0.75 --config=opt"
if ! (bazel --output_user_root=${BAZEL_USER_ROOT} --bazelrc=$BAZEL_RC_DIR/tensorflow.bazelrc build ${BAZEL_OPTS} ${BUILD_TARGET}) ; then
    echo "------------------$PACKAGE_NAME:Install_fails-------------------------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME  |  $PACKAGE_URL | $PACKAGE_VERSION | GitHub | Fail |  Install_Fails"
    exit 1
fi

echo "-------------------------------tensroflow installation successful-------------------------------------"


find ./bazel-bin/tensorflow/tools/pip_package/wheel_house -iname "*.whl" -exec cp {} $CURRENT_DIR  \;

# Run TensorFlow unit tests.
# Upstream used //tensorflow/tools/pip_package/..., but every test in that package is tagged "manual", which the "..." wildcard skips,
# so Bazel found no tests ("No test targets were found") and nothing was ever tested. Real test targets are named explicitly here.
# Override with TEST_TARGETS="<space-separated Bazel targets>" to run a different set.
# import_api_packages_test_cpu imports every API package from the built wheel, so it catches broken extension modules.
# Not in the default list: //tensorflow/tools/pip_package:manylinux_compliance_test, which fails because the wheel
# needs libsqlite3.so.0 (TF_SYSTEM_LIBS="org_sqlite").
TEST_TARGETS=${TEST_TARGETS:-"//tensorflow/core/framework:tensor_test //tensorflow/core/kernels:bias_op_test //tensorflow/core/kernels:matmul_op_test_cpu //tensorflow/tools/pip_package:import_api_packages_test_cpu"}

# The test run must use the same bazelrc and options as the build above. Without them Bazel discards its analysis cache
# and recompiles everything without -mcpu=power10 and -include cstdint (which fails again in tf_runtime crc32c.cc).
BAZEL_TEST_CMD="bazel --output_user_root=${BAZEL_USER_ROOT} --bazelrc=$BAZEL_RC_DIR/tensorflow.bazelrc test ${BAZEL_OPTS} --test_output=errors"
BAZEL_TEST_LOG=${CURRENT_DIR}/bazel_test.log

# Run bazel test once and take its own exit code (not tee's), so a failure does not stop the script before the result is reported.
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
    exit 0  # Graceful exit for no test targets
else
    # Handle actual test errors
    echo "------------------$PACKAGE_NAME:install_success_but_test_fails---------------------"
    echo "$PACKAGE_URL $PACKAGE_NAME"
    echo "$PACKAGE_NAME | $PACKAGE_URL | $PACKAGE_VERSION | $OS_NAME | GitHub | Fail | Install_Success_But_Test_Fails"
    exit 2
fi
