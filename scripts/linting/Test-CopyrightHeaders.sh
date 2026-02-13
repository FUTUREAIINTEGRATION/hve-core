#!/bin/bash
# Copyright (c) Microsoft Corporation.
# SPDX-License-Identifier: MIT

# Validates copyright and SPDX license headers in source files.

set -e

# Source CI helpers
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "$SCRIPT_DIR/../../lib/ci_helpers.sh" ]]; then
    source "$SCRIPT_DIR/../../lib/ci_helpers.sh"
fi

REPO_ROOT=$(git rev-parse --show-toplevel)
SEARCH_PATH="$REPO_ROOT"
EXTENSIONS=("sh" "ps1" "psm1" "psd1")
FAIL_ON_MISSING=false
EXCLUDE_DIRS=("node_modules" ".git" "vendor" "logs")

usage() {
    echo "Usage: $0 [--path <path>] [--fail-on-missing]"
    exit 1
}

while [[ "$#" -gt 0 ]]; do
    case $1 in
        --path) SEARCH_PATH="$2"; shift ;;
        --fail-on-missing) FAIL_ON_MISSING=true ;;
        -h|--help) usage ;;
        *) echo "Unknown option: $1"; usage ;;
    esac
    shift
done

COPYRIGHT_REGEX="Copyright \(c\) Microsoft Corporation"
SPDX_REGEX="SPDX-License-Identifier: MIT"

# Find files
FILES=()
# Construct find command
FIND_CMD=("find" "$SEARCH_PATH" "-type" "f")

# Extensions
EXT_ARGS=()
for ext in "${EXTENSIONS[@]}"; do
    if [[ ${#EXT_ARGS[@]} -eq 0 ]]; then
        EXT_ARGS+=("-name" "*.$ext")
    else
        EXT_ARGS+=("-o" "-name" "*.$ext")
    fi
done

# Exclusions
PRUNE_ARGS=()
for dir in "${EXCLUDE_DIRS[@]}"; do
    PRUNE_ARGS+=("-name" "$dir" "-prune" "-o")
done

# Combine: find path ( prune ) -o ( ( name *.sh -o name *.ps1 ) -print )
# Note: array expansion in bash needs care
# Using while read loop for safety with filenames

MISSING_COUNT=0

while IFS= read -r file; do
    # check first 15 lines
    head_content=$(head -n 15 "$file")
    
    has_copyright=false
    has_spdx=false
    
    if echo "$head_content" | grep -q "$COPYRIGHT_REGEX"; then
        has_copyright=true
    fi
    
    if echo "$head_content" | grep -q "$SPDX_REGEX"; then
        has_spdx=true
    fi
    
    if [[ "$has_copyright" == "true" && "$has_spdx" == "true" ]]; then
        # Valid
        # echo "OK: $file"
        :
    else
        echo "Missing headers: $file"
        missing=""
        if [[ "$has_copyright" == "false" ]]; then missing+="Copyright "; fi
        if [[ "$has_spdx" == "false" ]]; then missing+="SPDX"; fi
        
        echo "  Missing: $missing"
        ((MISSING_COUNT++))
        
        # Write annotation if function exists
        if command -v write_ci_annotation &> /dev/null; then
            write_ci_annotation "Missing headers ($missing)" "Error" "$file"
        fi
    fi

done < <(find "$SEARCH_PATH" \( "${PRUNE_ARGS[@]}" \) -false -o \( \( "${EXT_ARGS[@]}" \) -print \))

if [[ $MISSING_COUNT -gt 0 ]]; then
    echo "Found $MISSING_COUNT files missing headers."
    if [[ "$FAIL_ON_MISSING" == "true" ]]; then
        exit 1
    fi
else
    echo "All files have valid headers."
fi
exit 0
