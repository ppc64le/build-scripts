#!/usr/bin/env python3
"""
calculate_sbom_delta.py
Calculates the delta between two CycloneDX or Syft JSON SBOMs (After - Before).
Produces a valid CycloneDX delta SBOM containing only packages added or modified during build.

Usage:
    python3 calculate_sbom_delta.py <sbom_before.json> <sbom_after.json> <sbom_delta.json>
"""

import copy
import json
import sys


def load_sbom(file_path):
    try:
        with open(file_path, "r", encoding="utf-8") as f:
            return json.load(f)
    except Exception as e:
        print(f"[!] Error loading SBOM from {file_path}: {e}")
        return None


def get_component_key(comp):
    """
    Returns unique identifier tuple for a component (name, version, type).
    """
    name = (comp.get("name") or "").strip().lower()
    version = (comp.get("version") or "").strip()
    purl = (comp.get("purl") or "").strip()
    comp_type = (comp.get("type") or "").strip().lower()

    if purl:
        return ("purl", purl)
    return ("name_ver", name, version, comp_type)


def compute_delta_cyclonedx(before_sbom, after_sbom):
    """
    Computes delta for CycloneDX JSON format.
    """
    before_components = before_sbom.get("components", [])
    after_components = after_sbom.get("components", [])

    before_keys = {get_component_key(c) for c in before_components if get_component_key(c)}

    delta_components = []
    for comp in after_components:
        key = get_component_key(comp)
        if key and key not in before_keys:
            delta_components.append(comp)

    delta_sbom = copy.deepcopy(after_sbom)
    delta_sbom["components"] = delta_components

    # Update metadata
    if "metadata" in delta_sbom:
        delta_sbom["metadata"]["tools"] = delta_sbom["metadata"].get("tools", [])
        if isinstance(delta_sbom["metadata"]["tools"], list):
            delta_sbom["metadata"]["tools"].append({"name": "calculate_sbom_delta.py", "version": "1.0"})

    return delta_sbom, len(before_components), len(after_components), len(delta_components)


def compute_delta_syft(before_sbom, after_sbom):
    """
    Computes delta for Syft native JSON format.
    """
    before_artifacts = before_sbom.get("artifacts", [])
    after_artifacts = after_sbom.get("artifacts", [])

    before_keys = {get_component_key(c) for c in before_artifacts if get_component_key(c)}

    delta_artifacts = []
    for art in after_artifacts:
        key = get_component_key(art)
        if key and key not in before_keys:
            delta_artifacts.append(art)

    delta_sbom = copy.deepcopy(after_sbom)
    delta_sbom["artifacts"] = delta_artifacts

    return delta_sbom, len(before_artifacts), len(after_artifacts), len(delta_artifacts)


def main():
    if len(sys.argv) < 4:
        print("Usage: calculate_sbom_delta.py <sbom_before.json> <sbom_after.json> <sbom_delta.json>")
        sys.exit(1)

    before_path = sys.argv[1]
    after_path = sys.argv[2]
    delta_path = sys.argv[3]

    print(f"[*] Calculating SBOM Delta: {after_path} - {before_path} -> {delta_path}")

    before_sbom = load_sbom(before_path)
    after_sbom = load_sbom(after_path)

    if not before_sbom or not after_sbom:
        print("[!] Failed to load input SBOMs.")
        sys.exit(1)

    # Detect format
    if "bomFormat" in after_sbom and after_sbom.get("bomFormat") == "CycloneDX":
        delta_sbom, n_before, n_after, n_delta = compute_delta_cyclonedx(before_sbom, after_sbom)
    elif "artifacts" in after_sbom:
        delta_sbom, n_before, n_after, n_delta = compute_delta_syft(before_sbom, after_sbom)
    else:
        # Default fallback to CycloneDX components
        delta_sbom, n_before, n_after, n_delta = compute_delta_cyclonedx(before_sbom, after_sbom)

    print(f"[+] Total components before build: {n_before}")
    print(f"[+] Total components after build:  {n_after}")
    print(f"[+] Added/Updated components in delta: {n_delta}")

    with open(delta_path, "w", encoding="utf-8") as f:
        json.dump(delta_sbom, f, indent=2)

    print(f"[+] Saved delta SBOM to {delta_path}")


if __name__ == "__main__":
    main()
