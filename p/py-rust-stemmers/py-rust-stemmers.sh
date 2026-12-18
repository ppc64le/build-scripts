#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : py-rust-stemmers
# Version       : v0.1.8
# Source repo   : https://github.com/qdrant/py-rust-stemmers
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Pooja Shah <Pooja.Shah4@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="py-rust-stemmers"
PACKAGE_VERSION="${1:-v0.1.8}"
PACKAGE_URL="https://github.com/qdrant/py-rust-stemmers"

# Accept both 0.1.8 and v0.1.8 — upstream tags are v-prefixed
PACKAGE_VERSION="v${PACKAGE_VERSION#v}"

# =============================================================================
# REQUIRED: Dependencies
# Note: rust/cargo and gcc-toolset-13 are provided by the container image
# =============================================================================
RH_DEP_PKGS="git python3-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# Limit rustc parallelism and disable LTO to stay under the 8g container memory limit
export CARGO_BUILD_JOBS=2
export CARGO_PROFILE_RELEASE_LTO=off

# =============================================================================
# CALLBACK: pre_build — set up stable Rust toolchain and install maturin
# =============================================================================
pre_build() {
    log_info "Setting up stable Rust toolchain..."
    rustup default stable

    log_info "Using Rust: $(rustc --version)"
    log_info "Using Cargo: $(cargo --version)"

    log_info "Installing maturin build backend (build runs with --no-isolation)..."
    python -m pip install "maturin>=1.0,<2.0"
}

# =============================================================================
# CALLBACK: pre_test — set up Rust toolchain in test venv and install build backend deps
# =============================================================================
pre_test() {
    log_info "Setting up stable Rust toolchain for test environment..."
    rustup default stable

    log_info "Installing setuptools, wheel and pip into test venv..."
    python -m pip install --upgrade pip setuptools wheel
}

# =============================================================================
# CALLBACK: custom_test_command — smoke test the stemmers, then run upstream tests
# =============================================================================
custom_test_command() {
    log_info "Running version check and stemming smoke test..."
    python -c "import importlib.metadata; print('version:', importlib.metadata.version('py-rust-stemmers'))"
    python - <<'EOF'
from py_rust_stemmers import SnowballStemmer

stemmer = SnowballStemmer("english")
result = stemmer.stem_word("running")
assert result == "run", f"Expected 'run', got '{result}'"
print("english stemmer: OK")

stemmer_de = SnowballStemmer("german")
result_de = stemmer_de.stem_word("laufenden")
assert isinstance(result_de, str) and len(result_de) > 0, f"Unexpected result: {result_de}"
print("german stemmer: OK")
EOF

    log_info "Running upstream test suite..."
    python -m pytest --import-mode=importlib -o "addopts=" --disable-warnings
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"