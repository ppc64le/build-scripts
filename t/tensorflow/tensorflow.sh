#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : tensorflow
# Version       : v2.18.1
# Source repo   : https://github.com/tensorflow/tensorflow
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Stuti Wali <Stuti.Wali@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="tensorflow"
PACKAGE_VERSION="${1:-v2.18.1}"
PACKAGE_URL="https://github.com/tensorflow/tensorflow"

# =============================================================================
# Artifact dependencies
# build_info.json pins exact versions per TensorFlow release and overrides
# BUILD_DEPS; this is the fallback when the script is run by hand.
# =============================================================================
_tf_ver="${PACKAGE_VERSION#v}"
_TF_MINOR="${_tf_ver#*.}"
_TF_MINOR="${_TF_MINOR%%.*}"

if [[ "${_TF_MINOR}" -le 17 ]]; then
    NUMPY_ARTIFACT_VERSION="${NUMPY_ARTIFACT_VERSION:-v1.26.4}"
else
    NUMPY_ARTIFACT_VERSION="${NUMPY_ARTIFACT_VERSION:-v2.0.2}"
fi
# h5py: TF 2.14 pins 3.9.0 in its lock but only requires h5py >= 2.9.0, so the
# same (newer) h5py artifact is used for every release.
H5PY_ARTIFACT_VERSION="${H5PY_ARTIFACT_VERSION:-3.13.0}"
BUILD_DEPS="${BUILD_DEPS:-numpy:${NUMPY_ARTIFACT_VERSION} hdf5 h5py:${H5PY_ARTIFACT_VERSION} bazel}"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git make cmake wget patch zip unzip rsync autoconf automake libtool python3 python3-devel python3-pip java-11-openjdk-devel openssl-devel libffi-devel sqlite-devel zlib-devel bzip2-devel libjpeg-devel freetype-devel libxcrypt-compat krb5-devel procps-ng"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""

# =============================================================================
# Build Configuration
# =============================================================================
LICENSE_SPDX="Apache-2.0"

# =============================================================================
# Version / Python compatibility check
# TensorFlow 2.14 - 2.15 : Python 3.9 - 3.11
# TensorFlow 2.16 - 2.19 : Python 3.9 - 3.12
# =============================================================================
_tf_py_minor=""
if [[ "${PYTHON_VERSION:-}" =~ 3\.([0-9]+) ]]; then
    _tf_py_minor="${BASH_REMATCH[1]}"
fi
_tf_unsupported_reason=""

if [[ -n "${_tf_py_minor}" ]]; then
    if [[ "${_TF_MINOR}" -le 15 ]] && [[ "${_tf_py_minor}" -ge 12 ]]; then
        _tf_unsupported_reason="TensorFlow ${_tf_ver} does not support Python 3.12+ (use Python 3.9-3.11)"
    elif [[ "${_TF_MINOR}" -le 19 ]] && [[ "${_tf_py_minor}" -ge 13 ]]; then
        _tf_unsupported_reason="TensorFlow ${_tf_ver} does not support Python 3.13+ (use Python 3.9-3.12)"
    elif [[ "${_tf_py_minor}" -lt 9 ]]; then
        _tf_unsupported_reason="TensorFlow ${_tf_ver} requires Python 3.9+"
    fi
fi

if [[ -n "${_tf_unsupported_reason}" ]]; then
    echo "UNSUPPORTED: ${_tf_unsupported_reason}"
    # No explicit exit: bash -e stops here, outside template callback control flow.
    false
fi
unset _tf_ver _tf_py_minor _tf_unsupported_reason

# =============================================================================
# CALLBACK: post_clone — apply the ppc64le patch and read the setuptools pin
# The ppc64le patch is required; the hook result is the patch status because the
# template runs hooks as `if ! hook`, which disables `set -e`.
# =============================================================================
post_clone() {
    local patch_file="${SCRIPT_DIR}/patches/tensorflow_${PACKAGE_VERSION}.patch"
    local patch_status=0

    if [[ ! -f "${patch_file}" ]]; then
        log_error "No ppc64le patch found for ${PACKAGE_VERSION}: ${patch_file}"
        patch_status=1
    elif git apply --reverse --check "${patch_file}" 2>/dev/null; then
        log_info "ppc64le patch already applied"
    elif git apply "${patch_file}"; then
        log_info "Applied ppc64le patch ${patch_file}"
    else
        log_error "ppc64le patch ${patch_file} failed to apply"
        patch_status=1
    fi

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
        # No pyproject.toml present — fall back to a safe upper bound
        SETUPTOOLS_VERSION="<82"
        log_info "No pyproject.toml found — falling back to SETUPTOOLS_VERSION='${SETUPTOOLS_VERSION}'"
    fi

    [[ ${patch_status} -eq 0 ]]
}

# =============================================================================
# Helper: JDK 11 for Bazel 6.x (not a hook, so `return` is allowed)
# =============================================================================
_tf_setup_java() {
    unset JAVA_HOME
    local candidate
    for candidate in \
        "/usr/lib/jvm/java-11-openjdk" \
        "/usr/lib/jvm/java-11" \
        "$(find /usr/lib/jvm -maxdepth 1 -name '*java-11*' 2>/dev/null | head -1)"; do
        if [[ -x "${candidate}/bin/javac" ]]; then
            export JAVA_HOME="${candidate}"
            break
        fi
    done
    if [[ -z "${JAVA_HOME:-}" ]]; then
        log_error "Could not find a Java 11 JDK (need javac) under /usr/lib/jvm"
        return 1
    fi
    export PATH="${JAVA_HOME}/bin:${PATH}"
    log_info "Using JAVA_HOME=${JAVA_HOME}"
}

