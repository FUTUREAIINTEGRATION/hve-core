#!/bin/bash
# Copyright (c) Microsoft Corporation.
# SPDX-License-Identifier: MIT

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PS_SCRIPT="$SCRIPT_DIR/Test-ActionVersionConsistency.ps1"

if ! command -v pwsh >/dev/null 2>&1; then
  echo "Error: PowerShell (pwsh) is not installed or not on PATH." >&2
  exit 127
fi

exec pwsh -NoProfile -File "$PS_SCRIPT" "$@"
