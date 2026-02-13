#!/bin/bash
# Copyright (c) Microsoft Corporation.
# SPDX-License-Identifier: MIT

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
CONFIG_PATH="$SCRIPT_DIR/pester.config.ps1"

if ! command -v pwsh >/dev/null 2>&1; then
  echo "Error: PowerShell (pwsh) is not installed or not on PATH." >&2
  exit 127
fi

cd "$REPO_ROOT"
exec pwsh -NoProfile -Command "Invoke-Pester -Configuration (& '$CONFIG_PATH')"
