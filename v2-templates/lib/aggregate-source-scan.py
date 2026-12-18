#!/usr/bin/env python3
"""
aggregate-source-scan.py - Correlate and aggregate source code scan results
from Syft, Grype, and Trivy into a consolidated report matching the
Abyss schema (e.g., Abyss_2.3.4.json).

Usage:
    python3 aggregate-source-scan.py \
        --package <package_name> \
        --version <package_version> \
        [--syft-sbom <path>] \
        [--grype-sbom <path>] \
        [--grype-cves <path>] \
        [--trivy-sbom <path>] \
        [--trivy-cves <path>] \
        --output <output_path>
"""

import argparse
import json
import os
import sys
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple


def _load_json_file(file_path: Optional[str]) -> Optional[Any]:
    """Safely loads a JSON file. Returns None if file does not exist or is invalid."""
    if not file_path:
        return None
    p = Path(file_path)
    if not p.is_file() or p.stat().st_size == 0:
        return None
    try:
        with open(p, "r", encoding="utf-8", errors="replace") as f:
            return json.load(f)
    except Exception as e:
        print(f"[WARN] Failed to parse JSON from {file_path}: {e}", file=sys.stderr)
        return None


def _extract_cyclonedx_licenses(component: Dict[str, Any]) -> str:
    """Extracts license string from a CycloneDX component."""
    licenses = component.get("licenses", [])
    if not licenses:
        return "-"

    found = []
    for lic_entry in licenses:
        if not isinstance(lic_entry, dict):
            continue
        lic_obj = lic_entry.get("license")
        if isinstance(lic_obj, dict):
            lic_name = lic_obj.get("id") or lic_obj.get("name")
            if lic_name:
                found.append(str(lic_name))
        elif "expression" in lic_entry and lic_entry["expression"]:
            found.append(str(lic_entry["expression"]))

    if found:
        return ", ".join(found)
    return "-"


def _parse_cyclonedx_sbom(data: Optional[Dict[str, Any]]) -> Dict[Tuple[str, str], str]:
    """
    Parses a CycloneDX JSON SBOM.
    Returns mapping: (name, version) -> license_string
    """
    if not data or not isinstance(data, dict):
        return {}

    components = data.get("components", [])
    result: Dict[Tuple[str, str], str] = {}
    for comp in components:
        if not isinstance(comp, dict):
            continue
        name = comp.get("name")
        version = comp.get("version") or "-"
        if not name:
            continue
        lic_str = _extract_cyclonedx_licenses(comp)
        result[(name, version)] = lic_str
    return result


def _parse_grype_cves(data: Optional[Dict[str, Any]]) -> Dict[Tuple[str, str], Dict[str, Any]]:
    """
    Parses Grype JSON vulnerability report.
    Returns mapping: (PkgName, VulnerabilityID) -> dict of CVE metadata & Grype link.
    """
    if not data or not isinstance(data, dict):
        return {}

    matches = data.get("matches", [])
    results: Dict[Tuple[str, str], Dict[str, Any]] = {}

    for match in matches:
        if not isinstance(match, dict):
            continue
        vuln = match.get("vulnerability", {})
        artifact = match.get("artifact", {})

        pkg_name = artifact.get("name") or ""
        installed_ver = artifact.get("version") or ""
        vuln_id = vuln.get("id") or ""
        if not pkg_name or not vuln_id:
            continue

        severity = (vuln.get("severity") or "UNKNOWN").upper()
        fix_info = vuln.get("fix", {})
        fixed_versions = fix_info.get("versions") or []
        fixed_ver = ", ".join(fixed_versions) if fixed_versions else ""

        grype_link = (
            vuln.get("dataSource")
            or (vuln.get("urls", [""])[0] if vuln.get("urls") else "")
            or f"https://access.redhat.com/security/cve/{vuln_id}"
        )

        key = (pkg_name, vuln_id)
        if key not in results:
            results[key] = {
                "PkgName": pkg_name,
                "VulnerabilityID": vuln_id,
                "InstalledVersion": installed_ver,
                "FixedVersion": fixed_ver,
                "Severity": severity,
                "Grype": grype_link,
            }
        else:
            if not results[key].get("FixedVersion") and fixed_ver:
                results[key]["FixedVersion"] = fixed_ver
            if "Grype" not in results[key]:
                results[key]["Grype"] = grype_link

    return results


