#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : mysql-server
# Version       : mysql-8.4.4
# Source repo   : https://github.com/mysql/mysql-server
# Tested on     : UBI:9.6
# Language      : C/C++
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <sai.kiran.nukala@ibm.com>


SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="mysql-server"
PACKAGE_VERSION="${1:-mysql-8.4.4}"
PACKAGE_URL="https://github.com/mysql/mysql-server"

# =============================================================================
# Artifact Declaration (Tier 0 - no dependencies)
# =============================================================================
PROVIDES_ARTIFACT="mysql-server"
ARTIFACT_VERSION="${PACKAGE_VERSION#v}"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ gcc-toolset-13 gcc-toolset-13-gcc gcc-toolset-13-gcc-c++ make cmake openssl openssl-devel ncurses-devel wget"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# Build Configuration
# =============================================================================
SKIP_TESTS="true"
LICENSE_SPDX="GPL-2.0-only"

# =============================================================================
# CALLBACK: custom_install — client-only cmake build installed into the artifact directory
# =============================================================================
custom_install() {
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${ARTIFACT_VERSION}")"

    if [[ ! -f "${ARTIFACT_DIR}/env.sh" ]]; then
        log_info "Building MySQL client library ${PACKAGE_VERSION} to ${ARTIFACT_DIR}"
        mkdir -p "${ARTIFACT_DIR}" build-client
        cd build-client

        # 8.4 bundles libtirpc (WITH_TIRPC=bundled) and downloads Boost automatically
        log_info "Configuring MySQL client-only build with cmake"
        cmake .. \
            -DCMAKE_INSTALL_PREFIX="${ARTIFACT_DIR}" \
            -DWITHOUT_SERVER=ON \
            -DWITH_SSL=system \
            -DWITH_TIRPC=bundled \
            -DWITH_UNIT_TESTS=OFF \
            -DENABLED_PROFILING=OFF \
            -DCMAKE_BUILD_TYPE=Release \
            -DDOWNLOAD_BOOST=1 \
            -DWITH_BOOST=/tmp/mysql-boost

        log_info "Building mysqlclient and libmysql targets"
        make -j"$(nproc)" mysqlclient libmysql

        # Server tools were not built (e.g. mysql_migrate_keyring), so a full install would fail
        log_info "Installing Development and SharedLibraries components"
        cmake --install . --component Development
        cmake --install . --component SharedLibraries

        cd ..
    else
        log_info "mysql-server artifact already exists at ${ARTIFACT_DIR}. Skipping build."
    fi
}

# =============================================================================
# CALLBACK: post_build — verify install, generate env.sh with MYSQL_CAPI and manifest
# =============================================================================
post_build() {
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${ARTIFACT_VERSION}")"

    log_info "Verifying libmysqlclient.so and mysql_config in ${ARTIFACT_DIR}"
    [[ -f "${ARTIFACT_DIR}/bin/mysql_config" ]] || { log_error "mysql_config missing from ${ARTIFACT_DIR}"; false; }
    ls "${ARTIFACT_DIR}"/lib/libmysqlclient.so* >/dev/null 2>&1 || { log_error "libmysqlclient.so missing from ${ARTIFACT_DIR}"; false; }

    _cleanup_artifact "${ARTIFACT_DIR}"
    _copy_license "${ARTIFACT_DIR}"
    _generate_env_sh "${ARTIFACT_DIR}" "${PROVIDES_ARTIFACT}" "${ARTIFACT_VERSION}"

    # mysql-connector-python's cpydist reads MYSQL_CAPI to find the C API
    cat >> "${ARTIFACT_DIR}/env.sh" << EOF

# MySQL C API location (read by mysql-connector-python's cpydist)
export MYSQL_CAPI="${ARTIFACT_DIR}"
EOF

    # cpydist requires lib/plugin, lib/mysql/plugin or lib64/mysql/plugin to exist.
    # A client-only build has no server plugins, so create an empty one after cleanup
    # (cleanup removes empty directories).
    mkdir -p "${ARTIFACT_DIR}/lib/plugin"

    generate_artifact_manifest "${ARTIFACT_DIR}" \
        "${PROVIDES_ARTIFACT}" "${ARTIFACT_VERSION}" \
        "${PACKAGE_URL}" "${LICENSE_SPDX}"

    log_info "mysql-server artifact ready at ${ARTIFACT_DIR}"
}

# =============================================================================
# Execute the build
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/base.sh"
