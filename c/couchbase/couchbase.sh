#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : couchbase
# Version       : 4.6.2
# Source repo   : https://github.com/couchbase/couchbase-python-client
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <sai.kiran.nukala@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

PACKAGE_NAME="couchbase"
PACKAGE_VERSION="${1:-4.6.2}"
PACKAGE_URL="https://github.com/couchbase/couchbase-python-client"

RH_DEP_PKGS="openssl-devel zlib-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# CALLBACK: pre_build — install CMake-based build tooling and limit build parallelism
# =============================================================================
pre_build() {
    # Allow CMake/CPM to download C++ dependencies at build time
    export PYCBC_USE_CPM_CACHE=false

    # Limit CMake build concurrency to avoid the OOM killer during C++ compilation
    export CMAKE_BUILD_PARALLEL_LEVEL="${CMAKE_BUILD_PARALLEL_LEVEL:-2}"

    log_info "Installing Python build dependencies (cmake, scikit-build, ninja)"
    python -m pip install cmake scikit-build ninja
}

# =============================================================================
# CALLBACK: pre_test — install setuptools and wheel into the fresh test venv
# =============================================================================
pre_test() {
    log_info "Installing pip, setuptools and wheel into the test venv"
    python -m pip install --upgrade pip setuptools wheel
}

# =============================================================================
# CALLBACK: custom_test_command — smoke test installed wheel (upstream tests need a live cluster)
# =============================================================================
custom_test_command() {
    log_info "Running couchbase smoke tests from /tmp (upstream suite requires a live Couchbase cluster)"

    (
        cd /tmp && python - <<'EOF'
import importlib.metadata
import couchbase

# Verify package resolves to the installed wheel, not the source tree
assert "site-packages" in couchbase.__file__, f"Imported from source tree instead of installed wheel: {couchbase.__file__}"
print(f"couchbase {couchbase.__version__} from {couchbase.__file__}")

print(f"couchbase metadata version: {importlib.metadata.version('couchbase')}")

from couchbase.auth import PasswordAuthenticator, CertificateAuthenticator
assert PasswordAuthenticator("user", "pass") is not None

from couchbase.options import ClusterOptions
assert ClusterOptions(PasswordAuthenticator("u", "p")) is not None

from couchbase.exceptions import (
    CouchbaseException,
    DocumentNotFoundException,
    TimeoutException,
    AuthenticationException,
)

from couchbase.n1ql import N1QLQuery
assert N1QLQuery("SELECT 1") is not None

from couchbase.search import SearchOptions, TermQuery
assert TermQuery("hello", field="name") is not None

from couchbase.management.buckets import BucketManager
from couchbase.management.collections import CollectionManager
from couchbase.management.users import UserManager

from couchbase.analytics import AnalyticsQuery, AnalyticsScanConsistency
assert AnalyticsQuery("SELECT 1") is not None

from acouchbase.cluster import Cluster as AsyncCluster
assert AsyncCluster is not None

from couchbase.transactions import Transactions
assert Transactions is not None

print("All couchbase smoke tests passed successfully.")
EOF
    )
}

source "${SCRIPT_DIR}/../../v2-templates/python.sh"
