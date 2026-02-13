#!/bin/bash
# Copyright (c) Microsoft Corporation.
# SPDX-License-Identifier: MIT

# Securely downloads files from URLs and verifies their integrity using SHA256 checksums.

set -e

# Source CI helpers
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "$SCRIPT_DIR/ci_helpers.sh" ]]; then
    source "$SCRIPT_DIR/ci_helpers.sh"
else
    echo "Error: Could not find ci_helpers.sh at $SCRIPT_DIR/ci_helpers.sh" >&2
    exit 1
fi

URL=""
EXPECTED_SHA256=""
OUTPUT_PATH=""
EXTRACT=false
EXTRACT_PATH=""

usage() {
    echo "Usage: $0 --url <url> --expected-sha256 <hash> --output-path <path> [--extract] [--extract-path <path>]"
    exit 1
}

while [[ "$#" -gt 0 ]]; do
    case $1 in
        --url) URL="$2"; shift ;;
        --expected-sha256) EXPECTED_SHA256="$2"; shift ;;
        --output-path) OUTPUT_PATH="$2"; shift ;;
        --extract) EXTRACT=true ;;
        --extract-path) EXTRACT_PATH="$2"; shift ;;
        -h|--help) usage ;;
        *) echo "Unknown parameter: $1"; usage ;;
    esac
    shift
done

if [[ -z "$URL" || -z "$EXPECTED_SHA256" || -z "$OUTPUT_PATH" ]]; then
    echo "Error: Missing required arguments."
    usage
fi

compute_sha256() {
    local file="$1"
    if command -v sha256sum &> /dev/null; then
        sha256sum "$file" | awk '{print $1}'
    elif command -v shasum &> /dev/null; then
        shasum -a 256 "$file" | awk '{print $1}'
    else
        echo "Error: No SHA256 checksum tool found." >&2
        exit 1
    fi
}

verify_hash() {
    local file="$1"
    local expected="$2"
    local computed
    computed=$(compute_sha256 "$file")
    
    if [[ "${computed,,}" != "${expected,,}" ]]; then
        echo "Error: Checksum verification failed!"
        echo "Expected: $expected"
        echo "Actual:   $computed"
        return 1
    fi
    return 0
}

extract_archive() {
    local file="$1"
    local dest="$2"
    
    mkdir -p "$dest"
    
    case "$file" in
        *.zip)
            unzip -q -o "$file" -d "$dest"
            ;;
        *.tar.gz|*.tgz)
            tar -xzf "$file" -C "$dest"
            ;;
        *.tar)
            tar -xf "$file" -C "$dest"
            ;;
        *)
            echo "Error: Unsupported archive format for extraction: $file" >&2
            exit 1
            ;;
    esac
}

invoke_verified_download() {
    local target_dir
    target_dir=$(dirname "$OUTPUT_PATH")
    mkdir -p "$target_dir"

    # Check existing
    if [[ -f "$OUTPUT_PATH" ]]; then
        if verify_hash "$OUTPUT_PATH" "$EXPECTED_SHA256"; then
            echo "File already exists and hash matches: $OUTPUT_PATH"
            return 0
        fi
    fi

    # Download to temp
    local temp_file
    temp_file=$(mktemp)
    
    echo "Downloading: $URL"
    if ! curl -sL -o "$temp_file" "$URL"; then
        echo "Error: Download failed."
        rm -f "$temp_file"
        exit 1
    fi

    if ! verify_hash "$temp_file" "$EXPECTED_SHA256"; then
        rm -f "$temp_file"
        exit 1
    fi

    # Extract or Move
    if [[ "$EXTRACT" == "true" ]]; then
        local extract_dest
        extract_dest="${EXTRACT_PATH:-$target_dir}"
        echo "Extracting to $extract_dest"
        extract_archive "$temp_file" "$extract_dest"
        # We don't save the archive if extracting, unless implicit?
        # The PS script moves logic is slightly ambiguous if extracting.
        # PS script: if extract, expands from temp, temp deleted. targetpath not used for file save?
        # Actually PS script returns 'Path = targetPath', but if extracted, targetPath (which is file path) might not exist?
        # Wait, PS script: if $Extract, it expands $tempFile to $extractDir. It does NOT move $tempFile to $targetPath.
        # So $targetPath is effectively ignored for storage, but returned in result.
    else
        mv -f "$temp_file" "$OUTPUT_PATH"
    fi

    rm -f "$temp_file"
    echo "Download verified and complete"
}

# Main execution
if ! invoke_verified_download; then
    write_ci_annotation "Get Verified Download failed." "Error"
    exit 1
fi
