#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : FFmpeg
# Version       : n7.0
# Source repo   : https://github.com/FFmpeg/FFmpeg
# Tested on     : UBI:9.6
# Language      : C / Python Wheel
# Script License: Apache License, Version 2 or later
# Maintainer    : IBM
#
# Notes:
#   - Tier 1 artifact provider (depends on libvpx, lame, opus)
#   - Complete multimedia framework for audio/video processing
#   - Required by many Python multimedia packages (av, moviepy, etc.)
#   - Patent-encumbered codecs (h264, aac, hevc, mpeg) are disabled
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="FFmpeg"
PACKAGE_VERSION="${1:-n7.0}"
PACKAGE_URL="https://github.com/FFmpeg/FFmpeg"

# =============================================================================
# Artifact Declaration (Tier 1 - depends on libvpx, lame, opus)
# =============================================================================
PROVIDES_ARTIFACT="ffmpeg"
BUILD_DEPS="libvpx lame opus"

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
RH_DEP_PKGS="git gcc gcc-c++ make autoconf automake pkgconfig freetype-devel zlib-devel openssl-devel gmp-devel python3 python3-devel python3-pip"
DEB_DEP_PKGS="git gcc g++ make autoconf automake yasm nasm pkg-config libfreetype6-dev zlib1g-dev libssl-dev libgmp-dev python3 python3-dev python3-pip python3-venv"
SLES_DEP_PKGS="git gcc gcc-c++ make autoconf automake yasm nasm pkg-config freetype-devel zlib-devel libopenssl-devel gmp-devel python3 python3-devel python3-pip"

# =============================================================================
# CALLBACK: pre_build
# Build ffmpeg and install to artifact directory, prepare python layout
# =============================================================================
custom_install() {
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}")"

    if [[ -f "${ARTIFACT_DIR}/env.sh" ]]; then
        log_info "Artifact already exists at ${ARTIFACT_DIR}. Skipping entire build."
        return 0
    fi

    mkdir -p "${ARTIFACT_DIR}"

    # Configure with patent-free codecs only
    # Disabled: h264, aac, hevc, mpeg (patent-encumbered)
    ./configure \
        --prefix="${ARTIFACT_DIR}" \
        --cc="${CC:-gcc}" \
        --disable-doc \
        --enable-gmp \
        --enable-hardcoded-tables \
        --enable-libfreetype \
        --enable-pthreads \
        --enable-postproc \
        --enable-pic \
        --enable-shared \
        --enable-static \
        --enable-version3 \
        --enable-zlib \
        --enable-openssl \
        --enable-libopus \
        --enable-libmp3lame \
        --enable-libvpx \
        --extra-cflags="-I${LAME_PREFIX}/include -I${OPUS_PREFIX}/include -I${LIBVPX_PREFIX}/include" \
        --extra-ldflags="-L${LAME_PREFIX}/lib -L${OPUS_PREFIX}/lib -L${LIBVPX_PREFIX}/lib" \
        --disable-encoder=h264 \
        --disable-decoder=h264 \
        --disable-encoder=hevc \
        --disable-decoder=hevc \
        --disable-encoder=aac \
        --disable-decoder=aac \
        --disable-decoder=aac_fixed \
        --disable-encoder=aac_latm \
        --disable-decoder=aac_latm \
        --disable-encoder=mpeg \
        --disable-encoder=mpeg1video \
        --disable-encoder=mpeg2video \
        --disable-encoder=mpeg4 \
        --disable-encoder=msmpeg4 \
        --disable-encoder=msmpeg4v2 \
        --disable-encoder=msmpeg4v3 \
        --disable-decoder=mpeg \
        --disable-decoder=mpegvideo \
        --disable-decoder=mpeg1video \
        --disable-decoder=mpeg2video \
        --disable-decoder=mpeg4 \
        --disable-decoder=msmpeg4 \
        --disable-decoder=msmpeg4v1 \
        --disable-decoder=msmpeg4v2 \
        --disable-decoder=msmpeg4v3 \
        --disable-nonfree \
        --disable-gpl \
        --disable-gnutls \
        --disable-libopenh264 \
        --disable-libx264

    make -j"$(nproc)"
    make install

    # Verify critical libraries exist
    local ffmpeg_libs="avcodec avdevice swresample avfilter avformat swscale"
    for lib in $ffmpeg_libs; do
        if [[ ! -f "${ARTIFACT_DIR}/lib/lib${lib}.so" ]]; then
            log_error "Missing library: lib${lib}.so"
            return 1
        fi
    done

    # Export LD_LIBRARY_PATH (including build dependencies) so auditwheel can find all dependencies during repair
    export LD_LIBRARY_PATH="${ARTIFACT_DIR}/lib:${LAME_PREFIX}/lib:${OPUS_PREFIX}/lib:${LIBVPX_PREFIX}/lib:${LD_LIBRARY_PATH:-}"

    # Prepare the python packaging layout
    mkdir -p local/ffmpeg
    touch local/ffmpeg/__init__.py
    cp -r "${ARTIFACT_DIR}/lib" local/ffmpeg/
    cp -r "${ARTIFACT_DIR}/include" local/ffmpeg/
    if [[ -d "${ARTIFACT_DIR}/bin" ]]; then
        cp -r "${ARTIFACT_DIR}/bin" local/ffmpeg/
    fi

    # Copy pyproject.toml from the script directory and replace the version placeholder
    # Strip leading 'n' from version for PEP-440 compliance if needed
    log_info "Preparing pyproject.toml..."
    if [[ -f "${SCRIPT_DIR}/pyproject.toml" ]]; then
        sed "s/{PACKAGE_VERSION}/${PACKAGE_VERSION#n}/g" "${SCRIPT_DIR}/pyproject.toml" > pyproject.toml
    else
        log_error "Static pyproject.toml template not found in ${SCRIPT_DIR}"
        return 1
    fi
}

