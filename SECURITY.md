# Security Policy

## Scope

Windows Debloated Canary is a local Windows administration tool. It modifies registry keys, services, scheduled tasks, optional features, and installed applications on the machine where it runs. It does not operate as a service, does not accept network connections, and does not collect or transmit data.

Security vulnerabilities in this project typically fall into one of these categories:

- A manifest action that unintentionally weakens a Windows security boundary (e.g. touching Defender, Firewall, or Windows Update engine).
- A script that could be exploited to run arbitrary code via path injection, unsafe string handling, or unvalidated external input.
- A protected-component bypass — an action that modifies something listed in `config/protected-components.json` without an explicit opt-in flag.

## Supported versions

Only the `main` branch is supported. Canary builds on other branches are explicitly experimental.

## Reporting a vulnerability

**Do not open a public GitHub issue for security vulnerabilities.**

Instead, use GitHub's private [Security Advisories](https://github.com/Mykola-08/windows-debloated-canary/security/advisories/new) feature to report privately.

Include:

- A description of the vulnerability and the affected file(s) and line(s).
- Steps to reproduce or a proof-of-concept.
- The potential impact (e.g. privilege escalation, protected component bypass, arbitrary code execution).
- Whether you believe the issue affects only specific Windows versions or all supported builds.

You will receive a response within 7 days. If the issue is confirmed, a fix will be developed and released as quickly as possible, along with a public disclosure once the fix is available.

## Protected components

The following are **always protected** from modification by this tool and must not be touched by any manifest action:

Windows Defender · Windows Firewall · Windows Update engine · Microsoft Store / WinGet · BITS · Windows Activation · System Recovery · Device drivers · Networking stack · Audio subsystem · Input devices · Bluetooth · Biometrics · Printing

If you find an action that touches any of these without an explicit protected-component guard, please report it using the advisory process above.
