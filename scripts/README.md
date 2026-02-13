---
title: Scripts
description: Automation scripts (bash wrappers over PowerShell) for linting, validation, and security
author: HVE Core Team
ms.date: 2025-11-05
ms.topic: reference
keywords:
  - powershell
  - scripts
  - automation
  - linting
  - security
estimated_reading_time: 5
---

This directory contains automation scripts with **bash entrypoints** that call the underlying PowerShell implementations for linting, validation, and security checks in the `hve-core` repository.

## Directory Structure

```text
scripts/
├── dev-tools/       Development utilities (PR reference generation)
├── extension/       VS Code extension packaging utilities
├── lib/             Shared utility modules
├── linting/         PowerShell linting and validation scripts
├── security/        Security scanning and SHA pinning scripts
└── tests/           Pester test organization
```

## Dev Tools

Development utilities for working with hve-core.

| Script                     | Purpose                                   |
|----------------------------|-------------------------------------------|
| `Generate-PrReference.sh`  | Generate PR reference XML for reviews     |
| `Generate-PrReference.ps1` | PowerShell implementation (called by .sh) |
| `pr-ref-gen.sh`            | Alias wrapper for PR reference generation |

## Extension

VS Code extension packaging utilities.

| Script                  | Purpose                                   |
|-------------------------|-------------------------------------------|
| `Package-Extension.sh`  | Package the VS Code extension             |
| `Prepare-Extension.sh`  | Prepare extension contents for packaging  |
| `Package-Extension.ps1` | PowerShell implementation (called by .sh) |
| `Prepare-Extension.ps1` | PowerShell implementation (called by .sh) |

## Library

Shared utility modules used across scripts.

| Script                     | Purpose                              |
|----------------------------|--------------------------------------|
| `Get-VerifiedDownload.sh`  | Download files with SHA verification |
| `Get-VerifiedDownload.ps1` | PowerShell implementation            |

## Linting Scripts

The `linting/` directory contains scripts for validating code quality and documentation:

* **PSScriptAnalyzer**: Static analysis for PowerShell files
* **Markdown Frontmatter**: Validate YAML frontmatter in markdown files
* **Link Language Check**: Detect en-us language paths in URLs
* **Markdown Link Check**: Validate markdown links
* **Shared Module**: Common helper functions for GitHub Actions integration

See [linting/README.md](linting/README.md) for detailed documentation.

## Security Scripts

The `security/` directory contains scripts for security scanning and dependency management:

* **Dependency Pinning**: Validate SHA pinning compliance
* **SHA Staleness**: Check for outdated SHA pins
* **SHA Updates**: Automate updating GitHub Actions SHA pins

## Tests

Pester test organization matching the scripts structure.

| Directory    | Tests For                     |
|--------------|-------------------------------|
| `dev-tools/` | PR reference generation tests |
| `extension/` | Extension packaging tests     |
| `lib/`       | Library utility tests         |
| `linting/`   | Linting script tests          |
| `security/`  | Security validation tests     |

Run all tests:

```bash
npm run test
```

## Usage

All scripts are designed to run both locally and in GitHub Actions workflows. They support common parameters like `-Verbose` and `-Debug` for troubleshooting.

**Local Testing**:

```bash
# Test PSScriptAnalyzer on changed files
bash ./scripts/linting/Invoke-PSScriptAnalyzer.sh --changed-files-only --verbose

# Validate markdown frontmatter
bash ./scripts/linting/Validate-MarkdownFrontmatter.sh -Verbose

# Check for language paths in URLs
bash ./scripts/linting/Invoke-LinkLanguageCheck.sh --verbose
```

**GitHub Actions Integration**:

All scripts automatically detect GitHub Actions environment and provide appropriate output formatting (annotations, summaries, artifacts).

## Contributing

When adding new scripts:

1. Follow PowerShell best practices (PSScriptAnalyzer compliant) in the implementation
2. Support `-Verbose` and `-Debug` parameters
3. Add GitHub Actions integration using `LintingHelpers` module functions
4. Include inline help with `.SYNOPSIS`, `.DESCRIPTION`, `.PARAMETER`, and `.EXAMPLE`
5. Document in relevant README files
6. Test locally before creating PR

## Related Documentation

* [Linting Scripts Documentation](linting/README.md)
* [GitHub Workflows Documentation](../.github/workflows/README.md)
* [Contributing Guidelines](../CONTRIBUTING.md)

---

🤖 Crafted with precision by ✨Copilot following brilliant human instruction, then carefully refined by our team of discerning human reviewers.