# =============================================================================
# Helper: source the artifacts. Bazel must match TensorFlow's .bazelversion.
# =============================================================================
_tf_source_deps() {
    local bazel_ver
    bazel_ver="$(head -1 .bazelversion | tr -d '[:space:]')"
    log_info "TensorFlow ${PACKAGE_VERSION} requires Bazel ${bazel_ver}"

    if ! source_artifact bazel "${bazel_ver}"; then
        log_error "bazel ${bazel_ver} artifact not found! Build it first: b/bazel/bazel.sh ${bazel_ver}"
        return 1
    fi
    if ! source_artifact numpy "${NUMPY_ARTIFACT_VERSION}"; then
        log_error "numpy ${NUMPY_ARTIFACT_VERSION} artifact not found! Build it first: n/numpy/numpy.sh ${NUMPY_ARTIFACT_VERSION}"
        return 1
    fi
    if ! source_artifact hdf5; then
        log_error "hdf5 artifact not found! Build it first: h/hdf5/hdf5.sh"
        return 1
    fi

    # h5py (built from source below) locates HDF5 via HDF5_DIR
    export HDF5_DIR="${HDF5_DIR:-${HDF5_PREFIX}}"
    export CFLAGS="-I${HDF5_DIR}/include ${CFLAGS:-}"
    export LDFLAGS="-L${HDF5_DIR}/lib ${LDFLAGS:-}"

    bazel --version
}

# =============================================================================
# Helper: libtirpc headers (legacy releases, v1 built it from source)
# =============================================================================
_tf_install_libtirpc() {
    if [[ -f /usr/include/tirpc/rpc/types.h || -f /usr/local/include/tirpc/rpc/types.h ]]; then
        return 0
    fi
    if sudo dnf install -y libtirpc-devel && [[ -f /usr/include/tirpc/rpc/types.h ]]; then
        return 0
    fi

    log_info "libtirpc-devel unavailable, building libtirpc from source"
    local build_dir
    build_dir="$(mktemp -d)"
    git clone --depth 1 https://github.com/alisw/libtirpc "${build_dir}/libtirpc" &&
    (
        cd "${build_dir}/libtirpc" &&
        ./bootstrap &&
        ./configure --prefix=/usr/local &&
        make -j"$(nproc)" &&
        sudo make install
    ) &&
    sudo ldconfig &&
    rm -rf "${build_dir}" &&
    [[ -f /usr/local/include/tirpc/rpc/types.h ]]
}

# =============================================================================
# Helper: Python build dependencies (runs inside .venv-build)
# numpy comes from the numpy artifact wheel. h5py and ml_dtypes use their artifact
# wheel when one exists for the exact pinned version (see _tf_venv_install);
# otherwise they are built here from PyPI (h5py against the hdf5 artifact).
# =============================================================================
_tf_install_python_deps() {
    local patchelf_bin

    # Hooks run under `if !`, which disables `set -e`; the && chain makes the first
    # failing step the function's exit status.
    python -m pip install --no-index --find-links "${NUMPY_PREFIX}/wheels" \
        "numpy==${NUMPY_ARTIFACT_VERSION#v}" &&
    # Build tools for the --no-build-isolation builds below, so pip does not try to
    # build its own (source) numpy in an isolated environment.
    python -m pip install cython ninja pkgconfig &&
    {
        [[ "${_TF_LEGACY}" != "true" ]] ||
            python -m pip install "urllib3<1.27" "wheel==0.38.4" werkzeug absl-py "six==1.16.0"
    } &&
    # h5py uses the artifact version; ml_dtypes follows the lock file
    _tf_venv_install h5py "${H5PY_ARTIFACT_VERSION}" &&
    {
        [[ "${_TF_LEGACY}" == "true" ]] ||
            _tf_venv_install ml_dtypes "$(_tf_lock_pin ml_dtypes)"
    } &&
    # Ensure patchelf is accessible in /usr/bin for Bazel's wheel packaging action
    {
        patchelf_bin="$(command -v patchelf || echo "${VIRTUAL_ENV}/bin/patchelf")"
        [[ ! -x "${patchelf_bin}" || -e /usr/bin/patchelf ]] ||
            sudo ln -sf "${patchelf_bin}" /usr/bin/patchelf ||
            true
    } &&
    python -c "import numpy, h5py; print('numpy', numpy.__version__, 'h5py', h5py.__version__)"
}

