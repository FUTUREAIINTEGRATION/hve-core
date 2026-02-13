#!/bin/bash
# Copyright (c) Microsoft Corporation.
# SPDX-License-Identifier: MIT

# Wrapper for Invoke-PSScriptAnalyzer.ps1

set -e

if ! command -v pwsh &> /dev/null; then
    echo "Error: PowerShell (pwsh) is not installed." >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PS_SCRIPT="$SCRIPT_DIR/Invoke-PSScriptAnalyzer.ps1"

# Convert arguments
ARGS=()
while [[ "$#" -gt 0 ]]; do
    case $1 in
        --changed-files-only) ARGS+=("-ChangedFilesOnly") ;;
        --base-branch) ARGS+=("-BaseBranch" "$2"); shift ;;
        --config-path) ARGS+=("-ConfigPath" "$2"); shift ;;
        --output-path) ARGS+=("-OutputPath" "$2"); shift ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
    shift
done

pwsh -f "$PS_SCRIPT" "${ARGS[@]}"
