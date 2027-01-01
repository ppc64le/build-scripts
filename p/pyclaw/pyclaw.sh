#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : pyclaw
# Version       : v5.12.0
# Source repo   : https://github.com/clawpack/pyclaw
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2.0 or later
# Maintainer    : Sanket-Kumbhar <Sanket.Kumbhar@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="pyclaw"
PACKAGE_VERSION="${1:-v5.12.0}"
PACKAGE_URL="https://github.com/clawpack/pyclaw"


NUMPY_ARTIFACT_VERSION="${NUMPY_ARTIFACT_VERSION:-v1.26.4}"
BUILD_DEPS="${BUILD_DEPS:-openblas numpy:${NUMPY_ARTIFACT_VERSION} }"
NOARCH="false"
PROVIDES_ARTIFACT="pyclaw"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc-c++ gfortran zlib-devel libjpeg-devel openblas-devel hdf5-devel pkg-config python3-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# OPTIONAL: Build configuration
# =============================================================================
SETUPTOOLS_VERSION="<70" # Required for legacy numpy.distutils support

# =============================================================================
# CALLBACK: post_clone — setup directory structure and patch setup.py
# =============================================================================
post_clone() {
    # The clawpack repo is a monorepo; pyclaw's setup.py lives under src/pyclaw/,
    # not at the repo root. All subsequent build steps must run from here.
    log_info "Navigating to pyclaw source subdirectory"
    cd src/pyclaw

    # setup.py declares 'pyclaw/examples' as a numpy.distutils subpackage
    # (config.add_subpackage('examples', subpackage_path='pyclaw/examples')),
    # but that directory does not exist in the repo — the actual examples live
    # at the monorepo root under examples/. Without this stub, the build fails
    # because numpy.distutils requires the declared subpackage path to exist
    # with an __init__.py at build time.
    log_info "Creating required directory structure for setup.py"
    mkdir -p pyclaw/examples
    touch pyclaw/examples/__init__.py

    # setup.py calls setup(**configuration(top_path='').todict()) with no version=
    # argument. numpy.distutils does not inject the version automatically, so the
    # built package would report UNKNOWN. This sed injects version='X.Y.Z' so that
    # 'pip show pyclaw' reports the correct version. The ${PACKAGE_VERSION#v} strip
    # removes the leading 'v' (v5.12.0 -> 5.12.0) to comply with PEP 440.
    log_info "Injecting package version into setup.py"
    sed -i "s/setup(\*\*configuration(top_path='').todict())/setup(version='${PACKAGE_VERSION#v}', **configuration(top_path='').todict())/" setup.py
}

# =============================================================================
# CALLBACK: pre_build — install build dependencies and configure Fortran environment
# =============================================================================
pre_build() {
    log_info "Installing NumPy wheel from artifact into build venv"
    local python_abi numpy_wheel numpy_site
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")
    numpy_wheel=$(find "${NUMPY_PREFIX}/wheels" -name "numpy-*-${python_abi}-${python_abi}-*.whl" 2>/dev/null | head -1)
    if [[ -n "${numpy_wheel}" ]]; then
        python -m pip install --force-reinstall --no-deps "${numpy_wheel}"
        numpy_site="${NUMPY_PREFIX}/lib/python$(python -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")/site-packages"
        log_info "Removing artifact site-packages from PYTHONPATH: ${numpy_site}"
        while [[ "${PYTHONPATH:-}" == "${numpy_site}" || "${PYTHONPATH:-}" == "${numpy_site}:"* ]]; do
            if [[ "${PYTHONPATH}" == "${numpy_site}" ]]; then unset PYTHONPATH; break; fi
            export PYTHONPATH="${PYTHONPATH#${numpy_site}:}"
        done
        python -c "import numpy; print('NumPy import path:', numpy.__file__)"
    else
        log_warn "No numpy wheel for ${python_abi} found in artifact — using artifact PYTHONPATH"
    fi

    log_info "Setting Fortran compiler environment variables"
    export F77=gfortran
    export F90=gfortran
    export FC=gfortran

    log_info "Installing build dependencies"
    python -m pip install matplotlib clawpack
}

# =============================================================================
# CALLBACK: pre_test — reinstall NumPy artifact wheel and test dependencies
# =============================================================================
pre_test() {
    log_info "Installing NumPy wheel from artifact into build venv"
    local python_abi numpy_wheel numpy_site
    python_abi=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")
    numpy_wheel=$(find "${NUMPY_PREFIX}/wheels" -name "numpy-*-${python_abi}-${python_abi}-*.whl" 2>/dev/null | head -1)
    if [[ -n "${numpy_wheel}" ]]; then
        python -m pip install --force-reinstall --no-deps "${numpy_wheel}"
        numpy_site="${NUMPY_PREFIX}/lib/python$(python -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")/site-packages"
        log_info "Removing artifact site-packages from PYTHONPATH: ${numpy_site}"
        while [[ "${PYTHONPATH:-}" == "${numpy_site}" || "${PYTHONPATH:-}" == "${numpy_site}:"* ]]; do
            if [[ "${PYTHONPATH}" == "${numpy_site}" ]]; then unset PYTHONPATH; break; fi
            export PYTHONPATH="${PYTHONPATH#${numpy_site}:}"
        done
        python -c "import numpy; print('NumPy import path:', numpy.__file__)"
    else
        log_warn "No numpy wheel for ${python_abi} found in artifact — using artifact PYTHONPATH"
    fi


    log_info "Setting Fortran compiler environment variables"
    export F77=gfortran F90=gfortran FC=gfortran

    log_info "Installing test dependencies"
    python -m pip install matplotlib clawpack
}

# =============================================================================
# CALLBACK: custom_test_command — simple import test
# =============================================================================
custom_test_command() {
    python -c "
import pyclaw
print('pyclaw imported from:', pyclaw.__file__)
print('pyclaw import test passed!')
"
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