# =============================================================================
# Helper: size Bazel to the container's memory limit.
# Bazel sizes itself from host RAM, but TensorFlow has translation units
# (e.g. tensorflow/compiler/mlir/tensorflow/ir/tf_ops.cc) that need ~3 GB each, so
# too many parallel compiles get the container OOM-killed. Allow ~3 GB per job
# after reserving ~3 GB for the Bazel server. Memory is the smaller of the container
# limit and MemAvailable. Override the job count with TF_BAZEL_JOBS.
# =============================================================================
_tf_set_bazel_limits() {
    # Use the smaller of the container limit (cgroup) and the memory the kernel
    # reports as available (free + reclaimable cache), not total RAM: other
    # processes on a shared VM already hold part of it.
    local mem_bytes cgroup_bytes="" cgroup_file
    mem_bytes="$(awk '/MemAvailable/ {print $2 * 1024}' /proc/meminfo 2>/dev/null || echo 0)"
    for cgroup_file in /sys/fs/cgroup/memory.max /sys/fs/cgroup/memory/memory.limit_in_bytes; do
        if [[ -r "${cgroup_file}" ]]; then
            cgroup_bytes="$(cat "${cgroup_file}" 2>/dev/null)"
            break
        fi
    done
    # Take the cgroup value only when it is a real limit that is lower than the
    # available memory. With no limit set, cgroup v2 reports the text "max" and
    # cgroup v1 reports a huge number, so the regex rejects "max" and the -lt
    # comparison rejects the huge number; both cases keep the MemAvailable value.
    # The -gt 0 check ignores a zero value, and mem_bytes == 0 (meminfo unreadable)
    # accepts any valid cgroup limit instead.
    if [[ "${cgroup_bytes}" =~ ^[0-9]+$ ]] && [[ "${cgroup_bytes}" -gt 0 ]] && \
       [[ "${cgroup_bytes}" -lt "${mem_bytes}" || "${mem_bytes}" -eq 0 ]]; then
        mem_bytes="${cgroup_bytes}"
    fi

    local mem_mb=$(( mem_bytes / 1048576 ))
    [[ ${mem_mb} -lt 4096 ]] && mem_mb=4096

    local mb_per_job="${TF_BAZEL_MB_PER_JOB:-3072}"
    local jobs=$(( (mem_mb - 3072) / mb_per_job ))
    local cpus
    cpus="$(nproc 2>/dev/null || echo 4)"
    [[ ${jobs} -gt ${cpus} ]] && jobs=${cpus}
    [[ ${jobs} -lt 1 ]] && jobs=1
    jobs="${TF_BAZEL_JOBS:-${jobs}}"

    # _TF_PIP_REPO_ENV (set by _tf_artifact_prepare) carries PIP_FIND_LINKS,
    # PIP_ONLY_BINARY and RULES_PYTHON_PIP_ISOLATED as --repo_env: rules_python's
    # whl_library is a repository rule, which does not see --action_env.
    _TF_BAZEL_BUILD_OPTS=(
        "--jobs=${jobs}"
        "--local_cpu_resources=${jobs}"
        "--local_ram_resources=$(( mem_mb - 2048 ))"
        "--action_env=PATH"
        "${_TF_PIP_REPO_ENV[@]}"
    )
    log_info "Bazel limits: memory=${mem_mb}MB cpus=${cpus} -> jobs=${jobs}"
}

# =============================================================================
# Artifact-first pip dependencies for Bazel's pip_parse (whl_library repos)
#
# Bazel fetches every pinned requirement of requirements_lock_<py>.txt from PyPI and
# compiles the ones that have no ppc64le wheel (slow, hits rules_python's 600 s
# timeout). For the packages below we already build artifacts, so their wheels are
# collected in one wheelhouse (PIP_FIND_LINKS) and PIP_ONLY_BINARY stops pip from
# building them from PyPI sdists. Lock pins are aligned to the artifact version and
# their hashes dropped (a locally built wheel cannot match upstream hashes).
# All pip settings go through --repo_env: repository rules ignore --action_env.
# Evidence in the log: grep for [ARTIFACT] and [ARTIFACT-SUMMARY].
# =============================================================================
# "pip-name|artifact directory names tried under ${ARTIFACT_WORKSPACE}"
_TF_ARTIFACT_PKGS=(
    "numpy|numpy"
    "grpcio|grpcio"
    "h5py|h5py"
    "ml-dtypes|ml_dtypes ml-dtypes mldtypes"
    "psutil|psutil"
    "markupsafe|markupsafe MarkupSafe"
)
# Prebuilt ppc64le wheels exist on PyPI: downloading is faster than using an artifact.
_TF_PYPI_BY_DESIGN="charset-normalizer optree"

_TF_ART_NAMES=()
_TF_ART_VERS=()
_TF_ART_WHEELS=()
_TF_WHEELHOUSE=""
_TF_PIP_REPO_ENV=("--repo_env=RULES_PYTHON_PIP_ISOLATED=0")
_TF_BUILD_ARGS=()

# PEP 503 style normalisation: lower case, runs of _ . - become -
_tf_norm() {
    echo "$1" | tr '[:upper:]' '[:lower:]' | tr '_.' '--'
}

_tf_py_nodot() {
    python -c 'import sys; print(f"{sys.version_info.major}{sys.version_info.minor}")'
}

_tf_lock_file() {
    python -c 'import sys; print(f"requirements_lock_{sys.version_info.major}_{sys.version_info.minor}.txt")'
}

# Version pinned for a package in the lock file (empty if not pinned)
_tf_lock_pin() {
    local pat
    pat="$(_tf_norm "$1" | sed 's/-/[-_.]/g')"
    grep -m1 -iE "^${pat}==" "$(_tf_lock_file)" 2>/dev/null | sed -E 's/^[^=]+==([^ \\]+).*/\1/' || true
}

