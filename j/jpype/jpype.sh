#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : jpype
# Version       : v1.5.0
# Source repo   : https://github.com/jpype-project/jpype
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Stuti.Wali@ibm.com
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="jpype"
PACKAGE_VERSION="${1:-v1.5.0}"
PACKAGE_URL="https://github.com/jpype-project/jpype"

# =============================================================================
# REQUIRED: Dependencies
# JPype is a Java-Python bridge and needs OpenJDK 11 (javac/JNI headers) to build
# =============================================================================
RH_DEP_PKGS="git python3-devel python3-pip java-11-openjdk java-11-openjdk-devel openssl-devel openblas-devel bzip2-devel libffi-devel zlib-devel sqlite-devel"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# CALLBACK: pre_clone — set JAVA_HOME and PATH to OpenJDK 11 for build and tests
# =============================================================================
pre_clone() {
    log_info "Setting up Java environment..."

    if [[ -d "/usr/lib/jvm/java-11-openjdk" ]]; then
        export JAVA_HOME=/usr/lib/jvm/java-11-openjdk
    else
        export JAVA_HOME=$(dirname $(dirname $(readlink -f $(which java))))
    fi

    export PATH=$JAVA_HOME/bin:$PATH
    log_info "JAVA_HOME set to: $JAVA_HOME"
    log_info "Java version: $(java -version 2>&1 | head -n1)"
}

# =============================================================================
# CALLBACK: post_clone — download the JDBC drivers used by the SQL tests
# =============================================================================
post_clone() {
    log_info "Downloading JDBC drivers (sqlite-jdbc, hsqldb, h2) for tests..."

    wget -q https://repo1.maven.org/maven2/org/xerial/sqlite-jdbc/3.42.0.0/sqlite-jdbc-3.42.0.0.jar -O sqlite-jdbc.jar \
    && wget -q https://repo1.maven.org/maven2/org/hsqldb/hsqldb/2.7.2/hsqldb-2.7.2.jar -O hsqldb.jar \
    && wget -q https://repo1.maven.org/maven2/com/h2database/h2/1.4.200/h2-1.4.200.jar -O h2.jar

    log_info "JDBC drivers downloaded successfully"
}

# =============================================================================
# CALLBACK: pre_test — install test dependencies and compile Java test fixtures
# =============================================================================
pre_test() {
    log_info "Installing test dependencies into the test venv"
    python -m pip install jedi typing_extensions

    # numpy 2.x is not supported by jpype v1.5.0
    if [[ "${PACKAGE_VERSION#v}" == "1.5.0" ]]; then
        python -m pip install "numpy<2"
    else
        python -m pip install numpy
    fi

    if [[ -f "test-requirements.txt" ]]; then
        python -m pip install -r test-requirements.txt
    fi

    log_info "Compiling Java test fixtures..."
    mkdir -p test/classes
    find test -name "*.java" | xargs javac -source 8 -target 8 -d test/classes 2>/dev/null || {
        log_warn "Some Java fixtures failed to compile, continuing..."
    }
}

# =============================================================================
# CALLBACK: custom_test_command — run the JPype suite with JNI checks and the JDBC jars on CLASSPATH
# =============================================================================
custom_test_command() {
    export CLASSPATH="$(pwd)/test/classes:$(pwd)/h2.jar:$(pwd)/hsqldb.jar:$(pwd)/sqlite-jdbc.jar"

    # Test helpers spawn `python -c "import jpype; jpype.startJVM()"`. Without this,
    # cwd lands on sys.path and the source-tree jpype/ (no org.jpype.jar) shadows the
    # installed wheel. Also keeps `python -m pytest` from adding cwd. Requires Python >= 3.11.
    export PYTHONSAFEPATH=1

    log_info "CLASSPATH: $CLASSPATH"
    log_info "Running JPype tests (--checkjni enables JNI checking, --fast skips slow tests)"

    python -c "import jpype; import _jpype; print('JPype native module loaded OK')" \
    && python -m pytest \
        -o "addopts=" \
        -v \
        test/jpypetest \
        --checkjni \
        --fast \
        --disable-warnings
}

# =============================================================================
# Source the Python template to execute the build workflow
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
