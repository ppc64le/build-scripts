#!/bin/bash -e
# install_security_tools.sh
# Installs Syft and Grype for ppc64le into scan-tools-bin/

mkdir -p scan-tools-bin

echo "=================================================="
echo "Installing Syft & Grype for ppc64le"
echo "=================================================="

# Install Syft for ppc64le if not present
if [ ! -f "scan-tools-bin/syft" ]; then
  SYFT_VERSION=$(curl -s --retry 3 https://api.github.com/repos/anchore/syft/releases/latest | jq -r '.tag_name')
  echo "[*] Downloading Syft $SYFT_VERSION (ppc64le)..."
  wget -q --tries=3 "https://github.com/anchore/syft/releases/download/${SYFT_VERSION}/syft_${SYFT_VERSION#v}_linux_ppc64le.tar.gz"
  wget -q --tries=3 "https://github.com/anchore/syft/releases/download/${SYFT_VERSION}/syft_${SYFT_VERSION#v}_checksums.txt"
  if grep "syft_${SYFT_VERSION#v}_linux_ppc64le.tar.gz" "syft_${SYFT_VERSION#v}_checksums.txt" | sha256sum --check --status; then
    tar -xzf "syft_${SYFT_VERSION#v}_linux_ppc64le.tar.gz" syft
    mv syft scan-tools-bin/syft
    chmod +x scan-tools-bin/syft
    rm -f "syft_${SYFT_VERSION#v}_linux_ppc64le.tar.gz" "syft_${SYFT_VERSION#v}_checksums.txt"
    echo "[+] Syft installed successfully: $(scan-tools-bin/syft version 2>&1 | head -1)"
  else
    echo "[!] Checksum verification failed for Syft."
    exit 1
  fi
fi

# Install Grype for ppc64le if not present
if [ ! -f "scan-tools-bin/grype" ]; then
  GRYPE_VERSION=$(curl -s --retry 3 https://api.github.com/repos/anchore/grype/releases/latest | jq -r '.tag_name')
  echo "[*] Downloading Grype $GRYPE_VERSION (ppc64le)..."
  wget -q --tries=3 "https://github.com/anchore/grype/releases/download/${GRYPE_VERSION}/grype_${GRYPE_VERSION#v}_linux_ppc64le.tar.gz"
  wget -q --tries=3 "https://github.com/anchore/grype/releases/download/${GRYPE_VERSION}/grype_${GRYPE_VERSION#v}_checksums.txt"
  if grep "grype_${GRYPE_VERSION#v}_linux_ppc64le.tar.gz" "grype_${GRYPE_VERSION#v}_checksums.txt" | sha256sum --check --status; then
    tar -xzf "grype_${GRYPE_VERSION#v}_linux_ppc64le.tar.gz" grype
    mv grype scan-tools-bin/grype
    chmod +x scan-tools-bin/grype
    rm -f "grype_${GRYPE_VERSION#v}_linux_ppc64le.tar.gz" "grype_${GRYPE_VERSION#v}_checksums.txt"
    echo "[+] Grype installed successfully: $(scan-tools-bin/grype version 2>&1 | head -1)"
  else
    echo "[!] Checksum verification failed for Grype."
    exit 1
  fi
fi

echo "=================================================="
echo "Security tools ready in scan-tools-bin/"
echo "=================================================="
