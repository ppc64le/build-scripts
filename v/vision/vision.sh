#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : vision
# Version       : v0.16.2
# Source repo   : https://github.com/pytorch/vision
# Tested on     : UBI:9.3
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Stuti Wali <Stuti.Wali@ibm.com>
# -----------------------------------------------------------------------------
# WARNING: Auto-migrated script - REVIEW REQUIRED
#   - Original: vision_ubi_9.3.sh
#   - Has patch commands
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="vision"
PACKAGE_VERSION="${1:-v0.16.2}"
PACKAGE_URL="https://github.com/pytorch/vision"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="bzip2-devel cmake freetype-devel gcc gcc-c++ gcc-gfortran git libffi-devel libjpeg-devel libomp-devel make meson ninja-build openblas-devel openssl-devel procps-ng python python-devel python-pip sqlite-devel unzip wget zip zlib-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# OPTIONAL: Custom environment variables (from original script)
# =============================================================================
export LD_LIBRARY_PATH=/usr/lib64/libopenblas.so.0:$LD_LIBRARY_PATH

# =============================================================================
# OPTIONAL: Callback functions for custom logic
# =============================================================================

# Apply patches after cloning (extracted from original script)
post_clone() {
    # TODO: Review and update patch commands from original script
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/p/pytorch/pytorch_v2.0.1.patch
echo "---------------------------------------------Patching pytorch-------------------------------------------------------------"
    git apply ./pytorch_v2.0.1.patch
python setup.py install
    wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/p/pytorch/pytorch_v2.0.1.patch
    git apply ./pytorch_v2.0.1.patch
    git apply ./pytorch_v2.0.1.patch
}

# REVIEW - following code was not auto-migrated. See PORTING-NOTES.md for details.
# export LD_LIBRARY_PATH=/usr/lib64/libopenblas.so.0:$LD_LIBRARY_PATH
# curl https://sh.rustup.rs -sSf | sh -s -- -y
# source "$HOME/.cargo/env"
# pip install wheel scipy ninja build pytest "numpy<2.0" setuptools
# git clone --recursive https://github.com/pytorch/pytorch.git
# cd pytorch
# git checkout v2.1.2
# git submodule sync
# git submodule update --init --recursive
# pip install -r requirements.txt
# wget https://raw.githubusercontent.com/ppc64le/build-scripts/refs/heads/master/p/pytorch/pytorch_v2.0.1.patch
# git apply ./pytorch_v2.0.1.patch
# python setup.py install
# cd ..
# pip install setuptools meson meson-python cython
# pip install pytest-mock pytest-xdist pytest-timeout
# if ! (pip install . --no-build-isolation); then
# if !(pytest -v test/ --dist=loadfile -n 1 -p no:warnings \
#     --ignore=test/test_backbone_utils.py \
#     --ignore=test/test_models.py \
#     --ignore=test/test_transforms.py \
#     --ignore=test/test_transforms_v2_functional.py \
#     -k "not test_draw_boxes"); then

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"