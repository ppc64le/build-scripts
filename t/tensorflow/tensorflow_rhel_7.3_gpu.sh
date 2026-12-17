#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : TF_1.0.1
# Version       : 1.0.1
# Source repo   : https://github.com/tensorflow/tensorflow
# Tested on     : rhel_7.3
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sandip Giri <sgiri@us.ibm.com>
# -----------------------------------------------------------------------------
# WARNING: Auto-migrated script - REVIEW REQUIRED
#   - Original: tensorflow_rhel_7.3_gpu.sh
#   - Has patch commands
#   - Has workaround commands
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="TF_1.0.1"
PACKAGE_VERSION="${1:-1.0.1}"
PACKAGE_URL="https://github.com/tensorflow/tensorflow"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="&& atlas-devel.ppc64le autoconf automake blas-devel.ppc64le curl gcc-c++ git install java-1.8.0-openjdk-devel.ppc64le libcurl-devel.ppc64le libstdc++-static.ppc64le libtool make numpy.ppc64le openblas-devel.ppc64le patch pip python-devel.ppc64le python-pip python-virtualenv.noarch python-wheel six sudo swig touch unzip wget wheel zip"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# OPTIONAL: Custom environment variables (from original script)
# =============================================================================
export JRE_HOME=${JAVA_HOME}/jre
export PROTOC=/opt/DL/protobuf/bin/protoc
export GRPC_JAVA_PLUGIN=/$wdir/grpc-java/compiler/build/exe/java_plugin/protoc-gen-grpc-java

# =============================================================================
# OPTIONAL: Callback functions for custom logic
# =============================================================================

# Apply patches after cloning (extracted from original script)
post_clone() {
    # TODO: Review and update patch commands from original script
    numpy.ppc64le openblas-devel.ppc64le python-virtualenv.noarch libcurl-devel.ppc64le patch &&\
    patch -p1 < /$wdir/patches/10-cudnn-dir.patch && \
    patch -p1 < /$wdir/patches/30-llvm-target-triple-to-powerpc64le.patch && \
    patch -p1 < /$wdir/patches/40-jemalloc-support.patch && \
    patch -p1 < /$wdir/patches/cast_op_test_ppc64le.patch && \
}

# Apply workarounds after cloning (extracted from original script)
# TODO: Merge with post_clone if both exist
_apply_workarounds() {
    sed -i "s/^LDFLAGS = -static/LDFLAGS = -all-static/g" src/Makefile && \
}

# REVIEW - following code was not auto-migrated. See PORTING-NOTES.md for details.
# export JAVA_HOME=/usr/lib/jvm/java-1.8.0-openjdk
# export JRE_HOME=${JAVA_HOME}/jre
# export PATH=${JAVA_HOME}/bin:$PATH
# wdir=`pwd`
# git clone https://github.com/ibmsoe/protobuf-1/ protobuf && \
#         cd protobuf && \
#         git checkout r3.0.0-ppc && \
#         ./autogen.sh && \
# 	./configure --prefix=/opt/DL/protobuf && \
#         sed -i "s/^LDFLAGS = -static/LDFLAGS = -all-static/g" src/Makefile && \
#         make && sudo make install
# export PROTOC=/opt/DL/protobuf/bin/protoc
# cd /$wdir
# git clone https://github.com/google/protobuf.git protobuf3.0 && \
#         cd protobuf3.0 && \
#         git checkout v3.0.0-beta-3 && \
#         sudo git cherry-pick 1760feb621a913189b90fe8595fffb74bce84598 && \
#         ./autogen.sh && \
#         ./configure && \
#         make && \
# 	sudo make install
# cd /$wdir
# git clone https://github.com/grpc/grpc-java.git && \
#         cd grpc-java && \
#         git checkout v1.0.0 && \
#         export CXXFLAGS="-I/$wdir/protobuf3.0/src" LDFLAGS="-L/$wdir/protobuf3.0/src/.libs" &&\
#         sudo git cherry-pick 862157a84be602c1cabfb46958511489337bfd36 && \
#         cd compiler && \
#         GRPC_BUILD_CMD="../gradlew java_pluginExecutable" && \
#         eval $GRPC_BUILD_CMD
# export GRPC_JAVA_PLUGIN=/$wdir/grpc-java/compiler/build/exe/java_plugin/protoc-gen-grpc-java
# cd /$wdir
# git clone https://github.com/bazelbuild/bazel.git && \
# 	 cd bazel && git checkout 0.4.4 && \
#   	./compile.sh && \
# 	PATH=/$wdir/bazel/output:$PATH
# cd /$wdir
# wget https://dl.fedoraproject.org/pub/epel/epel-release-latest-7.noarch.rpm && \
#         sudo rpm -ivh epel-release-latest-7.noarch.rpm && \
# sudo pip install portpicker scipy
# git clone --recurse-submodules https://github.com/tensorflow/tensorflow && \
#         cd tensorflow && \
#         git checkout v1.0.1 && \
# 	patch -p1 < /$wdir/patches/10-cudnn-dir.patch && \
#         patch -p1 < /$wdir/patches/30-llvm-target-triple-to-powerpc64le.patch && \
#         patch -p1 < /$wdir/patches/40-jemalloc-support.patch && \
# 	patch -p1 < /$wdir/patches/cast_op_test_ppc64le.patch && \
# 	patch -p1 < /$wdir/patches/fix_for_cast_op_benchmark_and_rnn_op_benchmark.patch && \
# 	patch -p1 < /$wdir/patches/Fix_for_summary_image_op_test_on_ppc64le.patch && \
# 	patch -p1 < /$wdir/patches/larger-tolerence-in-linalg_grad_test.patch && \
# 	patch -p1 < /$wdir/patches/platform_profile_utils_cpu_utils_test_ppc64le.patch && \
# 	patch -p1 < /$wdir/patches/sparse_matmul_op_ppc.patch && \
#         export CC_OPT_FLAGS="-mcpu=power8 -mtune=power8" && \
#         export GCC_HOST_COMPILER_PATH=/usr/bin/gcc && \
#         export PYTHON_BIN_PATH=/usr/bin/python && \
#         export USE_DEFAULT_PYTHON_LIB_PATH=1 && \
#         export TF_NEED_GCP=1 && \
#         export TF_NEED_HDFS=1 && \
#         export TF_NEED_JEMALLOC=1 && \
#         export TF_ENABLE_XLA=1 && \
#         export TF_NEED_OPENCL=0 && \
#         export TF_NEED_CUDA=1 && \
# 	export TF_CUDA_VERSION=8.0 && \
# 	export CUDA_TOOLKIT_PATH=/usr/local/cuda-8.0 && \
# 	export TF_CUDA_COMPUTE_CAPABILITIES=3.5,3.7,5.2,6.0 && \
# 	export CUDNN_INSTALL_PATH=/usr/local/cuda-8.0 && \
# 	export TF_CUDNN_VERSION=5 && \
#         ./configure && \
#         bazel build --config=opt --config=cuda //tensorflow/tools/pip_package:build_pip_package --local_resources=32000,8,1.0 && \
#         sudo bazel-bin/tensorflow/tools/pip_package/build_pip_package /tmp/tensorflow_pkg && \
#         sudo pip install /tmp/tensorflow_pkg/tensorflow-1.0.1* && \
# 	export LD_LIBRARY_PATH="/usr/local/cuda/lib64:/usr/local/cuda/extras/CUPTI/lib64:$LD_LIBRARY_PATH" && \
#         bazel test --config=opt --config=cuda -k --jobs 1 //tensorflow/...

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"