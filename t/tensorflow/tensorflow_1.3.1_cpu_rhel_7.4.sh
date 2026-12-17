#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : TF_1.3.1
# Version       : 1.3.1
# Source repo   : https://github.com/tensorflow/tensorflow
# Tested on     : rhel_7.4
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sandip Giri <sgiri@us.ibm.com>
# -----------------------------------------------------------------------------
# WARNING: Auto-migrated script - REVIEW REQUIRED
#   - Original: tensorflow_1.3.1_cpu_rhel_7.4.sh
#   - Has patch commands
#   - Has workaround commands
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="TF_1.3.1"
PACKAGE_VERSION="${1:-1.3.1}"
PACKAGE_URL="https://github.com/tensorflow/tensorflow"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="&& atlas-devel.ppc64le autoconf blas-devel.ppc64le curl gcc-c++ gcc-gfortran.ppc64le git hdf5-devel.ppc64le install java-1.8.0-openjdk-devel.ppc64le lapack-devel.ppc64le libcurl-devel.ppc64le libtool make numpy openblas-devel.ppc64le patch pip python-devel.ppc64le python-pip python-virtualenv.noarch python-wheel sudo swig unzip wget which zip"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# OPTIONAL: Custom environment variables (from original script)
# =============================================================================
export JRE_HOME=${JAVA_HOME}/jre

# =============================================================================
# OPTIONAL: Callback functions for custom logic
# =============================================================================

# Apply patches after cloning (extracted from original script)
post_clone() {
    # TODO: Review and update patch commands from original script
    openblas-devel.ppc64le python-virtualenv.noarch libcurl-devel.ppc64le patch hdf5-devel.ppc64le gcc-gfortran.ppc64le && \
    patch -p1 < $wdir/patches_cpu/sparse_matmul_op_ppc_TF1.3.1.patch && \
    patch -p1 < $wdir/patches_cpu/update-highwayhash_TF1.3.1.patch && \
    patch -p1 < $wdir/patches_cpu/denormal_test_ppc_TF1.3.1.patch && \
    patch -p1 < $wdir/patches_cpu/Fix_for_summary_image_op_test_on_ppc64le.patch && \
}

# Apply workarounds after cloning (extracted from original script)
# TODO: Merge with post_clone if both exist
_apply_workarounds() {
    sed -i -e '20 a import com.google.errorprone.BaseErrorProneJavaCompiler;' ./src/java_tools/buildjar/java/com/google/devtools/build/buildjar/javac/plugins/errorprone/ErrorPronePlugin.java && \
    sed -i -e  '34d' ./src/java_tools/buildjar/java/com/google/devtools/build/buildjar/javac/plugins/errorprone/ErrorPronePlugin.java && \
    sed -i -e  '69d' ./src/java_tools/buildjar/java/com/google/devtools/build/buildjar/javac/plugins/errorprone/ErrorPronePlugin.java && \
    sed -i -e '68 a BaseErrorProneJavaCompiler.setupMessageBundle(context);'  ./src/java_tools/buildjar/java/com/google/devtools/build/buildjar/javac/plugins/errorprone/ErrorPronePlugin.java && \
    sed -i -e 's/__dict__/_asdict()/' tensorflow/tools/docs/pretty_docs.py
}

