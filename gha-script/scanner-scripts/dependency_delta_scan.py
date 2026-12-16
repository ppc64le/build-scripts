#!/usr/bin/env python3
"""
dependency_delta_scan.py
Layer 2 Security Validation: Dependency Vulnerability Analysis using Syft and Grype SBOM Delta.

Process:
1. Generate SBOM for base container image (Syft)
2. Generate SBOM for post-build container image (Syft)
3. Calculate Dependency Delta (calculate_sbom_delta.py)
4. Scan Delta using Grype
5. Generate and publish CVE report to GITHUB_STEP_SUMMARY and JSON report
"""

import json
import os
import shutil
import subprocess
import sys


def find_tool(tool_name):
    # Check PATH first
    path = shutil.which(tool_name)
    if path:
        return path
    # Check scan-tools-bin/ in current workspace
    local_path = os.path.join(os.getcwd(), 'scan-tools-bin', tool_name)
    if os.path.isfile(local_path) and os.access(local_path, os.X_OK):
        return local_path
    return None


def run_command(cmd, desc):
    print(f"[*] {desc}")
    print(f"    Command: {' '.join(cmd)}")
    proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if proc.returncode != 0:
        print(f"[!] Warning: {desc} exited with code {proc.returncode}")
        if proc.stderr:
            print(f"    Stderr: {proc.stderr.strip()[:300]}")
    return proc


def generate_sbom(syft_bin, target, output_file):
    cmd = [syft_bin, '-q', '-o', 'cyclonedx-json', target]
    proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if proc.returncode == 0 and proc.stdout.strip():
        with open(output_file, 'w', encoding='utf-8') as f:
            f.write(proc.stdout)
        print(f"[+] Successfully generated SBOM for '{target}' -> {output_file}")
        return True
    else:
        print(f"[!] Failed to generate SBOM for '{target}': {proc.stderr}")
        return False


def run_grype_scan(grype_bin, sbom_file, output_file):
    cmd = [grype_bin, '-q', '-o', 'json', f'sbom:{sbom_file}']
    proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if proc.stdout.strip():
        with open(output_file, 'w', encoding='utf-8') as f:
            f.write(proc.stdout)
        print(f"[+] Grype scan completed -> {output_file}")
        return True
    else:
        print(f"[!] Grype scan produced no output or failed: {proc.stderr}")
        return False


def parse_and_summarize_grype(grype_json_path, delta_sbom_path, output_md_path=None):
    try:
        with open(grype_json_path, 'r', encoding='utf-8') as f:
            report = json.load(f)
    except Exception as e:
        print(f"[!] Error parsing Grype report: {e}")
        return {}

    delta_comp_count = 0
    try:
        with open(delta_sbom_path, 'r', encoding='utf-8') as f:
            delta_data = json.load(f)
            delta_comp_count = len(delta_data.get('components', []))
    except Exception:
        pass

    matches = report.get('matches', [])
    severity_counts = {
        'Critical': 0,
        'High': 0,
        'Medium': 0,
        'Low': 0,
        'Negligible': 0,
        'Unknown': 0
    }

    vulnerabilities = []
    for match in matches:
        vuln = match.get('vulnerability', {})
        artifact = match.get('artifact', {})
        fix = vuln.get('fix', {})
        
        sev = vuln.get('severity', 'Unknown').capitalize()
        if sev not in severity_counts:
            sev = 'Unknown'
        severity_counts[sev] += 1

        vulnerabilities.append({
            'cve_id': vuln.get('id', 'N/A'),
            'package': artifact.get('name', 'N/A'),
            'installed_version': artifact.get('version', 'N/A'),
            'type': artifact.get('type', 'N/A'),
            'severity': sev,
            'fix_versions': ', '.join(fix.get('versions', [])) or 'None',
            'fix_state': fix.get('state', 'unknown'),
            'description': vuln.get('description', '')
        })

    # Sort vulnerabilities by severity
    sev_order = {'Critical': 0, 'High': 1, 'Medium': 2, 'Low': 3, 'Negligible': 4, 'Unknown': 5}
    vulnerabilities.sort(key=lambda x: (sev_order.get(x['severity'], 99), x['package']))

    # Generate Markdown Summary
    lines = [
        "## 📦 Layer 2: Dependency Vulnerability Analysis (Syft + Grype SBOM Delta)",
        f"**Delta Dependencies Detected:** {delta_comp_count} packages added/updated by build script.",
        f"**Total Vulnerabilities in Delta:** {len(matches)}",
        "",
        "| Severity | Count |",
        "| :--- | :--- |",
        f"| 🛑 Critical | {severity_counts['Critical']} |",
        f"| 🔴 High | {severity_counts['High']} |",
        f"| 🟡 Medium | {severity_counts['Medium']} |",
        f"| 🟢 Low | {severity_counts['Low']} |",
        f"| ⚪ Negligible / Unknown | {severity_counts['Negligible'] + severity_counts['Unknown']} |",
        ""
    ]

    if vulnerabilities:
        lines.append("### Vulnerability Findings in Newly Installed Dependencies")
        lines.append("| CVE ID | Package | Version | Type | Severity | Fix Version |")
        lines.append("| :--- | :--- | :--- | :--- | :--- | :--- |")
        for v in vulnerabilities[:40]:  # Cap at top 40 for readable summary
            sev_badge = f"🛑 {v['severity']}" if v['severity'] == 'Critical' else f"🔴 {v['severity']}" if v['severity'] == 'High' else f"🟡 {v['severity']}" if v['severity'] == 'Medium' else f"🟢 {v['severity']}"
            lines.append(f"| `{v['cve_id']}` | `{v['package']}` | `{v['installed_version']}` | {v['type']} | {sev_badge} | `{v['fix_versions']}` |")
        if len(vulnerabilities) > 40:
            lines.append(f"*(and {len(vulnerabilities) - 40} more vulnerabilities in full artifact)*")
    else:
        lines.append("✅ **No CVEs detected in dependencies introduced by this build script.**")

    md_content = '\n'.join(lines) + '\n\n'

    # Write to GITHUB_STEP_SUMMARY if available
    summary_file = os.environ.get('GITHUB_STEP_SUMMARY')
    if summary_file:
        try:
            with open(summary_file, 'a', encoding='utf-8') as f:
                f.write(md_content)
        except Exception as e:
            print(f"[!] Failed to write to GITHUB_STEP_SUMMARY: {e}")

    if output_md_path:
        with open(output_md_path, 'w', encoding='utf-8') as f:
            f.write(md_content)

    return severity_counts


