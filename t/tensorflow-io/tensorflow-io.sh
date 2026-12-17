#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : tensorflow-io
# Version       : v0.35.0
# Source repo   : https://github.com/tensorflow/io
# Tested on     : UBI:9.3
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Stuti Wali <Stuti.Wali@ibm.com>
#
# Disclaimer    : This script has been tested in root mode on given
# ==========      platform using the mentioned version of the package.
#                 It may not work as expected with newer versions of the
#                 package and/or distribution. In such case, please
#                 contact "Maintainer" of this script.
#
# -----------------------------------------------------------------------------
# BLOCKED: Cannot port to Python template
# ========================================
#
# This package CANNOT be converted to the invocable template format.
# The Python template uses `python -m build` (PEP 517) but tensorflow-io
# requires Bazel and building TensorFlow itself from source.
#
# REASONS FOR BLOCKING:
#
# 1. BUILD SYSTEM: Uses Bazel, not pip/setuptools/PEP-517
#    - The template's `python -m build` is fundamentally incompatible
#    - Requires Bazel 6.1.0 built from source (~30 min compile)
#    - Uses custom bazelrc configuration for ppc64le
#
# 2. DEPENDENCY CHAIN - Must build these from source:
#    - GCC 12 toolset (with custom PATH/LD_LIBRARY_PATH setup)
#    - HDF5 1.12.1 (threadsafe build with C++/Fortran support)
#    - h5py 3.13.0 (linked against custom HDF5, not system)
#    - OpenBLAS 0.3.29 (with POWER9 optimizations, BFLOAT16)
#    - patchelf (not available in UBI repos)
#    - libtirpc (with krb5 support)
#    - TensorFlow 2.14.1 (full Bazel build, ~2+ hours on ppc64le)
#
# 3. EXTERNAL PATCHES REQUIRED:
#    - tf_2.14.1_fix.patch (from ppc64le/build-scripts)
#    - tf-io-gcs-filesystem.patch (from ppc64le/build-scripts)
#    These are architecture-specific fixes not upstream
#
# 4. TWO SEPARATE WHEEL BUILDS:
#    - tensorflow_io_gcs_filesystem (built first, installed as dependency)
#    - tensorflow_io (depends on GCS filesystem wheel)
#
# 5. ENVIRONMENT COMPLEXITY:
#    - 50+ environment variables for TensorFlow/Bazel compatibility
#    - Custom tf_io.bazelrc generated at build time
#    - System library symlinks (libctf.so.0)
#
# 6. BUILD TIME: ~3-4 hours on ppc64le (most time in TensorFlow build)
#
# RECOMMENDATION:
# Continue using the legacy build script at:
#   build-scripts/t/tensorflow-io/tensorflow-io_ubi_9.3.sh
#
# FUTURE CONSIDERATIONS:
# - A dedicated bazel.sh template could support Bazel-based packages
# - Pre-built TensorFlow wheels would eliminate the main bottleneck
# - Container images with pre-built HDF5/OpenBLAS would reduce complexity
# -----------------------------------------------------------------------------

echo "=========================================================================="
echo "ERROR: tensorflow-io cannot be built using the Python template."
echo "=========================================================================="
echo ""
echo "This package requires:"
echo "  - Bazel build system (not pip/setuptools)"
echo "  - Building TensorFlow 2.14.1 from source"
echo "  - Building HDF5, OpenBLAS, and other dependencies from source"
echo "  - Platform-specific patches for ppc64le"
echo ""
echo "Please use the legacy build script instead:"
echo "  build-scripts/t/tensorflow-io/tensorflow-io_ubi_9.3.sh"
echo ""
echo "=========================================================================="
exit 1