#!/bin/bash
# Copyright (c) Microsoft Corporation.
# SPDX-License-Identifier: MIT

# Repository-aware wrapper for markdown-link-check.

set -e

# Source CI helpers
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "$SCRIPT_DIR/../../lib/ci_helpers.sh" ]]; then
    source "$SCRIPT_DIR/../../lib/ci_helpers.sh"
else
    # Fallback/Error
    echo "Error: ci_helpers.sh not found." >&2
fi

CONFIG_PATH="$SCRIPT_DIR/markdown-link-check.config.json"
QUIET=false
PATHS=()

usage() {
    echo "Usage: $0 [--config <path>] [--quiet] [paths...]"
    exit 1
}

while [[ "$#" -gt 0 ]]; do
    case $1 in
        --config) CONFIG_PATH="$2"; shift ;;
        --quiet) QUIET=true ;; 
        -h|--help) usage ;; 
        -*) echo "Unknown option: $1"; usage ;; 
        *) PATHS+=("$1") ;; 
    esac
    shift
done

if [[ ${#PATHS[@]} -eq 0 ]]; then
    PATHS=("." ".github" ".devcontainer")
fi

# Find markdown-link-check executable
REPO_ROOT=$(git rev-parse --show-toplevel)
MLC_BIN="$REPO_ROOT/node_modules/.bin/markdown-link-check"

if [[ ! -x "$MLC_BIN" ]]; then
    echo "Error: markdown-link-check is not installed or not executable at $MLC_BIN" >&2
    echo "Run 'npm install --save-dev markdown-link-check' first." >&2
    exit 1
fi

ARGS=("-c" "$CONFIG_PATH")
if [[ "$QUIET" == "true" ]]; then
    ARGS+=("-q")
fi

FAILED_FILES=()
TOTAL_FILES=0

# Find markdown files
MD_FILES=()

for path in "${PATHS[@]}"; do
    if [[ -f "$path" ]]; then
        MD_FILES+=("$path")
    elif [[ -d "$path" ]]; then
        # Find git-tracked markdown files
        while IFS= read -r file; do
             # Check ignore list manually if needed, or rely on git ls-files
             # We want to check ignored files? PS script says "Only checks files that are tracked by git"
             # So use git ls-files
             MD_FILES+=("$REPO_ROOT/$file")
        done < <(git ls-files "$path" | grep '\.md$')
    fi
done

# Deduplicate
IFS=" " read -r -a UNIQUE_MD_FILES <<< "$(echo "${MD_FILES[@]}" | tr ' ' '\n' | sort -u | tr '\n' ' ')"

TOTAL_FILES=${#UNIQUE_MD_FILES[@]}

if [[ $TOTAL_FILES -eq 0 ]]; then
    echo "No markdown files found to check."
    exit 0
fi

echo "Checking $TOTAL_FILES markdown files..."

for file in "${UNIQUE_MD_FILES[@]}"; do
    relative_path=$(realpath --relative-to="$REPO_ROOT" "$file")
    echo "Checking $relative_path"
    
    if ! "$MLC_BIN" "${ARGS[@]}" "$file"; then
        echo "Failed: $relative_path"
        FAILED_FILES+=("$relative_path")
        write_ci_annotation "Markdown Link Check failed for $relative_path" "Error" "$relative_path"
    fi
done

if [[ ${#FAILED_FILES[@]} -gt 0 ]]; then
    echo "Markdown Link Check failed for ${#FAILED_FILES[@]} files."
    exit 1
else
    echo "Markdown Link Check passed."
    exit 0
fi