# Find the artifact wheel: <pip-name> <version> <artifact dir name>...
# Looks in ${ARTIFACT_WORKSPACE}/<dir>/<ver|vver|release-ver>/wheels (psutil.sh names its
# directory after PACKAGE_VERSION, e.g. release-5.9.8). Prints the path.
_tf_find_wheel() {
    local pip="$1" ver="$2" dist root d v w tag
    shift 2
    dist="$(echo "${pip}" | tr '-' '_')"
    root="${ARTIFACT_WORKSPACE:-/artifacts/ubi9}"
    tag="cp$(_tf_py_nodot)"
    for d in "$@"; do
        for v in "${ver}" "v${ver}" "release-${ver}"; do
            [[ -d "${root}/${d}/${v}/wheels" ]] || continue
            for w in $(find "${root}/${d}/${v}/wheels" -maxdepth 1 -iname "${dist}-${ver}-*.whl" 2>/dev/null | sort); do
                case "$(basename "${w}")" in
                    *"-${tag}-"*|*-abi3-*) echo "${w}"; return 0 ;;
                esac
            done
        done
    done
    return 1
}

# Index of a normalised package name in the artifact arrays (prints -1 if absent)
_tf_art_index() {
    local key="$1" i
    for i in "${!_TF_ART_NAMES[@]}"; do
        if [[ "${_TF_ART_NAMES[$i]}" == "${key}" ]]; then
            echo "$i"
            return 0
        fi
    done
    echo "-1"
}

# Compare every .so inside an artifact wheel with the files Bazel extracted into a
# pypi_* repo. Report goes to $3. Exit: 0 identical | 2 differ | 3 repo missing | 4 n/a
_tf_wheel_vs_repo() {
    python - "$1" "$2" > "$3" 2>&1 <<'PY'
import hashlib, os, re, sys, zipfile
wheel, ext = sys.argv[1], sys.argv[2]
so = re.compile(r"\.so(\.\d+)*$")
art = {}
with zipfile.ZipFile(wheel) as z:
    for n in z.namelist():
        if so.search(n):
            art[n] = hashlib.sha256(z.read(n)).hexdigest()
if not os.path.isdir(ext):
    print("bazel repo dir does not exist: %s" % ext)
    sys.exit(3)
found = set()
for root, _, files in os.walk(ext):
    for f in files:
        if so.search(f):
            with open(os.path.join(root, f), "rb") as fh:
                found.add(hashlib.sha256(fh.read()).hexdigest())
if not art:
    print("no .so file in the wheel, cannot compare by hash")
    sys.exit(4)
miss = [n for n, h in art.items() if h not in found]
if miss:
    print("%d of %d artifact .so files are NOT in the bazel repo, e.g. %s" % (len(miss), len(art), miss[0]))
    sys.exit(2)
print("all %d artifact .so files are byte-identical in the bazel repo" % len(art))
PY
}

