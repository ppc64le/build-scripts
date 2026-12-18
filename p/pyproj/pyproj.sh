#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : pyproj
# Version       : 3.7.0
# Source repo   : https://github.com/pyproj4/pyproj
# Tested on     : UBI:9.6
# Language      : Python, Cython
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <sai.kiran.nukala@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="pyproj"
PACKAGE_VERSION="${1:-3.7.0}"
PACKAGE_URL="https://github.com/pyproj4/pyproj"

BUILD_DEPS=${BUILD_DEPS:-"proj.4:9.3.0 geos:3.12.1"}
# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ make cmake sqlite-devel libtiff-devel curl-devel openssl-devel python3-devel python3-pip"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# CALLBACK: post_clone
# Patch _crs.pyx for pyproj < 3.7.1: _CRS.__init__ used `const char *proj_string`
# which rejects Python str. Fix the signature to `str` and route the C call
# through cstrencode() (already imported in _crs.pyx for all affected versions).
# Fixed upstream in 3.7.1: https://github.com/pyproj4/pyproj/pull/1457
# =============================================================================
post_clone() {
    local pkg_ver=(${PACKAGE_VERSION//v/})
    pkg_ver=(${pkg_ver//./ })

    # Apply only for versions < 3.7.1 (i.e. 3.6.x and 3.7.0)
    if [[ ${pkg_ver[0]} -lt 3 ]] || \
       [[ ${pkg_ver[0]} -eq 3 && ${pkg_ver[1]} -lt 7 ]] || \
       [[ ${pkg_ver[0]} -eq 3 && ${pkg_ver[1]} -eq 7 && ${pkg_ver[2]} -lt 1 ]]; then
        log_info "Patching pyproj/_crs.pyx: fixing _CRS.__init__ const char * -> str (backport of 3.7.1 fix)"
        # Change the parameter type from C bytes to Python str
        sed -i 's/def __init__(self, const char \*proj_string):/def __init__(self, str proj_string):/' pyproj/_crs.pyx || return 1
        # Route the proj_create C call through cstrencode so it still gets bytes.
        # proj_create() is a C function that requires bytes; target the argument
        # line directly (indented under self.context, inside proj_create block).
        sed -i '/proj_create(/{n;n; s/^\(\s*\)proj_string,$/\1cstrencode(proj_string),/}' pyproj/_crs.pyx || return 1
        log_info "Patch applied successfully"
    fi
}

# =============================================================================
# CALLBACK: pre_build
# Install Cython; artifact env vars (PROJ_4_PREFIX, GEOS_PREFIX, LD_LIBRARY_PATH,
# PKG_CONFIG_PATH, etc.) are already exported by python.sh's BUILD_DEPS auto-source.
# =============================================================================
pre_build() {
    log_info "Installing Cython build dependency..."
    python -m pip install "cython>=3.0.0"
}

# =============================================================================
# CALLBACK: pre_test
# Re-source artifact environments into the test venv (exports don't carry over).
# =============================================================================
pre_test() {
    log_info "Installing build backend deps for test venv..."
    python -m pip install "cython>=3.0.0"
}

# =============================================================================
# CALLBACK: custom_test_command
# Run basic import and version check
# =============================================================================
custom_test_command() {
    log_info "Running pyproj import, version, and coordinate transform tests..."

    python -I - <<'EOF'
import pyproj

print("Imported from:", pyproj.__file__)
print(f'pyproj version: {pyproj.__version__}')
print(f'PROJ version: {pyproj.proj_version_str}')

# Test basic coordinate transformation
from pyproj import Transformer
transformer = Transformer.from_crs('EPSG:4326', 'EPSG:3857', always_xy=True)
x, y = transformer.transform(-122.4194, 37.7749)
print(f'Coordinate transform test: (-122.4194, 37.7749) -> ({x:.2f}, {y:.2f})')

# Basic sanity check on transformed values
assert abs(x - (-13627665.27)) < 1, f'X transform failed: {x}'
assert abs(y - 4547675.35) < 1, f'Y transform failed: {y}'
print('All tests passed!')
EOF
}

# =============================================================================
# Source the Python template to execute the build workflow
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"

