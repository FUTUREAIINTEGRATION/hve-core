#!/bin/bash
# Copyright (c) Microsoft Corporation.
# SPDX-License-Identifier: MIT

# Validates YAML files using actionlint for GitHub Actions workflows.

set -e

# Source CI helpers
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "$SCRIPT_DIR/../../lib/ci_helpers.sh" ]]; then
    source "$SCRIPT_DIR/../../lib/ci_helpers.sh"
fi

CHANGED_FILES_ONLY=false
BASE_BRANCH="origin/main"
OUTPUT_PATH="logs/yaml-lint-results.json"

usage() {
    echo "Usage: $0 [--changed-files-only] [--base-branch <branch>] [--output-path <path>]"
    exit 1
}

while [[ "$#" -gt 0 ]]; do
    case $1 in
        --changed-files-only) CHANGED_FILES_ONLY=true ;;
        --base-branch) BASE_BRANCH="$2"; shift ;;
        --output-path) OUTPUT_PATH="$2"; shift ;;
        -h|--help) usage ;;
        *) echo "Unknown option: $1"; usage ;;
    esac
    shift
done

if ! command -v actionlint &> /dev/null; then
    echo "Error: actionlint is not installed." >&2
    exit 1
fi

WORKFLOW_PATH=".github/workflows"
FILES_TO_ANALYZE=()

if [[ "$CHANGED_FILES_ONLY" == "true" ]]; then
    echo "Detecting changed workflow files..."
    while IFS= read -r file; do
        if [[ "$file" == "$WORKFLOW_PATH"/*.yml || "$file" == "$WORKFLOW_PATH"/*.yaml ]]; then
            FILES_TO_ANALYZE+=("$file")
        fi
    done < <(git diff --name-only "$(git merge-base HEAD "$BASE_BRANCH")" HEAD)
else
    echo "Analyzing all workflow files..."
    while IFS= read -r file; do
        FILES_TO_ANALYZE+=("$file")
    done < <(find "$WORKFLOW_PATH" -name "*.yml" -o -name "*.yaml")
fi

if [[ ${#FILES_TO_ANALYZE[@]} -eq 0 ]]; then
    echo "No workflow files to analyze."
    exit 0
fi

echo "Analyzing ${#FILES_TO_ANALYZE[@]} workflow files..."

# Run actionlint
# actionlint supports -format '{{json .}}'
# We capture output to file
mkdir -p "$(dirname "$OUTPUT_PATH")"

# We can pass multiple files to actionlint
# If args too long, might need loop, but usually fine
if ! actionlint -format '{{json .}}' "${FILES_TO_ANALYZE[@]}" > "$OUTPUT_PATH"; then
    echo "YAML Lint failed. Issues found."
    
    # Parse JSON (requires jq)
    if command -v jq &> /dev/null; then
        jq -c '.[]' "$OUTPUT_PATH" | while read -r issue; do
            msg=$(echo "$issue" | jq -r .message)
            file=$(echo "$issue" | jq -r .filepath)
            line=$(echo "$issue" | jq -r .line)
            col=$(echo "$issue" | jq -r .column)
            
            echo "  ❌ $file:$line:$col: $msg"
            if command -v write_ci_annotation &> /dev/null; then
                write_ci_annotation "$msg" "Error" "$file" "$line" "$col"
            fi
        done
    else
        cat "$OUTPUT_PATH"
    fi
    
    exit 1
else
    echo "YAML Lint passed."
    exit 0
fi
