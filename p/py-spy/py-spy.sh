#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : py-spy
# Version       : v0.4.2
# Source repo   : https://github.com/benfred/py-spy
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sharath P J <sharath.pj@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="py-spy"
PACKAGE_VERSION="${1:-v0.4.2}"
PACKAGE_URL="https://github.com/benfred/py-spy"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="cmake gcc-c++ git make openssl-devel python3-devel zip unzip zlib-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# CALLBACK: pre_build — update Rust toolchain and install build dependencies
# =============================================================================
pre_build() {
    log_info "Updating Rust toolchain to stable..."
    rustup default stable
    rustup update stable

    log_info "Installing build dependencies..."
    python -m pip install --upgrade pip setuptools wheel maturin
}

# =============================================================================
# CALLBACK: custom_wheel_metadata — ensure license file and SPDX identifier in dist-info
# =============================================================================
custom_wheel_metadata() {
    local metadata_file="$1"
    local pkg_dir="$2"
    local dist_info="$(dirname "$metadata_file")"

    log_info "Adding license file to wheel .dist-info"
    if [[ -f "LICENSE" ]]; then
        cp "LICENSE" "${dist_info}/LICENSE"
    elif [[ -f "LICENSE.md" ]]; then
        cp "LICENSE.md" "${dist_info}/LICENSE"
    elif [[ -f "LICENSE.txt" ]]; then
        cp "LICENSE.txt" "${dist_info}/LICENSE"
    fi

    if grep -q "^License:" "$metadata_file"; then
        sed -i 's/^License: .*/License: MIT/' "$metadata_file"
    else
        sed -i '/^Metadata-Version:/a License: MIT' "$metadata_file"
    fi
}

# =============================================================================
# CALLBACK: pre_test — ensure stable Rust toolchain and install test dependencies
# =============================================================================
pre_test() {
    log_info "Updating Rust toolchain to stable for test environment..."
    rustup default stable

    log_info "Installing build backend and test dependencies..."
    python -m pip install --upgrade pip setuptools wheel maturin
}

# =============================================================================
# CALLBACK: custom_test_command — verify py-spy binary and run functional dump test
# =============================================================================
custom_test_command() {
    log_info "Verifying py-spy binary..."
    py-spy --version

    log_info "Running functional test with py-spy dump..."
    python - <<'PYEOF'
import subprocess
import sys
import time

# Start a long-running Python process to profile
target = subprocess.Popen(
    [sys.executable, '-c',
     'import time\n'
     'while True:\n'
     '    time.sleep(0.1)\n'],
)

try:
    # Give the target process a moment to start
    time.sleep(1)

    result = subprocess.run(
        ['py-spy', 'dump', '--pid', str(target.pid)],
        capture_output=True,
        text=True,
        timeout=15,
    )

    if result.returncode != 0:
        print(f"py-spy dump failed (rc={result.returncode}):\n{result.stderr}")
        sys.exit(1)

    if not result.stdout.strip():
        print("py-spy dump produced no output")
        sys.exit(1)

    print("py-spy dump test passed")
    print(result.stdout[:200])
finally:
    target.terminate()
    target.wait()
PYEOF
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"