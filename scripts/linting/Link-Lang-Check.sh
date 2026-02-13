#!/bin/bash
# Copyright (c) Microsoft Corporation.
# SPDX-License-Identifier: MIT

# Language Path Link Checker and Fixer
# Finds and optionally fixes URLs in git-tracked text files that contain 'en-us'.

set -e

# Source CI helpers
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "$SCRIPT_DIR/../../lib/ci_helpers.sh" ]]; then
    source "$SCRIPT_DIR/../../lib/ci_helpers.sh"
fi

FIX=false
EXCLUDE_PATHS=()

usage() {
    echo "Usage: $0 [--fix] [--exclude <path>...]"
    exit 1
}

while [[ "$#" -gt 0 ]]; do
    case $1 in
        --fix) FIX=true ;;
        --exclude) EXCLUDE_PATHS+=("$2"); shift ;;
        -h|--help) usage ;;
        *) echo "Unknown option: $1"; usage ;;
    esac
    shift
done

# Find files with en-us/
# using git grep to find text files with 'en-us/'
# -I ignores binary files
# -l lists filenames
FILES=$(git grep -I -l 'en-us/')

if [[ -z "$FILES" ]]; then
    echo "No URLs containing 'en-us/' were found."
    exit 0
fi

FOUND_COUNT=0
FILES_MODIFIED=0

IFS=$'\n'
for file in $FILES; do
    # Check exclusions
    skip=false
    for exclude in "${EXCLUDE_PATHS[@]}"; do
        if [[ "$file" == $exclude* ]]; then # Simple prefix match, globbing in bash is harder without eval
             # Try glob match
             if [[ "$file" == $exclude ]]; then 
                skip=true
                break
             fi
        fi
    done
    if [[ "$skip" == "true" ]]; then continue; fi
    
    # Find specific lines for reporting
    lines=$(grep -n 'en-us/' "$file")
    
    if [[ -n "$lines" ]]; then
        ((FOUND_COUNT++))
        if [[ "$FIX" == "true" ]]; then
            echo "Fixing $file..."
            # Replace 'en-us/' with empty string in URLs
            # Warning: This regex is simple.
            # Use perl for better regex: s|(https?://[^
<>"']+?)en-us/|$1|g
            if perl -i -pe 's|(https?://[^
<>"'"'"']+?)en-us/|$1|g' "$file"; then
                 ((FILES_MODIFIED++))
            fi
        else
            echo "Found in $file:"
            echo "$lines"
            # Report via CI annotation
             if command -v write_ci_annotation &> /dev/null; then
                # parse line number
                while IFS= read -r line; do
                     ln=$(echo "$line" | cut -d: -f1)
                     content=$(echo "$line" | cut -d: -f2-)
                     write_ci_annotation "URL contains language path: $content" "Warning" "$file" "$ln"
                done <<< "$lines"
             fi
        fi
    fi
done

if [[ "$FIX" == "true" ]]; then
    echo "Fixed links in $FILES_MODIFIED files."
    exit 0
else
    if [[ $FOUND_COUNT -gt 0 ]]; then
        echo "Found $FOUND_COUNT files with 'en-us/' links."
        echo "Run with --fix to remove them."
        exit 1
    else
        echo "No issues found."
        exit 0
    fi
fi
