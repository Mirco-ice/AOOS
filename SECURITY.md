# Security Policy

## Reporting a Vulnerability

AOOS takes security seriously. If you discover a security vulnerability in the
AOOS Workbench, please report it privately instead of opening a public issue.

Please email the maintainers with a description of the vulnerability, the
affected version(s), and reproduction steps if available. Do not include
sensitive credentials or other confidential data in the report.

## Response

We will acknowledge receipt of your report and work with you to understand and
resolve the issue. We ask that you give us a reasonable period to respond and
remediate before disclosing the vulnerability publicly.

## Scope

This policy applies to the AOOS Workbench repository (Flutter/Dart source code,
assets, and build configuration).

### Out of Scope

- **The Runtime** — The Runtime is private and user-owned. It is not part of
  this repository. Users are responsible for securing their own Runtime folders
  and any data stored in them.
- **Local AI integration** — Issues with third-party services such as Ollama
  should be reported to the respective project.

## Security Best Practices

- Keep your Runtime folder on trusted, private storage.
- Do not store secrets or credentials in Runtime Markdown files that you share.
- Use the latest release of the Workbench.
