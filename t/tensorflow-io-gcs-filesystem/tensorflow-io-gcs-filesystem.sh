#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : tensorflow-io-gcs-filesystem
# Version       : v0.35.0
# Source repo   : https://github.com/tensorflow/io
# Tested on     : UBI:9.3
# Language      : Python (Bazel build)
# Script License: Apache License, Version 2 or later
# Maintainer    : Stuti Wali <Stuti.Wali@ibm.com>
#
# Disclaimer    : This script has been tested in root mode on given
# ==========      platform using the mentioned version of the package.
#                 It may not work as expected with newer versions of the
#                 package and/or distribution. In such case, please
#                 contact "Maintainer" of this script.
#
# PORTING STATUS: BLOCKED - Cannot use Python template
# ==============
# This package cannot be ported to the standard Python template because:
#
# 1. BUILD SYSTEM: Uses Bazel, not pip/setuptools/python-build
#    - Build command: bazel build //tensorflow_io_gcs_filesystem/...
#    - NOT: python -m build
#
# 2. TENSORFLOW DEPENDENCY: Requires building TensorFlow from source
#    - The package links against libtensorflow_framework.so.2
#    - TensorFlow must be built first (hours of compilation)
#    - Environment variables like TF_HEADER_DIR/TF_SHARED_LIBRARY_DIR required
#
# 3. EXTERNAL DEPENDENCIES BUILT FROM SOURCE:
#    - HDF5 1.12.1 (configure/make/make install)
#    - h5py 3.13.0 (pip install from source)
#    - OpenBLAS 0.3.29 (make with POWER9 optimizations)
#    - patchelf (bootstrap/configure/make)
#    - libtirpc (bootstrap/configure/make)
#    - Bazel 6.1.0 (compile.sh from source)
#
# 4. ARCHITECTURE-SPECIFIC: Targets ppc64le/POWER9
#    - Uses gcc-toolset-12
#    - POWER9-specific compiler flags (-mcpu, -mtune)
#    - 30MB patch for BoringSSL ppc64le support
#
# 5. TEST SYSTEM: Uses bazel test, not pytest
#    - bazel test //tensorflow_io/...
#
# RECOMMENDATION: Keep as standalone script (legacy format)
# The complexity and non-standard build system make template adoption infeasible.
# Consider creating a separate bazel.sh template if more Bazel packages need support.
#
# -----------------------------------------------------------------------------

echo "ERROR: This package requires the legacy build script format."
echo "The Python template does not support Bazel-based builds."
echo ""
echo "Use the legacy script at:"
echo "  build-scripts/t/tensorflow-io-gcs-filesystem/tensorflow-io-gcs-filesystem_ubi_9.3.sh"
echo ""
exit 1