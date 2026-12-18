#!/bin/bash
# =============================================================================
# source-scan.sh - Run source code vulnerability and SBOM scans (Syft, Grype, Trivy)
# =============================================================================
# Generates top-level artifacts directly in ${OUTPUT_DIR}:
#   - <base>.source.syft.sbom.json       (Syft CycloneDX SBOM)
#   - <base>.source.grype.sbom.json      (Grype CycloneDX SBOM)
#   - <base>.source.grype.cves.json      (Grype vulnerability results)
#   - <base>.source.trivy.sbom.json      (Trivy CycloneDX SBOM)
#   - <base>.source.trivy.cves.json      (Trivy vulnerability results)
#   - <base>.source.json                 (Consolidated report matching Abyss schema)
#   - <package>_<version>.json           (Symlink / alias to <base>.source.json)
#
# Design principles:
#   - Non-fatal: Scan failures never break the build
#   - Multi-arch support: Handles ppc64le, x86_64, aarch64, s390x
#   - Pre-installed or dynamic tool resolution
# =============================================================================

# Prevent multiple sourcing
[[ -n "$_SOURCE_SCAN_SH_SOURCED" ]] && return 0
_SOURCE_SCAN_SH_SOURCED=1

# Determine directory where this script lives
_SOURCE_SCAN_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Ensure log functions exist if running standalone
if ! type -t log_info 2>/dev/null | grep -q "function"; then
    log_info()  { echo "[INFO]  $*"; }
    log_warn()  { echo "[WARN]  $*" >&2; }
    log_error() { echo "[ERROR] $*" >&2; }
fi

# Determine whether source scans should be executed
# - Enabled in Staging / Production / CI (via VALIDATE_BUILD_SCRIPT=true or CI=true)
# - Disabled by default in local environments
# - Can be explicitly forced via ENABLE_SOURCE_SCAN=true or skipped via SKIP_SOURCE_SCAN=true
should_run_source_scans() {
    # 1. Explicit skip flag takes precedence
    if [[ "${SKIP_SOURCE_SCAN:-false}" == "true" ]]; then
        return 1
    fi

    # 2. Explicit enable flag (allows developers to opt in locally if needed)
    if [[ "${ENABLE_SOURCE_SCAN:-false}" == "true" ]]; then
        return 0
    fi

    # 3. Staging / Production / CI environment flags
    if [[ "${VALIDATE_BUILD_SCRIPT:-false}" == "true" ]]; then
        return 0
    fi
    if [[ "${CI:-false}" == "true" ]]; then
        return 0
    fi
    if [[ -n "${GITHUB_ACTIONS:-}" ]]; then
        return 0
    fi

    # 4. Default for local environment: disabled
    return 1
}

# Convenience wrapper: executes source scans only if enabled
run_source_scans_if_enabled() {
    local source_dir="${1:-$PWD}"
    local output_dir="${2:-${OUTPUT_DIR:-$PWD/output}}"
    local pkg_name="${3:-${PACKAGE_NAME:-unknown}}"
    local pkg_version="${4:-${PACKAGE_VERSION:-unknown}}"
    local script_dir="${5:-${SCRIPT_DIR:-$PWD}}"

    if should_run_source_scans "${script_dir}"; then
        run_source_code_scans "${source_dir}" "${output_dir}" "${pkg_name}" "${pkg_version}"
    fi
}

# Detect system architecture
_detect_arch() {
    local raw_arch
    raw_arch="$(uname -m)"
    case "$raw_arch" in
        ppc64le|ppc64el)
            echo "ppc64le"
            ;;
        x86_64|amd64)
            echo "x86_64"
            ;;
        aarch64|arm64)
            echo "aarch64"
            ;;
        s390x)
            echo "s390x"
            ;;
        *)
            echo "$raw_arch"
            ;;
    esac
}