def _parse_trivy_cves(data: Optional[Dict[str, Any]]) -> Dict[Tuple[str, str], Dict[str, Any]]:
    """
    Parses Trivy JSON vulnerability report.
    Returns mapping: (PkgName, VulnerabilityID) -> dict of CVE metadata & Trivy link.
    """
    if not data or not isinstance(data, dict):
        return {}

    results: Dict[Tuple[str, str], Dict[str, Any]] = {}
    sections = data.get("Results", [])
    if not isinstance(sections, list):
        return results

    for section in sections:
        if not isinstance(section, dict):
            continue
        vulns = section.get("Vulnerabilities", []) or []
        for vuln in vulns:
            if not isinstance(vuln, dict):
                continue
            pkg_name = vuln.get("PkgName") or ""
            vuln_id = vuln.get("VulnerabilityID") or ""
            if not pkg_name or not vuln_id:
                continue

            installed_ver = vuln.get("InstalledVersion") or ""
            fixed_ver = vuln.get("FixedVersion") or ""
            severity = (vuln.get("Severity") or "UNKNOWN").upper()

            trivy_link = (
                vuln.get("PrimaryURL")
                or (vuln.get("References", [""])[0] if vuln.get("References") else "")
                or f"https://avd.aquasec.com/nvd/{vuln_id.lower()}"
            )

            key = (pkg_name, vuln_id)
            if key not in results:
                results[key] = {
                    "PkgName": pkg_name,
                    "VulnerabilityID": vuln_id,
                    "InstalledVersion": installed_ver,
                    "FixedVersion": fixed_ver,
                    "Severity": severity,
                    "Trivy": trivy_link,
                }
            else:
                if not results[key].get("FixedVersion") and fixed_ver:
                    results[key]["FixedVersion"] = fixed_ver
                if "Trivy" not in results[key]:
                    results[key]["Trivy"] = trivy_link

    return results


def build_consolidated_report(
    package_name: str,
    package_version: str,
    syft_sbom_data: Optional[Dict[str, Any]],
    grype_sbom_data: Optional[Dict[str, Any]],
    grype_cves_data: Optional[Dict[str, Any]],
    trivy_sbom_data: Optional[Dict[str, Any]],
    trivy_cves_data: Optional[Dict[str, Any]],
    syft_ran: bool = False,
    grype_ran: bool = False,
    trivy_ran: bool = False,
) -> Dict[str, Any]:
    """Combines SBOM and CVE results into the canonical Abyss JSON schema."""

    # Parse SBOMs
    syft_components = _parse_cyclonedx_sbom(syft_sbom_data)
    grype_components = _parse_cyclonedx_sbom(grype_sbom_data)
    trivy_components = _parse_cyclonedx_sbom(trivy_sbom_data)

    # Correlate all unique (name, version) components
    all_comp_keys = set(syft_components.keys()) | set(grype_components.keys()) | set(trivy_components.keys())
    sorted_comp_keys = sorted(all_comp_keys, key=lambda k: (k[0].lower(), k[1].lower()))

    sbom_list: List[Dict[str, Any]] = []
    for comp_name, comp_ver in sorted_comp_keys:
        entry: Dict[str, Any] = {
            "name": comp_name,
            "version": comp_ver,
        }
        if (comp_name, comp_ver) in grype_components:
            entry["Grype"] = {
                "licenses": grype_components[(comp_name, comp_ver)],
                "approved": False,
            }
        if (comp_name, comp_ver) in syft_components:
            entry["Syft"] = {
                "licenses": syft_components[(comp_name, comp_ver)],
                "approved": False,
            }
        if (comp_name, comp_ver) in trivy_components:
            entry["Trivy"] = {
                "licenses": trivy_components[(comp_name, comp_ver)],
                "approved": False,
            }
        sbom_list.append(entry)

    # Parse CVEs
    grype_cves = _parse_grype_cves(grype_cves_data)
    trivy_cves = _parse_trivy_cves(trivy_cves_data)

    # Correlate all unique (PkgName, VulnerabilityID)
    all_cve_keys = set(grype_cves.keys()) | set(trivy_cves.keys())

    severity_order = {"CRITICAL": 0, "HIGH": 1, "MEDIUM": 2, "LOW": 3, "UNKNOWN": 4}
    sorted_cve_keys = sorted(
        all_cve_keys,
        key=lambda k: (
            severity_order.get((grype_cves.get(k) or trivy_cves.get(k, {})).get("Severity", "UNKNOWN"), 5),
            k[0].lower(),
            k[1],
        ),
    )

    cve_list: List[Dict[str, Any]] = []
    for key in sorted_cve_keys:
        g_info = grype_cves.get(key)
        t_info = trivy_cves.get(key)
        base_info = t_info or g_info
        if not base_info:
            continue

        cve_entry: Dict[str, Any] = {
            "PkgName": base_info["PkgName"],
            "VulnerabilityID": base_info["VulnerabilityID"],
            "InstalledVersion": base_info["InstalledVersion"],
            "FixedVersion": base_info["FixedVersion"],
            "Severity": base_info["Severity"],
        }
        if t_info and "Trivy" in t_info:
            cve_entry["Trivy"] = t_info["Trivy"]
        if g_info and "Grype" in g_info:
            cve_entry["Grype"] = g_info["Grype"]

        cve_list.append(cve_entry)

    # Construct overall root structure
    report: Dict[str, Any] = {
        "package": package_name,
        "icr": [],
        "quay": [],
        "local": [
            {
                "Tag": package_version,
                "Link": "#",
                "Tools": {
                    "source": {
                        "Trivy": {
                            "CVE": trivy_ran or bool(trivy_cves),
                            "SBOM": trivy_ran or bool(trivy_components),
                        },
                        "Grype": {
                            "CVE": grype_ran or bool(grype_cves),
                            "SBOM": grype_ran or bool(grype_components),
                        },
                        "Syft": {
                            "CVE": False,
                            "SBOM": syft_ran or bool(syft_components),
                        },
                        "Clair": {
                            "CVE": False,
                            "SBOM": False,
                        },
                    },
                    "image": {
                        "Trivy": {"CVE": False, "SBOM": False},
                        "Grype": {"CVE": False, "SBOM": False},
                        "Syft": {"CVE": False, "SBOM": False},
                        "Clair": {"CVE": False, "SBOM": False},
                    },
                },
                "source": {
                    "SBOM": sbom_list,
                    "CVE": cve_list,
                },
                "image": {
                    "SBOM": [],
                    "CVE": [],
                },
            }
        ],
    }

    return report


