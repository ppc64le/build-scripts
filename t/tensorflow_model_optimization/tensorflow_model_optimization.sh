#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : tensorflow_model_optimization
# Version       : v0.8.0
# Source repo   : https://github.com/tensorflow/model-optimization
# Tested on     : UBI 9.3
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Anumala-Rajesh <Anumala.Rajesh@ibm.com>
# -----------------------------------------------------------------------------
# WARNING: Auto-migrated script - REVIEW REQUIRED
#   - Original: tensorflow_model_optimization_ubi_9.3.sh
#   - Has patch commands
#   - Has workaround commands
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="tensorflow_model_optimization"
PACKAGE_VERSION="${1:-v0.8.0}"
PACKAGE_URL="https://github.com/tensorflow/model-optimization"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="atlas autoconf automake binutils bzip2-devel cmake gcc gcc-c++ gcc-toolset-13 gcc-toolset-13-binutils gcc-toolset-13-binutils-devel gcc-toolset-13-gcc-c++ git java-11-openjdk-devel libevent-devel libffi-devel libjpeg-turbo-devel libtool make openssl openssl-devel pkgconfig python3.12-devel python3.12-pip python312 rsync sqlite-devel unzip wget xz zip zlib-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# OPTIONAL: Custom environment variables (from original script)
# =============================================================================
export LD_LIBRARY_PATH=/opt/rh/gcc-toolset-13/root/usr/lib64:$LD_LIBRARY_PATH
export GCC_HOME=$(dirname "$GCC_BIN_DIR")
export CC="$GCC_BIN_DIR/gcc"
export CXX="$GCC_BIN_DIR/g++"
export CF="${CFLAGS} -Wno-unused-parameter -Wno-old-style-declaration"
export USE_OPENMP=1
export PLATFORM=$(uname -m)
export LD_LIBRARY_PATH=${OPENBLAS_PREFIX}/lib:$LD_LIBRARY_PATH
export PKG_CONFIG_PATH=${OPENBLAS_PREFIX}/lib/pkgconfig:$PKG_CONFIG_PATH
export LD_LIBRARY_PATH=${HDF5_PREFIX}/lib:$LD_LIBRARY_PATH
export LD_LIBRARY_PATH=${ABSEIL_CPP_PREFIX}/lib:$LD_LIBRARY_PATH
export PKG_CONFIG_PATH=${ABSEIL_CPP_PREFIX}/lib/pkgconfig:$PKG_CONFIG_PATH
export CFLAGS="-I${ML_DIR}/include"
export CXXFLAGS="-I${ML_DIR}/include"
export TF_PYTHON_VERSION=$PYTHON_VERSION
export HERMETIC_PYTHON_VERSION=$PYTHON_VERSION
export GCC_HOST_COMPILER_PATH=$CC
export GRPC_PYTHON_BUILD_SYSTEM_OPENSSL=true;  
export LDFLAGS="${LDFLAGS} -lrt"
export CFLAGS="-I${HDF5_DIR}/include"
export LDFLAGS="-L${HDF5_DIR}/lib"
export PYTHON_BIN_PATH="$(which python3.12)"
export USE_DEFAULT_PYTHON_LIB_PATH=1
export BUILD_TARGET="//tensorflow/tools/pip_package:wheel //tensorflow/tools/lib_package:libtensorflow //tensorflow:libtensorflow_cc${SHLIB_EXT}"
export OUTPUT_DIR=$CURRENT_DIR

# =============================================================================
# OPTIONAL: Callback functions for custom logic
# =============================================================================

# Apply patches after cloning (extracted from original script)
post_clone() {
    # TODO: Review and update patch commands from original script
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/d/dm-tree/updated_abseil_version.patch
git apply updated_abseil_version.patch
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/tensorflow/tf_2.18.1_fix.patch
git apply tf_2.18.1_fix.patch
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/d/dm-tree/updated_abseil_version.patch
    git apply updated_abseil_version.patch
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/tensorflow/tf_2.18.1_fix.patch
}