# Fetch latest release tag from GitHub (API first, redirect fallback to avoid rate limits)
_fetch_latest_github_tag() {
    local repo="$1"
    local tag=""

    tag=$(curl -sLf --connect-timeout 15 --max-time 30 \
        "https://api.github.com/repos/${repo}/releases/latest" 2>/dev/null \
        | sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' \
        | head -n 1 || true)

    if [[ -z "$tag" ]]; then
        local effective_url=""
        effective_url=$(curl -sLI --connect-timeout 15 --max-time 30 -o /dev/null -w '%{url_effective}' \
            "https://github.com/${repo}/releases/latest" 2>/dev/null || true)
        if [[ "$effective_url" == *"/releases/tag/"* ]]; then
            tag="${effective_url##*/releases/tag/}"
            tag="${tag%%/*}"
        fi
    fi

    [[ -n "$tag" ]] && echo "$tag"
    return 0
}

# Download and extract a scanner binary into dest_dir without relying on exact tar member paths
_download_and_extract_tool() {
    local tool_name="$1"
    local tar_url="$2"
    local dest_dir="$3"
    local tmp_dir=""
    local tmp_tar=""
    local found_bin=""

    mkdir -p "$dest_dir"
    tmp_dir=$(mktemp -d) || return 1
    tmp_tar="${tmp_dir}/${tool_name}.tar.gz"

    if ! curl -sLf --connect-timeout 15 --max-time 180 "$tar_url" -o "$tmp_tar"; then
        log_warn "[SOURCE-SCAN] Failed to download ${tool_name} from ${tar_url}" >&2
        rm -rf "$tmp_dir"
        return 1
    fi

    if ! tar -xzf "$tmp_tar" -C "$tmp_dir" 2>/dev/null; then
        log_warn "[SOURCE-SCAN] Failed to extract ${tool_name} archive from ${tar_url}" >&2
        rm -rf "$tmp_dir"
        return 1
    fi

    found_bin=$(find "$tmp_dir" -type f -name "$tool_name" 2>/dev/null | head -n 1)
    if [[ -z "$found_bin" || ! -f "$found_bin" ]]; then
        log_warn "[SOURCE-SCAN] Binary '${tool_name}' not found inside downloaded archive" >&2
        rm -rf "$tmp_dir"
        return 1
    fi

    mv "$found_bin" "${dest_dir}/${tool_name}"
    chmod +x "${dest_dir}/${tool_name}"
    rm -rf "$tmp_dir"

    echo "${dest_dir}/${tool_name}"
    return 0
}

# Shared resolver for scanner binaries (checks env override, PATH, standard dirs, then downloads)
_resolve_scanner_bin() {
    local tool_name="$1"
    local env_var_name="$2"
    local github_repo="$3"
    local arch_tag="$4"
    local url_template="$5"  # Uses {ver} and {ver_nov} and {arch}

    local env_bin="${!env_var_name:-}"
    if [[ -n "$env_bin" && -x "$env_bin" ]]; then
        echo "$env_bin"
        return 0
    fi
    if command -v "$tool_name" &>/dev/null; then
        command -v "$tool_name"
        return 0
    fi
    for cand in "/usr/bin/${tool_name}" "/usr/local/bin/${tool_name}" "/scan-tools-bin/${tool_name}" "/tmp/scan-tools/bin/${tool_name}"; do
        if [[ -x "$cand" ]]; then
            echo "$cand"
            return 0
        fi
    done

    if [[ -n "$arch_tag" ]] && command -v curl &>/dev/null; then
        local tool_dir="/tmp/scan-tools/bin"
        # All log output inside $(...) must go to stderr so stdout only returns the binary path
        log_info "[SOURCE-SCAN] Fetching latest ${tool_name} for ${arch_tag}..." >&2
        local ver
        ver=$(_fetch_latest_github_tag "$github_repo")
        if [[ -n "$ver" ]]; then
            local ver_nov="${ver#v}"
            local tar_url="${url_template//\{ver\}/$ver}"
            tar_url="${tar_url//\{ver_nov\}/$ver_nov}"
            tar_url="${tar_url//\{arch\}/$arch_tag}"
            _download_and_extract_tool "$tool_name" "$tar_url" "$tool_dir" && return 0
        else
            log_warn "[SOURCE-SCAN] Could not determine latest release tag for ${github_repo}" >&2
        fi
    fi

    return 1
}

# Resolve or download Syft binary
_resolve_syft() {
    local arch="$(_detect_arch)"
    local syft_arch=""
    case "$arch" in
        ppc64le) syft_arch="linux_ppc64le" ;;
        x86_64)  syft_arch="linux_amd64" ;;
        aarch64) syft_arch="linux_arm64" ;;
        s390x)   syft_arch="linux_s390x" ;;
    esac
    _resolve_scanner_bin "syft" "SYFT_BIN" "anchore/syft" "$syft_arch" \
        "https://github.com/anchore/syft/releases/download/{ver}/syft_{ver_nov}_{arch}.tar.gz"
}