# Plan: find artifact wheels for every pinned package, build the wheelhouse, align
# the lock pins and define the --repo_env flags. Fails only when numpy is missing.
_tf_artifact_prepare() {
    local lock spec pip dirs pin ver wheel only="" rewrite=() found=0 total=0
    lock="$(_tf_lock_file)"
    log_info "[ARTIFACT] TF ${PACKAGE_VERSION}, ${lock}, artifact workspace ${ARTIFACT_WORKSPACE:-/artifacts/ubi9}"
    if [[ ! -f "${lock}" ]]; then
        log_error "[ARTIFACT] ${lock} not found in $(pwd)"
        return 1
    fi

    _TF_WHEELHOUSE="${PWD}/.tf-wheelhouse"
    rm -rf "${_TF_WHEELHOUSE}"
    mkdir -p "${_TF_WHEELHOUSE}"
    _TF_ART_NAMES=()
    _TF_ART_VERS=()
    _TF_ART_WHEELS=()

    for spec in "${_TF_ARTIFACT_PKGS[@]}"; do
        pip="${spec%%|*}"
        dirs="${spec#*|}"
        pin="$(_tf_lock_pin "${pip}")"
        if [[ -z "${pin}" ]]; then
            log_info "[ARTIFACT] ${pip}: not pinned in ${lock}, nothing to do"
            continue
        fi
        total=$((total + 1))
        ver="${pin}"
        # The lock pin may differ from the artifact (2.14.x: numpy 1.23.5, h5py 3.9.0);
        # the artifact version is authoritative and the lock is rewritten to match.
        [[ "${pip}" == "numpy" ]] && ver="${NUMPY_ARTIFACT_VERSION#v}"
        [[ "${pip}" == "h5py" ]] && ver="${H5PY_ARTIFACT_VERSION}"

        # shellcheck disable=SC2086
        if wheel="$(_tf_find_wheel "${pip}" "${ver}" ${dirs})"; then
            cp -f "${wheel}" "${_TF_WHEELHOUSE}/"
            _TF_ART_NAMES+=("${pip}")
            _TF_ART_VERS+=("${ver}")
            _TF_ART_WHEELS+=("${wheel}")
            rewrite+=("${pip}=${ver}")
            only="${only:+${only},}${pip}"
            found=$((found + 1))
            log_info "[ARTIFACT] ${pip}==${ver}: ARTIFACT FOUND -> ${wheel} (lock pin: ${pin})"
        elif [[ "${pip}" == "numpy" ]]; then
            log_error "[ARTIFACT] numpy==${ver}: no wheel under ${ARTIFACT_WORKSPACE:-/artifacts/ubi9}/numpy/*${ver}/wheels. Build it first: n/numpy/numpy.sh ${NUMPY_ARTIFACT_VERSION}"
            return 1
        else
            log_warn "[ARTIFACT] ${pip}==${pin}: NO ARTIFACT (looked in ${dirs} for ${pin} / v${pin} / release-${pin}) -> Bazel will fetch/compile it from PyPI"
        fi
    done

    if [[ ${#rewrite[@]} -gt 0 ]]; then
        python - "${lock}" "${rewrite[@]}" <<'PY'
import re, sys
path, want = sys.argv[1], {}
norm = lambda s: re.sub(r"[-_.]+", "-", s).lower()
for a in sys.argv[2:]:
    n, v = a.split("=", 1)
    want[norm(n)] = v
lines = open(path).read().split("\n")
out, i = [], 0
while i < len(lines):
    m = re.match(r"([A-Za-z0-9_.-]+)==([^\s\\]+)", lines[i])
    if m and norm(m.group(1)) in want:
        out.append("%s==%s" % (m.group(1), want[norm(m.group(1))]))
        i += 1
        while i < len(lines) and lines[i][:1] in (" ", "\t"):
            if "--hash" not in lines[i]:
                out.append(lines[i])
            i += 1
        continue
    out.append(lines[i])
    i += 1
open(path, "w").write("\n".join(out))
PY
    fi

    _TF_PIP_REPO_ENV=(
        "--repo_env=PIP_FIND_LINKS=${_TF_WHEELHOUSE}"
        "--repo_env=RULES_PYTHON_PIP_ISOLATED=0"
    )
    [[ -n "${only}" ]] && _TF_PIP_REPO_ENV+=("--repo_env=PIP_ONLY_BINARY=${only}")
    export PIP_FIND_LINKS="${_TF_WHEELHOUSE}"

    log_info "[ARTIFACT] ${found}/${total} pinned packages from artifacts (hashes dropped for them); PyPI by design: ${_TF_PYPI_BY_DESIGN}"
    log_info "[ARTIFACT] bazel repo env: ${_TF_PIP_REPO_ENV[*]}"
}

# Install a build dependency into the venv: artifact wheel when one matches this
# exact version, otherwise build from PyPI (as before).
_tf_venv_install() {
    local pip="$1" ver="$2" key i
    key="$(_tf_norm "${pip}")"
    i="$(_tf_art_index "${key}")"
    if [[ "${i}" -ge 0 && "${_TF_ART_VERS[$i]}" == "${ver}" ]]; then
        log_info "[ARTIFACT] venv: ${pip}==${ver} <- ARTIFACT $(basename "${_TF_ART_WHEELS[$i]}")"
        python -m pip install --no-index --no-deps --find-links "${_TF_WHEELHOUSE}" "${pip}==${ver}"
    else
        log_info "[ARTIFACT] venv: ${pip}==${ver} <- PyPI (no artifact for this exact version)"
        python -m pip install --no-build-isolation "${pip}==${ver}"
    fi
}

# Resolve every external repo (including all pypi_*) BEFORE the multi-hour compile
# and report where each pip package came from: native and artifact packages are listed
# one by one (artifacts verified by sha256 of their .so files), pure-python ones are
# only counted. Same options as the real build, so its analysis is reused.
# Usage: _tf_prefetch_and_report <bazel startup options...>
_tf_prefetch_and_report() {
    local -a startup=("$@")
    local rc=0 ext d name dist ver tag kind key i src cmp cmp_rc
    local fetched=0 n_art=0 n_bad=0 n_pypi=0 n_native=0 seen="" result

    log_info "[ARTIFACT] pre-fetch: 'bazel build --nobuild' resolves all pip repos before the compile"
    bazel "${startup[@]}" build --nobuild "${_TF_BAZEL_BUILD_OPTS[@]}" "${_TF_BUILD_ARGS[@]}" \
        > "${PWD}/tf_prefetch.log" 2>&1 || rc=$?
    if [[ ${rc} -ne 0 ]]; then
        log_warn "[ARTIFACT] pre-fetch failed (rc=${rc}); last lines of bazel output:"
        tail -n 40 "${PWD}/tf_prefetch.log"
    fi

    ext="$(bazel "${startup[@]}" info output_base 2>/dev/null | tail -1)/external"
    if [[ ! -d "${ext}" ]]; then
        log_warn "[ARTIFACT] bazel external dir not found (${ext}), cannot report pip sources"
        return 0
    fi

    for d in "${ext}"/pypi_*; do
        [[ -d "${d}" ]] || continue
        name="${d##*/}"
        [[ "${name}" == pypi__* ]] && continue
        dist="$(find "${d}/site-packages" -maxdepth 1 -name '*.dist-info' 2>/dev/null | head -1 || true)"
        if [[ -z "${dist}" ]]; then
            log_warn "[ARTIFACT] ${name}: INCOMPLETE (no dist-info, fetch failed)"
            continue
        fi
        fetched=$((fetched + 1))
        ver="$(basename "${dist}" .dist-info)"
        key="$(_tf_norm "${ver%%-*}")"
        tag="$(grep -m1 '^Tag:' "${dist}/WHEEL" 2>/dev/null | cut -d' ' -f2 || true)"
        kind="pure"
        if grep -q '^Root-Is-Purelib: false' "${dist}/WHEEL" 2>/dev/null; then
            kind="NATIVE"
            n_native=$((n_native + 1))
        fi

        i="$(_tf_art_index "${key}")"
        if [[ "${i}" -ge 0 ]]; then
            seen="${seen} ${key}"
            cmp="${PWD}/tf_report_${name}.cmp"
            cmp_rc=0
            _tf_wheel_vs_repo "${_TF_ART_WHEELS[$i]}" "${d}" "${cmp}" || cmp_rc=$?
            case "${cmp_rc}" in
                0|4) src="ARTIFACT ($(basename "${_TF_ART_WHEELS[$i]}"), $(tail -n 1 "${cmp}"))"; n_art=$((n_art + 1)) ;;
                *)   src="!!! NOT FROM ARTIFACT (PyPI/compiled), expected $(basename "${_TF_ART_WHEELS[$i]}"): $(tail -n 1 "${cmp}")"; n_bad=$((n_bad + 1)) ;;
            esac
        elif [[ " ${_TF_PYPI_BY_DESIGN} " == *" ${key} "* ]]; then
            src="PyPI prebuilt wheel (by design)"
            n_pypi=$((n_pypi + 1))
        elif [[ "${tag}" == *none-any || "${tag}" == *manylinux* ]]; then
            src="PyPI wheel"
            n_pypi=$((n_pypi + 1))
        else
            src="PyPI sdist COMPILED by pip, no artifact -> ARTIFACT CANDIDATE"
            n_pypi=$((n_pypi + 1))
        fi
        if [[ "${kind}" == "NATIVE" || "${i}" -ge 0 ]]; then
            log_info "[ARTIFACT] ${ver} | ${tag:-?} | ${kind} | ${src}"
        fi
    done

    for i in "${!_TF_ART_NAMES[@]}"; do
        [[ " ${seen} " == *" ${_TF_ART_NAMES[$i]} "* ]] ||
            log_warn "[ARTIFACT] ${_TF_ART_NAMES[$i]}: artifact planned but its pypi_* repo was NOT fetched"
    done

    result="PASS"
    [[ ${n_bad} -eq 0 ]] || result="FAIL"
    [[ ${n_art} -eq ${#_TF_ART_NAMES[@]} ]] || result="${result}-INCOMPLETE"
    log_info "[ARTIFACT-SUMMARY] fetched=${fetched} native=${n_native} from_artifact=${n_art}/${#_TF_ART_NAMES[@]} artifact_expected_but_pypi=${n_bad} other_pypi=${n_pypi} RESULT=${result}"

    # Stop before the multi-hour compile when an artifact package came from PyPI
    if [[ ${n_bad} -gt 0 && "${TF_PROBE_FATAL:-1}" == "1" ]]; then
        log_error "[ARTIFACT] ${n_bad} package(s) not taken from their artifact (set TF_PROBE_FATAL=0 to build anyway)"
        return 1
    fi
    return 0
}

# =============================================================================
# Helper: legacy build (v2.14.x - v2.16.x) with build_pip_package
# =============================================================================
_tf_build_legacy() {
    local cpu_model
    cpu_model="$(lscpu | grep 'Model name:' | awk -F: '{print $2}' | tr '[:upper:]' '[:lower:]' | cut -d '(' -f1 | cut -d ',' -f1 | xargs)"
    export CC_OPT_FLAGS="-mcpu=${cpu_model} -mtune=${cpu_model}"
    log_info "CC_OPT_FLAGS=${CC_OPT_FLAGS}"

    export PYTHON="${PYTHON_BIN_PATH}"
    export TF_NEED_JEMALLOC=1 TF_ENABLE_XLA=1 TF_NEED_OPENCL=0 TF_NEED_CUDA=0 TF_NEED_MKL=0
    export TF_NEED_VERBS=0 TF_NEED_MPI=0 TF_CUDA_CLANG=0 TFCI_WHL_NUMPY_VERSION=1
    # Prevent LLVM assembler failure on ppc64le (kept from v1)
    export BAZEL_CXXOPTS="-O1"
    export BAZEL_LLVM_ENABLE_PDB=0

    [[ -e /usr/include/xlocale.h ]] || sudo ln -s /usr/include/locale.h /usr/include/xlocale.h

    # Keep ppc64le external paths out of the wheel
    if ! grep -q "python_ppc64le" tensorflow/tools/pip_package/build_pip_package.sh; then
        sed -i "/python_aarch64/ s|! -path '\*python_aarch64\*'|& ! -path '*python_ppc64le*'|" \
            tensorflow/tools/pip_package/build_pip_package.sh
    fi

    # Pre-fetch boringssl (flaky download in bazel); the patch pins this commit
    local distdir="${PWD}/bazel-dist"
    mkdir -p "${distdir}"
    if grep -q "b9232f9e27e5668bc0414879dcdedb2a59ea75f2" tensorflow/workspace2.bzl; then
        wget -nc -P "${distdir}" \
            https://github.com/google/boringssl/archive/b9232f9e27e5668bc0414879dcdedb2a59ea75f2.tar.gz ||
            log_warn "boringssl pre-fetch failed, bazel will download it"
    fi

    local -a startup=(--host_jvm_args=-Xmx2g)
    _TF_BUILD_ARGS=(--distdir="${distdir}"
        //tensorflow/tools/pip_package:build_pip_package
        --config=opt --define=llvm_enable_pdb=false)
    mkdir -p dist

    _tf_install_libtirpc &&
    yes n | ./configure &&
    _tf_set_bazel_limits &&
    _tf_prefetch_and_report "${startup[@]}" &&
    bazel "${startup[@]}" build "${_TF_BAZEL_BUILD_OPTS[@]}" "${_TF_BUILD_ARGS[@]}" &&
    bazel-bin/tensorflow/tools/pip_package/build_pip_package "${PWD}/dist"
}

# =============================================================================
# Helper: repack the wheel with libtensorflow / libtensorflow_cc (v2.17+)
# =============================================================================
_tf_repack_wheel() {
    rm -rf tensorflow_pkg local libtensorflow_extracted libtensorflow_cc_output repackaged_wheel
    mkdir -p tensorflow_pkg local libtensorflow_extracted libtensorflow_cc_output/lib \
        libtensorflow_cc_output/include/tensorflow repackaged_wheel dist

    # Only the wheel unpack, libtensorflow extract, libtensorflow_cc copy and
    # `wheel pack` fail the build. The rsync/find/chmod steps in the { } groups are
    # best-effort (they were unchecked before); each group ends in `true`.
    find bazel-bin/tensorflow/tools/pip_package/wheel_house -iname "*.whl" -exec cp {} tensorflow_pkg \;
    unzip -q -n tensorflow_pkg/*.whl -d local &&
    {
        # Collect shared libraries and headers (for C / C++ users of the wheel)
        mkdir -p local/tensorflow/lib local/tensorflow/include
        find local/tensorflow -type f \( -name "*.so*" -o -name "*.a" \) -not -path "local/tensorflow/lib/*" \
            -exec cp {} local/tensorflow/lib \;
        true
    } &&
    tar -xzf bazel-bin/tensorflow/tools/lib_package/libtensorflow.tar.gz -C libtensorflow_extracted &&
    {
        rsync -a libtensorflow_extracted/lib/*.so* local/tensorflow/lib
        cp -d -r libtensorflow_extracted/include/* local/tensorflow/include
        true
    } &&
    cp -d bazel-bin/tensorflow/libtensorflow_cc.so* libtensorflow_cc_output/lib/ &&
    cp -d bazel-bin/tensorflow/libtensorflow_framework.so* libtensorflow_cc_output/lib/ &&
    {
        cp -d libtensorflow_cc_output/lib/libtensorflow_framework.so.2 libtensorflow_cc_output/lib/libtensorflow_framework.so
        chmod u+w libtensorflow_cc_output/lib/libtensorflow*

        rsync -r --chmod=D777,F666 --exclude '_solib*' --exclude '_virtual_includes/' --exclude 'pip_package/' \
            --exclude 'lib_package/' --include '*/' --include '*.h' --include '*.inc' --exclude '*' \
            bazel-bin/ libtensorflow_cc_output/include
        rsync -r --chmod=D777,F666 --include '*/' --include '*.h' --include '*.inc' --exclude '*' \
            tensorflow/cc libtensorflow_cc_output/include/tensorflow/
        rsync -r --chmod=D777,F666 --include '*/' --include '*.h' --include '*.inc' --exclude '*' \
            tensorflow/core libtensorflow_cc_output/include/tensorflow/
        rsync -r --chmod=D777,F666 --include '*/' --include '*.h' --include '*.inc' --exclude '*' \
            third_party/xla/third_party/tsl/ libtensorflow_cc_output/include/
        rsync -r --chmod=D777,F666 --include '*/' --include '*' --exclude '*.cc' \
            third_party/ libtensorflow_cc_output/include/tensorflow/third_party/

        rsync -a libtensorflow_cc_output/include/* local/tensorflow/include
        rsync -a libtensorflow_cc_output/lib/*.so local/tensorflow/lib
        true
    } &&
    python -m wheel pack local/ -d repackaged_wheel &&
    cp -a repackaged_wheel/*.whl dist/
}

# =============================================================================
# Helper: wheel-target build (v2.17+) with a hermetic python configuration
# =============================================================================
_tf_build_wheel_target() {
    local gcc_home site_packages system_prefix
    gcc_home="$(dirname "$(dirname "$(command -v gcc)")")"
    site_packages="$(python -c 'import sysconfig; print(sysconfig.get_paths()["purelib"])')"
    system_prefix="${PWD}/.tf-system-prefix"
    mkdir -p "${system_prefix}"

    cat > tensorflow/python_configure.bazelrc << EOF
build --action_env PYTHON_BIN_PATH="${PYTHON_BIN_PATH}"
build --action_env PYTHON_LIB_PATH="${site_packages}"
build --python_path="${PYTHON_BIN_PATH}"
EOF

    # NOTE: the pip settings (PIP_FIND_LINKS / PIP_ONLY_BINARY / RULES_PYTHON_PIP_ISOLATED)
    # are passed as --repo_env from _tf_artifact_prepare. They must NOT be --action_env:
    # rules_python's whl_library is a repository rule and only sees --repo_env.
    cat > tensorflow/tensorflow.bazelrc << EOF
import %workspace%/tensorflow/python_configure.bazelrc
build:xla --define with_xla_support=true
build --config=xla
build:opt --copt=-mcpu=power9
build:opt --host_copt=-mcpu=power9
build:opt --copt=-mtune=power10
build:opt --host_copt=-mtune=power10
build:opt --define with_default_optimizations=true
build --action_env TF_CONFIGURE_IOS="0"
build --action_env TF_SYSTEM_LIBS="org_sqlite"
build --action_env GCC_HOME="${gcc_home}"
build --action_env PATH
build --define=PREFIX="${system_prefix}"
build --define=LIBDIR="${system_prefix}/lib"
build --define=INCLUDEDIR="${system_prefix}/include"
build --define=tflite_with_xnnpack=false
build --copt="-DEIGEN_ALTIVEC_ENABLE_MMA_DYNAMIC_DISPATCH=0"
build --strip=always
build --color=yes
build --verbose_failures
build --spawn_strategy=standalone
EOF

    export LDFLAGS="${LDFLAGS} -lrt"

    local -a startup=(--host_jvm_args=-Xmx2g "--bazelrc=${PWD}/tensorflow/tensorflow.bazelrc")
    _TF_BUILD_ARGS=(--config=opt
        //tensorflow/tools/pip_package:wheel //tensorflow/tools/lib_package:libtensorflow
        //tensorflow:libtensorflow_cc.so)

    _tf_set_bazel_limits &&
    _tf_prefetch_and_report "${startup[@]}" &&
    bazel "${startup[@]}" build "${_TF_BAZEL_BUILD_OPTS[@]}" "${_TF_BUILD_ARGS[@]}" &&
    _tf_repack_wheel
}

# =============================================================================
# Helper: Python / compiler environment for the TensorFlow build
# =============================================================================
_tf_export_build_env() {
    local py_ver
    py_ver="$(python -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')"
    export TF_PYTHON_VERSION="${py_ver}"
    export HERMETIC_PYTHON_VERSION="${py_ver}"
    PYTHON_BIN_PATH="$(command -v python)"
    export PYTHON_BIN_PATH
    GCC_HOST_COMPILER_PATH="$(command -v gcc)"
    export GCC_HOST_COMPILER_PATH
    export CC="${GCC_HOST_COMPILER_PATH}"
    export USE_DEFAULT_PYTHON_LIB_PATH=1
    # grpcio: use system openssl when it fails to compile
    export GRPC_PYTHON_BUILD_SYSTEM_OPENSSL=true
}

# =============================================================================
# Helper: the actual build, as one && chain (see custom_install)
# =============================================================================
_build_tensorflow() {
    if grep -q 'name = "wheel"' tensorflow/tools/pip_package/BUILD; then
        _TF_LEGACY="false"
    else
        _TF_LEGACY="true"
    fi
    log_info "TensorFlow ${PACKAGE_VERSION}: legacy build_pip_package flow = ${_TF_LEGACY}"

    _tf_source_deps &&
    _tf_setup_java &&
    _tf_artifact_prepare &&
    _tf_install_python_deps &&
    _tf_export_build_env &&
    if [[ "${_TF_LEGACY}" == "true" ]]; then _tf_build_legacy; else _tf_build_wheel_target; fi &&
    # tensorflow-io-gcs-filesystem has no ppc64le distribution, so the template's
    # `pip install <wheel>` would fail resolving it. The wheel needs no runtime
    # dependencies to be packaged; skip them for the template's install step.
    export PIP_NO_DEPS=1
}

# =============================================================================
# CALLBACK: custom_install — build the TensorFlow wheel into dist/
# The template picks up dist/*.whl, repairs it with auditwheel and copies it to
# the output directory. It calls this hook as `if ! custom_install`, which
# disables `set -e`, so the last command decides success: it fails unless the
# build produced a wheel.
# =============================================================================
custom_install() {
    rm -f dist/*.whl
    _build_tensorflow
    compgen -G "dist/*.whl" > /dev/null
}

# Prints the runtime requirements of the installed tensorflow wheel, one per line,
# without the packages that come from artifacts or have no ppc64le distribution
_tf_runtime_reqs() {
    python - << 'PY'
import importlib.metadata as md
import re

skip = {"tensorflow-io-gcs-filesystem", "numpy", "h5py", "ml-dtypes", "grpcio"}
for req in md.requires("tensorflow") or []:
    if "extra ==" in req:
        continue
    name = re.split(r"[ ;<>=!~(\[]", req, maxsplit=1)[0].lower().replace("_", "-")
    if name not in skip:
        print(req)
PY
}

# =============================================================================
# Import smoke test of the installed wheel, as one && chain
# Runs in .venv-test, where the template installed the repaired wheel with
# PIP_NO_DEPS=1 (tensorflow-io-gcs-filesystem has no ppc64le distribution), so the
# runtime dependencies are installed here first: the artifact wheels from the
# wheelhouse, then everything else TensorFlow requires from its own wheel metadata.
# The import runs from a temporary directory because the source tree contains a
# `tensorflow/` directory that would shadow the installed package.
# =============================================================================
_tf_smoke_test() {
    local -a reqs
    local tmp_dir expected="${PACKAGE_VERSION#v}"

    mapfile -t reqs < <(_tf_runtime_reqs) &&
    [[ ${#reqs[@]} -gt 0 ]] &&
    python -m pip install --no-index --no-deps "${_TF_WHEELHOUSE}"/*.whl &&
    env -u PIP_NO_DEPS python -m pip install "${reqs[@]}" &&
    tmp_dir="$(mktemp -d)" &&
    (
        cd "${tmp_dir}" &&
        python -c "
import tensorflow as tf
print('tensorflow', tf.__version__)
assert tf.__version__ == '${expected}', 'version mismatch: ' + tf.__version__
total = tf.reduce_sum(tf.constant([1.0, 2.0, 3.0])).numpy()
assert total == 6.0, 'unexpected result: %s' % total
print('smoke test OK')
"
    )
}

# =============================================================================
# CALLBACK: custom_test_command — run the smoke test
# TensorFlow defines no tests for the built pip package that can be run against an
# installed wheel: tensorflow/tools/pip_package has no test targets in v2.14.1, and in
# v2.18.1 its only targets (import_api_packages_test_*) run an empty script unless the
# wheel-dependency config is enabled. The tests are therefore not skipped; this hook
# runs an import smoke test on the built wheel instead.
# The template reads this hook's exit status, so the smoke test's status is returned.
# =============================================================================
custom_test_command() {
    _tf_smoke_test
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
