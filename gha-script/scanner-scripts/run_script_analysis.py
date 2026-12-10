#!/usr/bin/env python3
"""
run_script_analysis.py
Layer 1 Security Validation: Analyzes changed shell scripts using ShellCheck and Semgrep.

Usage:
    python3 gha-script/scanner-scripts/run_script_analysis.py [optional_file1.sh optional_file2.sh ...]
"""

import json
import os
import shutil
import subprocess
import sys


def find_changed_scripts(cli_args):
    if cli_args:
        scripts = [f for f in cli_args if f.endswith('.sh') and os.path.isfile(f)]
        return scripts

    changed_files = os.environ.get('CHANGED_FILES', '')
    scripts = []
    for line in changed_files.strip().splitlines():
        line = line.strip()
        if not line or not line.endswith('.sh'):
            continue
        # Exclude internal maintenance scripts from strict package-script analysis if needed
        if line.startswith(('gha-script/', 'script/', 'process_bom/', 'templates/')):
            continue
        if os.path.isfile(line):
            scripts.append(line)
    return scripts


def run_shellcheck(scripts):
    print(f"[*] Running ShellCheck on {len(scripts)} script(s)...")
    if not shutil.which('shellcheck'):
        print("[!] Warning: 'shellcheck' binary not found. Skipping ShellCheck analysis.")
        return []

    results = []
    try:
        proc = subprocess.run(
            ['shellcheck', '-f', 'json', *scripts],
            capture_output=True,
            text=True,
            check=False
        )
        if proc.stdout.strip():
            raw_findings = json.loads(proc.stdout)
            for item in raw_findings:
                results.append({
                    'tool': 'ShellCheck',
                    'file': item.get('file'),
                    'line': item.get('line'),
                    'column': item.get('column'),
                    'rule_id': f"SC{item.get('code')}",
                    'severity': item.get('level', 'info').upper(),
                    'message': item.get('message'),
                    'url': f"https://www.shellcheck.net/wiki/SC{item.get('code')}"
                })
    except Exception as e:
        print(f"[!] Error running ShellCheck: {e}")

    return results


def run_semgrep(scripts, rules_path):
    print(f"[*] Running Semgrep with rules: {rules_path}...")
    if not shutil.which('semgrep'):
        print("[!] Warning: 'semgrep' binary not found. Skipping Semgrep analysis.")
        return []

    results = []
    try:
        cmd = ['semgrep', '--config', rules_path, '--json', *scripts]
        proc = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            check=False
        )
        if proc.stdout.strip():
            data = json.loads(proc.stdout)
            for item in data.get('results', []):
                results.append({
                    'tool': 'Semgrep',
                    'file': item.get('path'),
                    'line': item.get('start', {}).get('line'),
                    'column': item.get('start', {}).get('col'),
                    'rule_id': item.get('check_id'),
                    'severity': item.get('extra', {}).get('severity', 'WARNING').upper(),
                    'message': item.get('extra', {}).get('message', ''),
                    'url': ''
                })
    except Exception as e:
        print(f"[!] Error running Semgrep: {e}")

    return results


def write_step_summary(scripts, findings):
    summary_file = os.environ.get('GITHUB_STEP_SUMMARY')
    if not summary_file:
        return

    errors = [f for f in findings if f['severity'] in ('ERROR', 'HIGH', 'CRITICAL')]
    warnings = [f for f in findings if f['severity'] in ('WARNING', 'WARN', 'MEDIUM')]
    infos = [f for f in findings if f['severity'] not in ('ERROR', 'HIGH', 'CRITICAL', 'WARNING', 'WARN', 'MEDIUM')]

    lines = [
        "## 🛡️ Layer 1: Script Security Analysis (ShellCheck + Semgrep)",
        f"**Scripts Analyzed:** {len(scripts)}",
        "",
        "| Severity | Count |",
        "| :--- | :--- |",
        f"| 🔴 High / Error | {len(errors)} |",
        f"| 🟡 Medium / Warning | {len(warnings)} |",
        f"| ℹ️ Info / Style | {len(infos)} |",
        ""
    ]

    if findings:
        lines.append("### Findings Details")
        lines.append("| Tool | File:Line | Rule | Severity | Message |")
        lines.append("| :--- | :--- | :--- | :--- | :--- |")
        for f in findings:
            loc = f"{f['file']}:{f['line']}"
            rule = f"[{f['rule_id']}]({f['url']})" if f.get('url') else f"`{f['rule_id']}`"
            sev = f"🔴 {f['severity']}" if f['severity'] in ('ERROR', 'HIGH', 'CRITICAL') else f"🟡 {f['severity']}" if f['severity'] in ('WARNING', 'WARN') else f"ℹ️ {f['severity']}"
            msg = f['message'].replace('|', '\\|').replace('\n', ' ')
            lines.append(f"| {f['tool']} | `{loc}` | {rule} | {sev} | {msg} |")
    else:
        lines.append("✅ **No script security issues detected.**")

    try:
        with open(summary_file, 'a', encoding='utf-8') as f:
            f.write('\n'.join(lines) + '\n\n')
    except Exception as e:
        print(f"[!] Failed to write GITHUB_STEP_SUMMARY: {e}")


def main():
    cli_args = sys.argv[1:]
    scripts = find_changed_scripts(cli_args)

    if not scripts:
        print("[*] No target .sh build scripts found for Layer 1 analysis.")
        return 0

    print(f"[*] Analyzing scripts: {', '.join(scripts)}")
    current_dir = os.path.dirname(os.path.abspath(__file__))
    rules_path = os.path.join(current_dir, 'semgrep_build_script_rules.yaml')

    shellcheck_findings = run_shellcheck(scripts)
    semgrep_findings = run_semgrep(scripts, rules_path)

    all_findings = shellcheck_findings + semgrep_findings

    # Save JSON report
    report_path = 'script_analysis_report.json'
    with open(report_path, 'w', encoding='utf-8') as f:
        json.dump({'scripts': scripts, 'findings': all_findings}, f, indent=2)
    print(f"[*] Saved report to {report_path}")

    # Write GitHub Step Summary
    write_step_summary(scripts, all_findings)

    # Print summary to stdout
    print(f"\n[=] Script Analysis Completed with {len(all_findings)} finding(s).")
    for f in all_findings:
        print(f" - [{f['tool']}] {f['severity']} {f['file']}:{f['line']} ({f['rule_id']}): {f['message']}")

    # Check for blocking errors if desired
    errors = [f for f in all_findings if f['severity'] in ('ERROR', 'HIGH', 'CRITICAL')]
    if errors:
        print(f"\n[!] Found {len(errors)} error-level security finding(s).")
        # In initial rollout, we can warn or fail. Returning 0 or 1 based on policy.
        # Allow FAIL_ON_SCRIPT_ERROR env var to control blocking vs advisory mode
        if os.environ.get('FAIL_ON_SCRIPT_ERROR', 'false').lower() == 'true':
            return 1

    return 0


if __name__ == '__main__':
    sys.exit(main())