def main():
    base_image = os.environ.get('BASE_DOCKER_IMAGE')
    if not base_image and os.path.exists('base_docker_image.txt'):
        with open('base_docker_image.txt', 'r') as f:
            base_image = f.read().strip()
    if not base_image:
        base_image = 'registry.access.redhat.com/ubi9/ubi:9.3'

    post_image = os.environ.get('POST_BUILD_DOCKER_IMAGE')

    if not post_image and os.path.exists('container_snapshot_tag.txt'):
        with open('container_snapshot_tag.txt', 'r') as f:
            post_image = f.read().strip()

    if not post_image:
        print("[!] No post-build container image specified (POST_BUILD_DOCKER_IMAGE or container_snapshot_tag.txt).")
        print("    Skipping Layer 2 Dependency Delta scan.")
        return 0

    print("=" * 80)
    print("LAYER 2: DEPENDENCY VULNERABILITY ANALYSIS (SYFT + GRYPE)")
    print(f"  Base Image:       {base_image}")
    print(f"  Post-Build Image: {post_image}")
    print("=" * 80)

    syft_bin = find_tool('syft')
    grype_bin = find_tool('grype')

    if not syft_bin:
        print("[!] Syft binary not found. Cannot proceed with SBOM generation.")
        return 0

    if not grype_bin:
        print("[!] Grype binary not found. Cannot proceed with vulnerability scanning.")
        return 0

    os.makedirs('security-reports', exist_ok=True)
    sbom_before = 'security-reports/sbom_before.json'
    sbom_after = 'security-reports/sbom_after.json'
    sbom_delta = 'security-reports/sbom_delta.json'
    grype_report = 'security-reports/grype_delta_report.json'

    # 1. Generate SBOM Before
    if not generate_sbom(syft_bin, base_image, sbom_before):
        return 1

    # 2. Generate SBOM After
    if not generate_sbom(syft_bin, post_image, sbom_after):
        return 1

    # 3. Calculate Delta
    calc_script = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'calculate_sbom_delta.py')
    cmd = [sys.executable, calc_script, sbom_before, sbom_after, sbom_delta]
    res = subprocess.run(cmd, check=False)
    if res.returncode != 0:
        print("[!] Failed to compute SBOM delta.")
        return 1

    # 4. Scan Delta with Grype
    if not run_grype_scan(grype_bin, sbom_delta, grype_report):
        return 1

    # 5. Parse and Summarize
    counts = parse_and_summarize_grype(grype_report, sbom_delta, 'security-reports/dependency_cve_summary.md')

    print("\n" + "=" * 80)
    print("DEPENDENCY SECURITY SUMMARY:")
    for sev, count in counts.items():
        print(f"  {sev:12}: {count}")
    print("=" * 80)

    # Clean up snapshot image if requested
    if os.environ.get('CLEANUP_SNAPSHOT_IMAGE', 'true').lower() == 'true':
        try:
            subprocess.run(['docker', 'rmi', post_image], capture_output=True, check=False)
            print(f"[+] Cleaned up temporary container snapshot image: {post_image}")
        except Exception:
            pass

    # Optional failure policy (configurable via env var)
    if os.environ.get('FAIL_ON_CRITICAL_CVE', 'false').lower() == 'true' and counts.get('Critical', 0) > 0:
        print(f"\n[!] Blocking build: Detected {counts['Critical']} Critical CVE(s) in added dependencies.")
        return 1

    return 0


if __name__ == '__main__':
    sys.exit(main())
