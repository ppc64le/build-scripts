#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : keras
# Version       : v2.15.0
# Source repo   : https://github.com/cran/keras
# Tested on     : UBI:9.3
# Language      : R
# Script License: Apache License, Version 2 or later
# Maintainer    : stutiibm <Stuti.Wali@ibm.com>
# -----------------------------------------------------------------------------
# WARNING: Auto-migrated script - REVIEW REQUIRED
#   - Original: keras_ubi_9.3.sh
#   - Has pre_packages callback
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="keras"
PACKAGE_VERSION="${1:-v2.15.0}"  # PACKAGE_VERSION updated based on github_tags_mapping.json input file
PACKAGE_URL="https://github.com/cran/keras"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="R-core R-core-devel cmake gcc gcc-c++ gcc-gfortran git libtirpc.ppc64le llvm make openssl-devel sudo wget xz yum-utils"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# OPTIONAL: Callback functions for custom logic
# =============================================================================

# Add extra repos before package install (extracted from original script)
pre_packages() {
    dnf config-manager --add-repo https://mirror.stream.centos.org/9-stream/AppStream/ppc64le/os/
    dnf config-manager --add-repo https://mirror.stream.centos.org/9-stream/BaseOS/ppc64le/os/
    dnf config-manager --add-repo https://mirror.stream.centos.org/9-stream/CRB/ppc64le/os/
}

# REVIEW - following code was not auto-migrated. See PORTING-NOTES.md for details.
# wget http://mirror.centos.org/centos/RPM-GPG-KEY-CentOS-Official
# mv RPM-GPG-KEY-CentOS-Official /etc/pki/rpm-gpg/.
# rpm --import /etc/pki/rpm-gpg/RPM-GPG-KEY-CentOS-Official
# R --version
# cd ..
# if ! R -e "install.packages('$PACKAGE_NAME', dependencies = TRUE, repos = 'http://cran.rstudio.com/')";then
# if ! R CMD build $PACKAGE_NAME --no-build-vignettes; then
# if ! R CMD INSTALL $PACKAGE_NAME; then
# if ! R CMD check $PACKAGE_NAME --no-build-vignettes --ignore-vignettes --no-manual; then

# =============================================================================
# Execute the build (invokes the R template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/r.sh"