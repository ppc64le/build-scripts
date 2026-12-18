#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : clickhouse-connect
# Version       : v1.11.0
# Source repo   : https://github.com/ClickHouse/clickhouse-connect
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sai Kiran Nukala <Sai Kiran Nukala@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="clickhouse-connect"
PACKAGE_VERSION="${1:-v1.11.0}"
PACKAGE_URL="https://github.com/ClickHouse/clickhouse-connect"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="python3-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# CALLBACK: post_clone — read the setuptools requirement from pyproject.toml
# =============================================================================
post_clone() {
    log_info "Reading setuptools version requirement from pyproject.toml"
    if [[ -f "pyproject.toml" ]]; then
        setuptools_req="$(grep -o '"setuptools[^"]*"' pyproject.toml | head -1 | tr -d '"')"
        if [[ -n "$setuptools_req" ]]; then
            SETUPTOOLS_VERSION="${setuptools_req#setuptools}"
            SETUPTOOLS_VERSION="${SETUPTOOLS_VERSION//[[:space:]]/}"
            log_info "Using SETUPTOOLS_VERSION='${SETUPTOOLS_VERSION}' from pyproject.toml"
        else
            log_info "No setuptools pin found in pyproject.toml — using template default"
        fi
    else
        SETUPTOOLS_VERSION="<82"
        log_info "No pyproject.toml found — falling back to SETUPTOOLS_VERSION='${SETUPTOOLS_VERSION}'"
    fi
}

# =============================================================================
# CALLBACK: pre_build — install the Cython pin required by --no-isolation builds
# =============================================================================
# The Cython pin differs between releases (e.g. v0.7.19 needs ==3.0.10, 1.x needs
# >=3.1,<4) and --no-isolation verifies it, so take it from pyproject.toml.
# Since 1.x setup.py silently falls back to a pure Python build if the Cython
# extensions fail to compile; make that a hard failure.
pre_build() {
    export CLICKHOUSE_CONNECT_REQUIRE_C=1
    local cython_req
    cython_req="$(grep -ioE '"cython[^"]*"' pyproject.toml | head -n 1 | tr -d '"')"
    : "${cython_req:=cython>=3.1,<4}"

    log_info "Installing clickhouse-connect build dependencies: ${cython_req}"
    python -m pip install "${cython_req}"
}

# =============================================================================
# CALLBACK: pre_test — install build backend deps into the fresh test venv
# =============================================================================
pre_test() {
    log_info "Installing setuptools and wheel into the test venv"
    python -m pip install --upgrade pip setuptools wheel
}

# =============================================================================
# CALLBACK: custom_test_command — smoke tests against the installed wheel
# The upstream tests are not discovered by the template and the integration
# tests need a live ClickHouse server. Run from a temp directory outside the
# source tree so that Python resolves 'clickhouse_connect' from the installed
# wheel (which contains the compiled driverc extensions).
# =============================================================================
custom_test_command() {
    log_info "Running clickhouse-connect smoke tests"

    # C extensions are mandatory from 1.x on; 0.x may fall back to pure Python
    if [[ "${PACKAGE_VERSION#v}" == 0.* ]]; then
        export REQUIRE_C_EXT="false"
    else
        export REQUIRE_C_EXT="true"
    fi

    (
        cd "$(mktemp -d)" && python - <<'EOF'
import inspect
import os
from importlib.metadata import version

import clickhouse_connect

print("Test 1: Import and version")
assert "site-packages" in clickhouse_connect.__file__, "not the installed wheel"
print("Version:", version("clickhouse_connect"))

print("Test 2: Core submodule imports")
from clickhouse_connect.driver import client
from clickhouse_connect.driver.query import QueryResult
from clickhouse_connect.driver.exceptions import ClickHouseError, DatabaseError, OperationalError, ProgrammingError
from clickhouse_connect.datatypes import registry

print("Test 3: Native type system coverage")
from clickhouse_connect.datatypes.numeric import Int8, Int16, Int32, Int64, UInt8, UInt16, UInt32, UInt64, Float32, Float64
from clickhouse_connect.datatypes.string import String, FixedString
from clickhouse_connect.datatypes.temporal import Date, DateTime
from clickhouse_connect.datatypes.container import Array, Tuple
from clickhouse_connect.datatypes.special import UUID

print("Test 4: Client factory and get_client signature")
params = list(inspect.signature(clickhouse_connect.get_client).parameters.keys())
for required in ("host", "port", "username", "password"):
    assert required in params, f"Missing expected parameter: {required}"

print("Test 5: QueryResult construction")
qr = QueryResult(
    result_set=[[1, "foo"], [2, "bar"]],
    column_names=("id", "name"),
    column_types=(None, None),
    query_id="test-query-id",
    summary={},
)
assert len(qr.result_set) == 2
assert qr.column_names[0] == "id"

print("Test 6: Exception hierarchy")
assert issubclass(DatabaseError, ClickHouseError)
assert issubclass(OperationalError, DatabaseError)
assert issubclass(ProgrammingError, DatabaseError)

print("Test 7: HTTP client class is a subclass of Client")
from clickhouse_connect.driver.httpclient import HttpClient
from clickhouse_connect.driver.client import Client
assert issubclass(HttpClient, Client)

print("Test 8: C extensions were built and load without error")
try:
    from clickhouse_connect.driverc import dataconv, buffer
except ImportError:
    if os.environ.get("REQUIRE_C_EXT") == "true":
        raise
    print("C extension not available, pure-Python fallback in use")

print("Test 9: Compression codecs importable")
from clickhouse_connect.driver.compression import available_compression
assert isinstance(available_compression, list) and len(available_compression) > 0

print("Test 10: dict_copy does not mutate its input")
from clickhouse_connect.driver.common import dict_copy
d = {"a": 1, "b": 2}
assert dict_copy(d, {"c": 3}) == {"a": 1, "b": 2, "c": 3}
assert "c" not in d

print("All smoke tests passed")
EOF
    )
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