# =============================================================================
# CALLBACK: post_build
# Packages the artifact environment and manifest
# =============================================================================
post_build() {
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}")"

    # Use base.sh helpers for standard post-build tasks
    _cleanup_artifact "${ARTIFACT_DIR}"
    cp COPYING.LGPLv2.1 "${ARTIFACT_DIR}/LICENSE" 2>/dev/null || \
    cp LICENSE.md "${ARTIFACT_DIR}/LICENSE" 2>/dev/null || \
    echo "FFmpeg - LGPL licensed" > "${ARTIFACT_DIR}/LICENSE"
    _generate_env_sh "${ARTIFACT_DIR}" "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}"
    generate_artifact_manifest "${ARTIFACT_DIR}" \
        "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}" \
        "${PACKAGE_URL}" "${LICENSE_SPDX}" \
        "libvpx lame opus"

    # Quick verification inside post_build
    log_info "Verifying ffmpeg binary..."
    "${ARTIFACT_DIR}/bin/ffmpeg" -version || log_warn "ffmpeg binary check failed"
}

# =============================================================================
# CALLBACK: custom_test_command
# Verifies ffmpeg binary and codec availability
# =============================================================================
custom_test_command() {
    local ARTIFACT_DIR
    ARTIFACT_DIR="$(artifact_dir "${PROVIDES_ARTIFACT}" "${PACKAGE_VERSION}")"

    # Source env.sh to set LD_LIBRARY_PATH for ffmpeg's shared libraries
    source "${ARTIFACT_DIR}/env.sh"

    # Quick sanity: verify ffmpeg works and has expected codecs
    log_info "Testing ffmpeg binary..."
    "${ARTIFACT_DIR}/bin/ffmpeg" -version || { log_error "ffmpeg binary failed"; return 1; }

    log_info "Verifying codec availability..."
    "${ARTIFACT_DIR}/bin/ffmpeg" -codecs 2>/dev/null | grep -q "libvpx" || log_warn "libvpx codec not found"
    "${ARTIFACT_DIR}/bin/ffmpeg" -codecs 2>/dev/null | grep -q "libmp3lame" || log_warn "libmp3lame codec not found"
    "${ARTIFACT_DIR}/bin/ffmpeg" -codecs 2>/dev/null | grep -q "libopus" || log_warn "libopus codec not found"

    log_info "Verifying libraries..."
    for lib in avcodec avformat avutil swresample swscale; do
        if [[ ! -f "${ARTIFACT_DIR}/lib/lib${lib}.so" ]]; then
            log_error "Missing library: lib${lib}.so"
            return 1
        fi
    done

    log_info "ffmpeg tests passed"
}

# =============================================================================
# Build Configuration
# =============================================================================
BUILD_WHEEL="true"
SKIP_TESTS=true
LICENSE_SPDX="LGPL-2.1-or-later"

# =============================================================================
# Source the Python template to execute the build workflow
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