# REVIEW - following code was not auto-migrated. See PORTING-NOTES.md for details.
# export JAVA_HOME=/usr/lib/jvm/java-1.8.0-openjdk
# export JRE_HOME=${JAVA_HOME}/jre
# export PATH=${JAVA_HOME}/bin:$PATH
# wdir=`pwd`
#         wget https://storage.googleapis.com/golang/go1.8.1.linux-ppc64le.tar.gz && \
#         sudo tar -C /usr/local -xzf go1.8.1.linux-ppc64le.tar.gz && \
# export PATH=$PATH:/usr/local/go/bin
# cd $wdir
# mkdir bazel && cd bazel && \
#         wget https://github.com/bazelbuild/bazel/releases/download/0.5.4/bazel-0.5.4-dist.zip  && \
#         unzip bazel-0.5.4-dist.zip  && \
# 	chmod -R +w . && \
# 	sed -i -e '20 a import com.google.errorprone.BaseErrorProneJavaCompiler;' ./src/java_tools/buildjar/java/com/google/devtools/build/buildjar/javac/plugins/errorprone/ErrorPronePlugin.java && \
# 	sed -i -e  '34d' ./src/java_tools/buildjar/java/com/google/devtools/build/buildjar/javac/plugins/errorprone/ErrorPronePlugin.java && \
# 	sed -i -e  '69d' ./src/java_tools/buildjar/java/com/google/devtools/build/buildjar/javac/plugins/errorprone/ErrorPronePlugin.java && \
# 	sed -i -e '68 a BaseErrorProneJavaCompiler.setupMessageBundle(context);'  ./src/java_tools/buildjar/java/com/google/devtools/build/buildjar/javac/plugins/errorprone/ErrorPronePlugin.java && \
#         ./compile.sh && \
# 	export PATH=$PATH:$wdir/bazel/output
# cd $wdir
# wget https://dl.fedoraproject.org/pub/epel/epel-release-latest-7.noarch.rpm && \
#         sudo rpm -ivh epel-release-latest-7.noarch.rpm && \
#         sudo pip install six wheel portpicker scipy==1.0.0 scikit-learn && \
#         sudo touch /usr/include/stropts.h
# git clone --recurse-submodules https://github.com/tensorflow/tensorflow && \
# 	unzip patches_cpu.zip && \
#         cd tensorflow && \
#         git checkout v1.3.1 && \
#         patch -p1 < $wdir/patches_cpu/sparse_matmul_op_ppc_TF1.3.1.patch && \
#         patch -p1 < $wdir/patches_cpu/update-highwayhash_TF1.3.1.patch && \
#         patch -p1 < $wdir/patches_cpu/denormal_test_ppc_TF1.3.1.patch && \
# 	patch -p1 < $wdir/patches_cpu/Fix_for_summary_image_op_test_on_ppc64le.patch && \
# 	patch -p1 < $wdir/patches_cpu/fix_for_session_list_devices_test.patch && \
# 	patch -p1 < $wdir/patches_cpu/minor_change_in_tolerance_to_pass_resnet_v1_test_on_ppc64le.patch && \
#         cp $wdir/patches_cpu/packetmath_altivec.patch  $wdir/tensorflow/third_party/eigen3/ && \
#         patch -p1 < $wdir/patches_cpu/need_to_apply_packetmath_altivec.patch && \
#         export CC_OPT_FLAGS="-mcpu=power8 -mtune=power8" && \
#         export GCC_HOST_COMPILER_PATH=/usr/bin/gcc && \
#         export PYTHON_BIN_PATH=/usr/bin/python && \
#         export USE_DEFAULT_PYTHON_LIB_PATH=1 && \
#         export TF_NEED_GCP=1 && \
#         export TF_NEED_HDFS=1 && \
#         export TF_NEED_JEMALLOC=1 && \
#         export TF_ENABLE_XLA=1 && \
#         export TF_NEED_OPENCL=0 && \
#         export TF_NEED_CUDA=0 && \
# 	export TF_NEED_MKL=0 && \
# 	export TF_NEED_VERBS=0 && \
# 	export TF_NEED_MPI=0 && \
# 	export TF_CUDA_CLANG=0 && \
#         ./configure && \
#         bazel build -c opt  //tensorflow/tools/pip_package:build_pip_package --local_resources=32000,8,1.0 && \
#         sudo bazel-bin/tensorflow/tools/pip_package/build_pip_package /tmp/tensorflow_pkg && \
#         sudo pip install /tmp/tensorflow_pkg/tensorflow-1.3.* && \
# 	sed -i -e 's/__dict__/_asdict()/' tensorflow/tools/docs/pretty_docs.py

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"