# Apply workarounds after cloning (extracted from original script)
# TODO: Merge with post_clone if both exist
_apply_workarounds() {
    sed -i "s/numpy~=1.23/numpy==2.0.2/g" setup.py
    sed -i "s/numpy~=1.23.0/numpy==2.0.2/g" requirements.txt
    sed -i "s/absl-py~=1.2/absl-py~=2.3/g" setup.py
    sed -i "s/absl-py~=1.2/absl-py~=2.3/g" requirements.txt
}

# Custom test command (extracted from original script)
custom_test_command() {
    # TODO: Review and update test commands
    python3.12 -m pip install "coverage>=4.0" "cython>=0.29.8,<3.0.0" "wheel>=0.29"
}

# REVIEW - following code was not auto-migrated. See PORTING-NOTES.md for details.
# CURRENT_DIR=$(pwd)
# PACKAGE_DIR=model-optimization
# export PATH=/opt/rh/gcc-toolset-13/root/usr/bin:$PATH
# export LD_LIBRARY_PATH=/opt/rh/gcc-toolset-13/root/usr/lib64:$LD_LIBRARY_PATH
# gcc --version
# GCC_BIN_DIR=$(echo "$PATH" | cut -d':' -f1)
# export GCC_HOME=$(dirname "$GCC_BIN_DIR")
# export CC="$GCC_BIN_DIR/gcc"
# export CXX="$GCC_BIN_DIR/g++"
# OS_NAME=$(cat /etc/os-release | grep ^PRETTY_NAME | cut -d= -f2)
# python3.12 -m pip install --upgrade pip
# INSTALL_ROOT="/install-deps"
# mkdir -p $INSTALL_ROOT
# for package in openblas hdf5 abseil tensorflow ; do
#     mkdir -p ${INSTALL_ROOT}/${package}
#     export "${package^^}_PREFIX=${INSTALL_ROOT}/${package}"
#     echo "Exported ${package^^}_PREFIX=${INSTALL_ROOT}/${package}"
# python3.12 -m pip install cython setuptools wheel ninja
# export JAVA_HOME=/usr/lib/jvm/java-11-openjdk-11.0.25.0.9-3.el9.ppc64le
# export JAVA_HOME=/usr/lib/jvm/$(ls /usr/lib/jvm/ | grep -P '^(?=.*java-)(?=.*ppc64le)')
# export PATH=$JAVA_HOME/bin:$PATH
# cd $CURRENT_DIR
# echo " --------------------------------------------- Installing openblas --------------------------------------------- "
# git clone https://github.com/OpenMathLib/OpenBLAS
# cd OpenBLAS
# git checkout v0.3.29
# git submodule update --init
# declare -a build_opts
# LDFLAGS=$(echo "${LDFLAGS}" | sed "s/-Wl,--gc-sections//g")
# export CF="${CFLAGS} -Wno-unused-parameter -Wno-old-style-declaration"
# unset CFLAGS
# export USE_OPENMP=1
# build_opts+=(USE_OPENMP=${USE_OPENMP})
# if [ ! -z "$FFLAGS" ]; then
#     export FFLAGS="${FFLAGS/-fopenmp/ }"
#     export FFLAGS="${FFLAGS} -frecursive"
#     export LAPACK_FFLAGS="${FFLAGS}"
# export PLATFORM=$(uname -m)
# build_opts+=(BINARY="64")
# build_opts+=(DYNAMIC_ARCH=1)
# build_opts+=(TARGET="POWER9")
# BUILD_BFLOAT16=1
# build_opts+=(INTERFACE64=0)
# build_opts+=(SYMBOLSUFFIX="")
# build_opts+=(NO_LAPACK=0)
# build_opts+=(USE_THREAD=1)
# build_opts+=(NUM_THREADS=8)
# build_opts+=(NO_AFFINITY=1)
# make ${build_opts[@]} CFLAGS="${CF}" FFLAGS="${FFLAGS}" prefix=${OPENBLAS_PREFIX}
# CFLAGS="${CF}" FFLAGS="${FFLAGS}" make install PREFIX="${OPENBLAS_PREFIX}" ${build_opts[@]}
# export LD_LIBRARY_PATH=${OPENBLAS_PREFIX}/lib:$LD_LIBRARY_PATH
# export PKG_CONFIG_PATH=${OPENBLAS_PREFIX}/lib/pkgconfig:$PKG_CONFIG_PATH
# pkg-config --modversion openblas
# echo " --------------------------------------------- openblas Successfully Installed --------------------------------------------- "
# cd $CURRENT_DIR
# echo "Installing NumPy"
# python3.12 -m pip install numpy==2.0.2
# echo " --------------------------------------------- Installing hdf5 --------------------------------------------- "
# git clone https://github.com/HDFGroup/hdf5
# cd hdf5/
# git checkout hdf5-1_12_1
# git submodule update --init
# export HDF5_PREFIX=/install-deps/hdf5
# ./configure --prefix=$HDF5_PREFIX --enable-cxx --enable-fortran --with-pthread=yes \
#             --enable-threadsafe --enable-build-mode=production --enable-unsupported \
#             --enable-using-memchecker --enable-clear-file-buffers --with-ssl
# make -j$(nproc)
# export LD_LIBRARY_PATH=${HDF5_PREFIX}/lib:$LD_LIBRARY_PATH
# export HDF5_DIR=${HDF5_PREFIX}
# cd $CURRENT_DIR
# git clone https://github.com/h5py/h5py.git
# cd h5py/
# git checkout 3.13.0
# HDF5_DIR=${HDF5_PREFIX} python3.12 -m pip install .
# cd $CURRENT_DIR
# echo " --------------------------------------------- h5py Successfully Installed --------------------------------------------- "
# echo " --------------------------------------------- Installing abseil-cpp --------------------------------------------- "
# git clone https://github.com/abseil/abseil-cpp
# cd abseil-cpp
# git checkout 20240116.2
# mkdir build
# cd build
# cmake -G Ninja \
#     ${CMAKE_ARGS} \
#     -DCMAKE_BUILD_TYPE=Release \
#     -DCMAKE_CXX_STANDARD=17 \
#     -DCMAKE_INSTALL_LIBDIR=lib \
#     -DCMAKE_INSTALL_PREFIX=${ABSEIL_CPP_PREFIX} \
#     -DBUILD_SHARED_LIBS=ON \
#     -DABSL_PROPAGATE_CXX_STD=ON \
#     -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
#    ..
# cmake --build .
# cmake --install .
# export LD_LIBRARY_PATH=${ABSEIL_CPP_PREFIX}/lib:$LD_LIBRARY_PATH
# export PKG_CONFIG_PATH=${ABSEIL_CPP_PREFIX}/lib/pkgconfig:$PKG_CONFIG_PATH
# echo " --------------------------------------------- abseil-cpp Successfully Installed --------------------------------------------- "
# cd $CURRENT_DIR
# echo " --------------------------------------------- Installing bazel --------------------------------------------- "
# mkdir bazel
# cd bazel
# wget https://github.com/bazelbuild/bazel/releases/download/6.5.0/bazel-6.5.0-dist.zip
# unzip bazel-6.5.0-dist.zip
# env EXTRA_BAZEL_ARGS="--tool_java_runtime_version=local_jdk" bash ./compile.sh
# cp output/bazel /usr/local/bin
# export PATH=/usr/local/bin:$PATH
# bazel --version
# echo " --------------------------------------------- bazel Successfully Installed --------------------------------------------- "
# cd $CURRENT_DIR
# echo " --------------------------------------------- Installing ml_dtypes --------------------------------------------- "
# git clone https://github.com/jax-ml/ml_dtypes.git
# cd ml_dtypes
# git checkout v0.4.1
# git submodule update --init
# export CFLAGS="-I${ML_DIR}/include"
# export CXXFLAGS="-I${ML_DIR}/include"
# python3.12 -m pip install .
# cd $CURRENT_DIR
# echo " --------------------------------------------- ml_dtypes Successfully Installed --------------------------------------------- "
# echo " --------------------------------------------- Installing Patchelf --------------------------------------------- "
# git clone https://github.com/NixOS/patchelf.git
# cd patchelf
# ./bootstrap.sh
# ./configure
# ln -s /usr/local/bin/patchelf /usr/bin/patchelf
# echo " --------------------------------------------- Patchelf Successfully Installed --------------------------------------------- "
# cd $CURRENT_DIR
# pip3.12 install scipy==1.15.2
# echo " --------------------------------------------- Installing dm-tree --------------------------------------------- "
# git clone https://github.com/google-deepmind/tree
# cd tree/
# git checkout 0.1.9
# pip3.12 install --upgrade pip
# pip3.12 install pytest absl-py attr wrapt attrs
# wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/d/dm-tree/updated_abseil_version.patch
# git apply updated_abseil_version.patch
# python3.12 setup.py build_ext --inplace
# echo " --------------------------------------------- dm-tree Successfully Installed --------------------------------------------- "
# cd $CURRENT_DIR
# echo " --------------------------------------------- Installing grpcio --------------------------------------------- "
# git clone https://github.com/grpc/grpc.git
# cd grpc
# git checkout v1.70.0
# git submodule update --init --recursive
# python3.12 -m pip install pytest hypothesis build six
# python3.12 -m pip install "coverage>=4.0" "cython>=0.29.8,<3.0.0" "wheel>=0.29"
# GRPC_PYTHON_BUILD_SYSTEM_OPENSSL=1 python3.12 -m pip install -e .
# cd $CURRENT_DIR
# echo " --------------------------------------------- Installing Tensorflow --------------------------------------------- "
# export cpu_opt_arch="power9"
# export cpu_opt_tune="power10"
# export build_type="cpu"
# echo "CPU Optimization Settings:"
# echo "cpu_opt_arch=${cpu_opt_arch}"
# echo "cpu_opt_tune=${cpu_opt_tune}"
# echo "build_type=${build_type}"
# SHLIB_EXT=".so"
# WORK_DIR=$(pwd)
# PYTHON_VERSION=$(python3.12 -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")
# export TF_PYTHON_VERSION=$PYTHON_VERSION
# export HERMETIC_PYTHON_VERSION=$PYTHON_VERSION
# export GCC_HOST_COMPILER_PATH=$CC
# export GRPC_PYTHON_BUILD_SYSTEM_OPENSSL=true;
# export LDFLAGS="${LDFLAGS} -lrt"
# export HDF5_DIR=/install-deps/hdf5
# export CFLAGS="-I${HDF5_DIR}/include"
# export LDFLAGS="-L${HDF5_DIR}/lib"
# cd $CURRENT_DIR
# git clone  https://github.com/tensorflow/tensorflow
# cd tensorflow
# git checkout v2.18.1
# SRC_DIR=$(pwd)
# wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/t/tensorflow/tf_2.18.1_fix.patch
# git apply tf_2.18.1_fix.patch
# rm -rf tensorflow/*.bazelrc
# export PYTHON_BIN_PATH="$(which python3.12)"
# export USE_DEFAULT_PYTHON_LIB_PATH=1
# BAZEL_RC_DIR=$(pwd)/tensorflow
# ARCH=`uname -p`
# XNNPACK_STATUS=false
# NL=$'\n'
# BUILD_COPT="build:opt --copt="
# BUILD_HOST_COPT="build:opt --host_copt="
# CPU_ARCH_FRAG="-mcpu=${cpu_opt_arch}"
# CPU_ARCH_OPTION=${BUILD_COPT}${CPU_ARCH_FRAG}
# CPU_ARCH_HOST_OPTION=${BUILD_HOST_COPT}${CPU_ARCH_FRAG}
# CPU_TUNE_FRAG="-mtune=${cpu_opt_tune}";
# CPU_TUNE_OPTION=${BUILD_COPT}${CPU_TUNE_FRAG}
# CPU_TUNE_HOST_OPTION=${BUILD_HOST_COPT}${CPU_TUNE_FRAG}
# USE_MMA=0
# TENSORFLOW_PREFIX=/install-deps/tensorflow
# PYTHON_LIB_PATH=$($PYTHON_BIN_PATH -c 'import site; print(site.getsitepackages()[0])')
# cat > "$BAZEL_RC_DIR/python_configure.bazelrc" << EOF
# build --action_env PYTHON_BIN_PATH="$PYTHON_BIN_PATH"
# build --action_env PYTHON_LIB_PATH="$PYTHON_LIB_PATH"
# build --python_path="$PYTHON_BIN_PATH"
# EOF
# SYSTEM_LIBS_PREFIX=$TENSORFLOW_PREFIX
# cat >> $BAZEL_RC_DIR/tensorflow.bazelrc << EOF
# import %workspace%/tensorflow/python_configure.bazelrc
# build:xla --define with_xla_support=true
# build --config=xla
# ${CPU_ARCH_OPTION}
# ${CPU_ARCH_HOST_OPTION}
# ${CPU_TUNE_OPTION}
# ${CPU_TUNE_HOST_OPTION}
# ${VEC_OPTIONS}
# build:opt --define with_default_optimizations=true
# build --action_env TF_CONFIGURE_IOS="0"
# build --action_env TF_SYSTEM_LIBS="org_sqlite"
# build --action_env GCC_HOME=$GCC_HOME
# build --action_env RULES_PYTHON_PIP_ISOLATED="0"
# build --define=PREFIX="$SYSTEM_LIBS_PREFIX"
# build --define=LIBDIR="$SYSTEM_LIBS_PREFIX/lib"
# build --define=INCLUDEDIR="$SYSTEM_LIBS_PREFIX/include"
# build --define=tflite_with_xnnpack="$XNNPACK_STATUS"
# build --copt="-DEIGEN_ALTIVEC_ENABLE_MMA_DYNAMIC_DISPATCH=$USE_MMA"
# build --strip=always
# build --color=yes
# build --verbose_failures
# build --spawn_strategy=standalone
# EOF
# export BUILD_TARGET="//tensorflow/tools/pip_package:wheel //tensorflow/tools/lib_package:libtensorflow //tensorflow:libtensorflow_cc${SHLIB_EXT}"
# if ! (bazel --bazelrc=tensorflow/tensorflow.bazelrc build --local_cpu_resources=HOST_CPUS*0.50 --local_ram_resources=HOST_RAM*0.50 --config=opt ${BUILD_TARGET}) ; then
# mkdir -p $SRC_DIR/tensorflow_pkg
# mkdir -p $SRC_DIR/local
# find ./bazel-bin/tensorflow/tools/pip_package/wheel_house -iname "*.whl" -exec cp {} $SRC_DIR/tensorflow_pkg  \;
# unzip -n $SRC_DIR/tensorflow_pkg/*.whl -d ${SRC_DIR}/local
# mkdir -p ${SRC_DIR}/local/tensorflow/lib
# find  ${SRC_DIR}/local/tensorflow  -type f \( -name "*.so*" -o -name "*.a" \) -exec cp {} ${SRC_DIR}/local/tensorflow/lib \;
# mkdir -p $SRC_DIR/libtensorflow_extracted
# tar -xzf $SRC_DIR/bazel-bin/tensorflow/tools/lib_package/libtensorflow.tar.gz -C $SRC_DIR/libtensorflow_extracted
# mkdir -p ${SRC_DIR}/local/tensorflow/include
# rsync -a  $SRC_DIR/libtensorflow_extracted/lib/*.so*  ${SRC_DIR}/local/tensorflow/lib
# cp -d -r $SRC_DIR/libtensorflow_extracted/include/* ${SRC_DIR}/local/tensorflow/include
# mkdir -p $SRC_DIR/libtensorflow_cc_output/lib
# mkdir -p $SRC_DIR/libtensorflow_cc_output/include
# cp -d  bazel-bin/tensorflow/libtensorflow_cc.so* $SRC_DIR/libtensorflow_cc_output/lib/
# cp -d  bazel-bin/tensorflow/libtensorflow_framework.so* $SRC_DIR/libtensorflow_cc_output/lib/
# cp -d  $SRC_DIR/libtensorflow_cc_output/lib/libtensorflow_framework.so.2 ./libtensorflow_cc_output/lib/libtensorflow_framework.so
# chmod u+w $SRC_DIR/libtensorflow_cc_output/lib/libtensorflow*
# mkdir -p $SRC_DIR/libtensorflow_cc_output/include/tensorflow
# rsync -r --chmod=D777,F666 --exclude '_solib*' --exclude '_virtual_includes/' --exclude 'pip_package/' --exclude 'lib_package/' --include '*/' --include '*.h' --include '*.inc' --exclude '*' bazel-bin/ $SRC_DIR/libtensorflow_cc_output/include
# rsync -r --chmod=D777,F666 --include '*/' --include '*.h' --include '*.inc' --exclude '*' tensorflow/cc $SRC_DIR/libtensorflow_cc_output/include/tensorflow/
# rsync -r --chmod=D777,F666 --include '*/' --include '*.h' --include '*.inc' --exclude '*' tensorflow/core $SRC_DIR/libtensorflow_cc_output/include/tensorflow/
# rsync -r --chmod=D777,F666 --include '*/' --include '*.h' --include '*.inc' --exclude '*' third_party/xla/third_party/tsl/ $SRC_DIR/libtensorflow_cc_output/include/
# rsync -r --chmod=D777,F666 --include '*/' --include '*' --exclude '*.cc' third_party/ $SRC_DIR/libtensorflow_cc_output/include/tensorflow/third_party/
# rsync -a $SRC_DIR/libtensorflow_cc_output/include/*  ${SRC_DIR}/local/tensorflow/include
# rsync -a $SRC_DIR/libtensorflow_cc_output/lib/*.so ${SRC_DIR}/local/tensorflow/lib
# mkdir -p repackged_wheel
# wheel pack local/ -d repackged_wheel
# cp -a $SRC_DIR/repackged_wheel/*.whl $CURRENT_DIR
# cd $CURRENT_DIR
# pip3.12 install *.whl
# echo " --------------------------------------------- Tensorflow Successfully Installed --------------------------------------------- "
# cd $CURRENT_DIR
# export OUTPUT_DIR=$CURRENT_DIR
# cd $PACKAGE_DIR
# sed -i "s/numpy~=1.23/numpy==2.0.2/g" setup.py
# sed -i "s/numpy~=1.23.0/numpy==2.0.2/g" requirements.txt
# sed -i "s/absl-py~=1.2/absl-py~=2.3/g" setup.py
# sed -i "s/absl-py~=1.2/absl-py~=2.3/g" requirements.txt
# echo " --------------------------------------------- Wheel Build Started --------------------------------------------- "
# python3.12 setup.py bdist_wheel --release --dist-dir $OUTPUT_DIR
#     echo " ------------------------ $PACKAGE_NAME :wheel_built_fails ------------------------ "
#     echo " $PACKAGE_NAME | $PACKAGE_VERSION | $PACKAGE_URL | GitHub | Fail |  wheel_built_fails"
# echo " --------------------------------------------- Wheel Build Completed --------------------------------------------- "
# echo "There are no test cases available. skipping the test cases"
# python3.12 -m pip install tf_keras
# python3.12 -c "import tensorflow_model_optimization; print(tensorflow_model_optimization.__version__)"
# if [ $? -eq 0 ]; then
#     echo " ------------------------ $PACKAGE_NAME:Both_Install_and_Test_Success ------------------------ "
#     echo " ------------------------ $PACKAGE_NAME:Install_success_but_test_Fails ------------------------ "

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"