# Resolve or download Grype binary
_resolve_grype() {
    local arch="$(_detect_arch)"
    local grype_arch=""
    case "$arch" in
        ppc64le) grype_arch="linux_ppc64le" ;;
        x86_64)  grype_arch="linux_amd64" ;;
        aarch64) grype_arch="linux_arm64" ;;
        s390x)   grype_arch="linux_s390x" ;;
    esac
    _resolve_scanner_bin "grype" "GRYPE_BIN" "anchore/grype" "$grype_arch" \
        "https://github.com/anchore/grype/releases/download/{ver}/grype_{ver_nov}_{arch}.tar.gz"
}

# Resolve or download Trivy binary
_resolve_trivy() {
    local arch="$(_detect_arch)"
    local trivy_arch=""
    case "$arch" in
        ppc64le) trivy_arch="Linux-PPC64LE" ;;
        x86_64)  trivy_arch="Linux-64bit" ;;
        aarch64) trivy_arch="Linux-ARM64" ;;
        s390x)   trivy_arch="Linux-s390x" ;;
    esac
    _resolve_scanner_bin "trivy" "TRIVY_BIN" "aquasecurity/trivy" "$trivy_arch" \
        "https://github.com/aquasecurity/trivy/releases/download/{ver}/trivy_{ver_nov}_{arch}.tar.gz"
}