def main():
    parser = argparse.ArgumentParser(description="Correlate and aggregate Syft, Grype, and Trivy scan results.")
    parser.add_argument("--package", required=True, help="Package name (e.g., Abyss, pyzmq)")
    parser.add_argument("--version", required=True, help="Package version (e.g., 2.3.4)")
    parser.add_argument("--syft-sbom", help="Path to Syft CycloneDX JSON SBOM")
    parser.add_argument("--grype-sbom", help="Path to Grype CycloneDX JSON SBOM")
    parser.add_argument("--grype-cves", help="Path to Grype JSON CVE report")
    parser.add_argument("--trivy-sbom", help="Path to Trivy CycloneDX JSON SBOM")
    parser.add_argument("--trivy-cves", help="Path to Trivy JSON CVE report")
    parser.add_argument("--output", required=True, help="Destination output path for consolidated JSON")

    args = parser.parse_args()

    syft_sbom_data = _load_json_file(args.syft_sbom)
    grype_sbom_data = _load_json_file(args.grype_sbom)
    grype_cves_data = _load_json_file(args.grype_cves)
    trivy_sbom_data = _load_json_file(args.trivy_sbom)
    trivy_cves_data = _load_json_file(args.trivy_cves)

    syft_ran = args.syft_sbom is not None and Path(args.syft_sbom).is_file()
    grype_ran = (args.grype_sbom is not None and Path(args.grype_sbom).is_file()) or (
        args.grype_cves is not None and Path(args.grype_cves).is_file()
    )
    trivy_ran = (args.trivy_sbom is not None and Path(args.trivy_sbom).is_file()) or (
        args.trivy_cves is not None and Path(args.trivy_cves).is_file()
    )

    report = build_consolidated_report(
        package_name=args.package,
        package_version=args.version,
        syft_sbom_data=syft_sbom_data,
        grype_sbom_data=grype_sbom_data,
        grype_cves_data=grype_cves_data,
        trivy_sbom_data=trivy_sbom_data,
        trivy_cves_data=trivy_cves_data,
        syft_ran=syft_ran,
        grype_ran=grype_ran,
        trivy_ran=trivy_ran,
    )

    out_path = Path(args.output)
    out_path.parent.mkdir(parents=True, exist_ok=True)

    with open(out_path, "w", encoding="utf-8") as f:
        json.dump(report, f, indent=4)

    print(f"[INFO] Consolidated report written to: {out_path}")
    print(f"[INFO] Total source SBOM components: {len(report['local'][0]['source']['SBOM'])}")
    print(f"[INFO] Total source CVEs: {len(report['local'][0]['source']['CVE'])}")


if __name__ == "__main__":
    main()