# =============================================================================
# MAIN FUNCTION: run_source_code_scans
# =============================================================================
run_source_code_scans() {
    local source_dir="${1:-$PWD}"
    local output_dir="${2:-${OUTPUT_DIR:-$PWD/output}}"
    local pkg_name="${3:-${PACKAGE_NAME:-unknown}}"
    local pkg_version="${4:-${PACKAGE_VERSION:-unknown}}"

    if [[ ! -d "$source_dir" ]]; then
        log_warn "[SOURCE-SCAN] Source directory '$source_dir' does not exist; skipping source scans."
        return 0
    fi

    mkdir -p "$output_dir"

    # Determine base name matching built wheel or package identity
    local base=""
    local latest_wheel=$(find "$output_dir" -maxdepth 1 -name "*.whl" -printf "%T@ %p\n" 2>/dev/null | sort -n | tail -1 | awk '{print $2}')
    if [[ -z "$latest_wheel" ]]; then
        latest_wheel=$(ls -1t "$output_dir"/*.whl 2>/dev/null | head -1 || true)
    fi

    if [[ -n "$latest_wheel" && -f "$latest_wheel" ]]; then
        local whl_filename=$(basename "$latest_wheel")
        base="${whl_filename%.whl}"
    else
        base="${pkg_name}-${pkg_version}"
    fi

    log_info "[SOURCE-SCAN] Starting source scans for ${pkg_name} ${pkg_version} (base: ${base})..."

    # Define dedicated output files directly in output_dir
    local syft_sbom="${output_dir}/${base}.source.syft.sbom.json"
    local grype_sbom="${output_dir}/${base}.source.grype.sbom.json"
    local grype_cves="${output_dir}/${base}.source.grype.cves.json"
    local trivy_sbom="${output_dir}/${base}.source.trivy.sbom.json"
    local trivy_cves="${output_dir}/${base}.source.trivy.cves.json"
    local consolidated="${output_dir}/${base}.source.json"

    # 1. Syft Scan
    local syft_bin=""
    if syft_bin=$(_resolve_syft); then
        log_info "[SOURCE-SCAN] Executing Syft: ${syft_bin}..."
        if "$syft_bin" -q -o cyclonedx-json dir:"${source_dir}" > "${syft_sbom}" 2>/dev/null; then
            log_info "[SOURCE-SCAN] Generated Syft SBOM: ${syft_sbom}"
        else
            log_warn "[SOURCE-SCAN] Syft scan failed; writing fallback empty SBOM"
            echo '{"components": []}' > "${syft_sbom}"
        fi
    else
        log_warn "[SOURCE-SCAN] Syft binary not found; skipping Syft scan"
    fi

    # 2. Grype Scan
    local grype_bin=""
    if grype_bin=$(_resolve_grype); then
        log_info "[SOURCE-SCAN] Executing Grype: ${grype_bin}..."
        if "$grype_bin" -q -o cyclonedx-json dir:"${source_dir}" > "${grype_sbom}" 2>/dev/null; then
            log_info "[SOURCE-SCAN] Generated Grype SBOM: ${grype_sbom}"
        else
            log_warn "[SOURCE-SCAN] Grype SBOM scan failed; writing fallback empty SBOM"
            echo '{"components": []}' > "${grype_sbom}"
        fi

        if "$grype_bin" -q -o json dir:"${source_dir}" > "${grype_cves}" 2>/dev/null; then
            log_info "[SOURCE-SCAN] Generated Grype CVEs: ${grype_cves}"
        else
            log_warn "[SOURCE-SCAN] Grype CVE scan failed; writing fallback empty CVE report"
            echo '{"matches": []}' > "${grype_cves}"
        fi
    else
        log_warn "[SOURCE-SCAN] Grype binary not found; skipping Grype scan"
    fi

    # 3. Trivy Scan
    local trivy_bin=""
    if trivy_bin=$(_resolve_trivy); then
        log_info "[SOURCE-SCAN] Executing Trivy: ${trivy_bin}..."
        if "$trivy_bin" -q fs --timeout 15m -f cyclonedx "${source_dir}" > "${trivy_sbom}" 2>/dev/null; then
            log_info "[SOURCE-SCAN] Generated Trivy SBOM: ${trivy_sbom}"
        else
            log_warn "[SOURCE-SCAN] Trivy SBOM scan failed; writing fallback empty SBOM"
            echo '{"components": []}' > "${trivy_sbom}"
        fi

        if "$trivy_bin" -q fs --timeout 15m -f json "${source_dir}" > "${trivy_cves}" 2>/dev/null; then
            log_info "[SOURCE-SCAN] Generated Trivy CVEs: ${trivy_cves}"
        else
            log_warn "[SOURCE-SCAN] Trivy CVE scan failed; writing fallback empty CVE report"
            echo '{"Results": []}' > "${trivy_cves}"
        fi
    else
        log_warn "[SOURCE-SCAN] Trivy binary not found; skipping Trivy scan"
    fi

    # 4. Aggregation into consolidated report
    local agg_script="${_SOURCE_SCAN_DIR}/aggregate-source-scan.py"
    if [[ -f "$agg_script" ]]; then
        log_info "[SOURCE-SCAN] Consolidating scan findings into ${consolidated}..."
        python3 "$agg_script" \
            --package "${pkg_name}" \
            --version "${pkg_version}" \
            ${syft_sbom:+--syft-sbom "$syft_sbom"} \
            ${grype_sbom:+--grype-sbom "$grype_sbom"} \
            ${grype_cves:+--grype-cves "$grype_cves"} \
            ${trivy_sbom:+--trivy-sbom "$trivy_sbom"} \
            ${trivy_cves:+--trivy-cves "$trivy_cves"} \
            --output "${consolidated}" || log_warn "[SOURCE-SCAN] Consolidation failed"
    else
        log_warn "[SOURCE-SCAN] Aggregator script not found at ${agg_script}"
    fi

    # 5. Create alias / symlink for legacy <PackageName>_<version>.json
    local legacy_name="${output_dir}/${pkg_name}_${pkg_version}.json"
    if [[ -f "$consolidated" && "$consolidated" != "$legacy_name" ]]; then
        ln -sf "$(basename "$consolidated")" "$legacy_name" 2>/dev/null || cp "$consolidated" "$legacy_name" 2>/dev/null || true
        log_info "[SOURCE-SCAN] Created alias: ${legacy_name} -> $(basename "$consolidated")"
    fi

    log_info "[SOURCE-SCAN] Completed source scans."
    return 0
}

# Allow direct command line execution
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    run_source_code_scans "$@"
fi

