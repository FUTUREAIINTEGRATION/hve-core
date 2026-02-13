#!/bin/bash
# Copyright (c) Microsoft Corporation.
# SPDX-License-Identifier: MIT

# Updates GitHub Actions workflows to use SHA-pinned action references for supply chain security.
# This script scans GitHub Actions workflows and replaces mutable tag references with immutable SHA commits.

set -e

# Source CI helpers
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "$SCRIPT_DIR/../lib/ci_helpers.sh" ]]; then
    source "$SCRIPT_DIR/../lib/ci_helpers.sh"
else
    echo "Error: Could not find ci_helpers.sh at $SCRIPT_DIR/../lib/ci_helpers.sh" >&2
    exit 1
fi

WORKFLOW_PATH=".github/workflows"
OUTPUT_REPORT=false
OUTPUT_FORMAT="console"
UPDATE_STALE=false
SKIP_MAIN="${HVE_SKIP_MAIN:-0}"

# Common GitHub Actions and their current SHA references
declare -A ACTION_SHA_MAP=(
    ["actions/checkout@v4"]="actions/checkout@692973e3d937129bcbf40652eb9f2f61becf3332" # v4.1.7
    ["actions/checkout@v3"]="actions/checkout@f43a0e5ff2bd294095638e18286ca9a3d1956744" # v3.6.0
    ["actions/setup-node@v4"]="actions/setup-node@1e60f620b9541d16bece96c5465dc8ee9832be0b" # v4.0.3
    ["actions/setup-node@v3"]="actions/setup-node@5e21ff4d9bc06a74674ebf3f11c5d9bb6f561e3b" # v3.8.2
    ["actions/setup-python@v5"]="actions/setup-python@39cd14951b08e74b54015e9e001cdefcf80e669f" # v5.1.1
    ["actions/setup-python@v4"]="actions/setup-python@65d7f2d534ac1bc67fcd62888c5f4f3d2cb2b236" # v4.8.0
    ["actions/setup-dotnet@v4"]="actions/setup-dotnet@6bd8b7f7774af54e05809fcc5431931b3eb1ddee" # v4.0.1
    ["actions/setup-dotnet@v3"]="actions/setup-dotnet@4d6c8fcf3c8f7a60068d26b594648e99df24cee3" # v3.2.0
    ["actions/cache@v4"]="actions/cache@0c45773b623bea8c8e75f6c82b208c3cf94ea4f9" # v4.0.2
    ["actions/cache@v3"]="actions/cache@88522ab9f39a2ea568f7027eddc7d8d8bc9d59c8" # v3.3.1
    ["actions/upload-artifact@v4"]="actions/upload-artifact@65462800fd760344b1a7b4382951275a0abb4808" # v4.3.6
    ["actions/upload-artifact@v3"]="actions/upload-artifact@5d5d22a31266ced268874388b861e4b58bb5c2f3" # v3.1.3
    ["actions/download-artifact@v7"]="actions/download-artifact@37930b1c2abaa49bbe596cd826c3c89aef350131" # v7.0.0
    ["actions/download-artifact@v4"]="actions/download-artifact@fa0a91b85d4f404e444e00e005971372dc801d16" # v4.1.8
    ["actions/download-artifact@v3"]="actions/download-artifact@9bc31d5ccc31df68ecc42ccf4149144866c47d8a" # v3.0.2
    ["actions/attest-build-provenance@v2"]="actions/attest-build-provenance@c074443f1aee8d4aeeae555aebba3282517141b2" # v2.2.3
    ["github/super-linter@v6"]="github/super-linter@4ac6c1e9bce95c4e5e456c8c2c6b468998248097" # v6.8.0
    ["github/super-linter@v5"]="github/super-linter@45fc0d88288beee4701c62761281edfee85655d7" # v5.7.2
    ["hashicorp/setup-terraform@v3"]="hashicorp/setup-terraform@651471c36a6092792c552e8b1bef71e592b462d8" # v3.1.1
    ["hashicorp/setup-terraform@v2"]="hashicorp/setup-terraform@633666f66e0061ca3b725c73b2ec20cd13a8fdd1" # v2.0.3
    ["azure/login@v2"]="azure/login@6c251865b4e6290e7b78be643ea2d005bc51f69a" # v2.1.1
    ["azure/login@v1"]="azure/login@92a5484dfaf04ca78a94597f4f19fea633851fa2" # v1.6.1
    ["azure/CLI@v2"]="azure/CLI@965c8d7571d2231a54e321ddd07f7b10317f34d9" # v2.0.0
    ["azure/CLI@v1"]="azure/CLI@4db43908b9df2e7ac93d6dcbdb02c7e9a4429c2a" # v1.0.9
    ["docker/setup-buildx-action@v3"]="docker/setup-buildx-action@4fd812986e6c8c2a69e18311145f9371337f27d4" # v3.4.0
    ["docker/setup-buildx-action@v2"]="docker/setup-buildx-action@885d1462b80bc1c1c7f0b00334ad271f09369c55" # v2.10.0
    ["docker/build-push-action@v6"]="docker/build-push-action@5176d81f87c23d6fc96624dfdbcd9f3830bbe445" # v6.6.1
    ["docker/build-push-action@v5"]="docker/build-push-action@2cdde995de11925a030ce8070c3d77a52ffcf1c0" # v5.4.0
    ["docker/login-action@v3"]="docker/login-action@9780b0c442fbb1117ed29e0efdff1e18412f7567" # v3.3.0
    ["docker/login-action@v2"]="docker/login-action@465a07811f14bebb1938fbed4728c6a1ff8901fc" # v2.2.0
    ["peaceiris/actions-gh-pages@v4"]="peaceiris/actions-gh-pages@4f9cc6602d3f66b9c108549d475ec49e8ef4d45e" # v4.0.0
    ["peaceiris/actions-gh-pages@v3"]="peaceiris/actions-gh-pages@373f7f263a76c20808c831209c920827a82a2847" # v3.9.3
    ["coverallsapp/github-action@v2"]="coverallsapp/github-action@643bc377ffa44ace6a3b31e8fd2cbb982c5f04f3" # v2.3.0
    ["codecov/codecov-action@v4"]="codecov/codecov-action@e28ff129e5465c2c0dcc6f003fc735cb6ae0c673" # v4.5.0
    ["codecov/codecov-action@v3"]="codecov/codecov-action@eaaf4bedf32dbdc6b720b63067d99c4d77d6047d" # v3.1.4
    ["microsoft/setup-msbuild@v2"]="microsoft/setup-msbuild@6fb02220983dee41ce7ae257b6f4d8f9bf5ed4ce" # v2.0.0
    ["microsoft/setup-msbuild@v1"]="microsoft/setup-msbuild@ab534842b4bdf384b8aaf93765dc6f721d9f5fab" # v1.3.1
    ["dorny/paths-filter@v3"]="dorny/paths-filter@de90cc6fb38fc0963ad72b210f1f284cd68cea36" # v3.0.2
    ["dorny/paths-filter@v2"]="dorny/paths-filter@4512585405083f25c027a35db413c2b3b9006d50" # v2.11.1
    ["actions/github-script@v7"]="actions/github-script@60a0d83039c74a4aee543508d2ffcb1c3799cdea" # v7.0.1
    ["actions/dependency-review-action@v3"]="actions/dependency-review-action@72eb03d02c7872a771aacd928f3123ac62ad6d3a" # v3.1.0
    ["actions/dependency-review-action@v4"]="actions/dependency-review-action@5a2ce3f5b92ee19cbb1541a4984c76d921601d7c" # v4.3.4
    ["github/codeql-action/init@v3"]="github/codeql-action/init@294a9d92911152fe08befb9ec03e240add280cb3" # v3.26.8
    ["github/codeql-action/autobuild@v3"]="github/codeql-action/autobuild@294a9d92911152fe08befb9ec03e240add280cb3" # v3.26.8
    ["github/codeql-action/analyze@v3"]="github/codeql-action/analyze@294a9d92911152fe08befb9ec03e240add280cb3" # v3.26.8
    ["github/codeql-action/upload-sarif@v3"]="github/codeql-action/upload-sarif@294a9d92911152fe08befb9ec03e240add280cb3" # v3.26.8
    ["oxsecurity/megalinter@v8"]="oxsecurity/megalinter@c217fe8f7bc9207062a084e989bd97efd56e7b9a" # v8.0.0
    ["actions/deploy-pages@v4"]="actions/deploy-pages@d6db90164ac5ed86f2b6aed7e0febac5b3c0c03e" # v4.0.5
    ["actions/upload-pages-artifact@v3"]="actions/upload-pages-artifact@56afc609e74202658d3ffba0e8f6dda462b719fa" # v3.0.1
    ["actions/configure-pages@v4"]="actions/configure-pages@983d7736d9b0ae728b81ab479565c72886d7745b" # v4.0.0
    ["azure/powershell@v1"]="azure/powershell@1c589a2e445c71fe2cea92c69f7b80b572760c3b" # v1.5.0
    ["azure/get-keyvault-secrets@v1"]="azure/get-keyvault-secrets@b5c723b9ac7870c022b8c35befe620b7009b336f" # v1.2.0
)

usage() {
    echo "Usage: $0 [--workflow-path <path>] [--output-report] [--output-format <format>] [--update-stale]"
    exit 1
}

while [[ "$#" -gt 0 ]]; do
    case $1 in
        --workflow-path) WORKFLOW_PATH="$2"; shift ;; 
        --output-report) OUTPUT_REPORT=true ;; 
        --output-format) OUTPUT_FORMAT="$2"; shift ;; 
        --update-stale) UPDATE_STALE=true ;; 
        -h|--help) usage ;; 
        *) echo "Unknown parameter passed: $1"; usage ;; 
    esac
    shift
done

write_security_log() {
    local message="$1"
    local level="${2:-Info}"
    local timestamp
    timestamp=$(date "+%Y-%m-%d %H:%M:%S")
    echo "[$timestamp] [$level] $message"
}

invoke_github_api_with_retry() {
    local url="$1"
    local method="$2"
    local token="$3"
    local max_retries=3
    local delay=5

    for ((i=0; i<max_retries; i++)); do
        local response
        local http_code
        
        response=$(curl -s -w "\n%{http_code}" -X "$method" \
            -H "Accept: application/vnd.github+json" \
            -H "User-Agent: hve-core-sha-pinning-updater" \
            ${token:+-H "Authorization: Bearer $token"} \
            "$url")
        
        http_code=$(echo "$response" | tail -n1)
        body=$(echo "$response" | head -n -1)

        if [[ "$http_code" == "200" || "$http_code" == "201" ]]; then
            echo "$body"
            return 0
        elif [[ "$http_code" == "403" || "$http_code" == "429" ]]; then
            write_security_log "Rate limited (HTTP $http_code). Retrying in $delay seconds..." "Warning" >&2
            sleep $delay
            delay=$((delay * 2))
        elif [[ "$http_code" == "404" ]]; then
             write_security_log "Resource not found (HTTP 404): $url" "Warning" >&2
             return 1
        else
            write_security_log "API request failed with HTTP $http_code: $body" "Error" >&2
            return 1
        fi
    done
    return 1
}

get_latest_commit_sha() {
    local owner="$1"
    local repo="$2"
    local branch="$3"
    
    local token="$GITHUB_TOKEN"
    local api_url="https://api.github.com/repos/$owner/$repo"
    
    if [[ -z "$branch" ]]; then
        local repo_info
        repo_info=$(invoke_github_api_with_retry "$api_url" "GET" "$token")
        if [[ -n "$repo_info" ]]; then
            branch=$(echo "$repo_info" | jq -r .default_branch)
        fi
    fi
    
    if [[ -n "$branch" ]]; then
        local commit_info
        commit_info=$(invoke_github_api_with_retry "$api_url/commits/$branch" "GET" "$token")
        if [[ -n "$commit_info" ]]; then
            echo "$commit_info" | jq -r .sha
        fi
    fi
}

get_sha_for_action() {
    local action_ref="$1"
    
    # Check if already SHA-pinned
    if [[ "$action_ref" =~ @[a-fA-F0-9]{40}$ ]]; then
        if [[ "$UPDATE_STALE" == "true" ]]; then
            # Parsing logic for owner/repo@sha would go here
             if [[ "$action_ref" =~ ^([^@]+)@([a-fA-F0-9]{40})$ ]]; then
                local action_path="${BASH_REMATCH[1]}"
                local current_sha="${BASH_REMATCH[2]}"
                
                IFS='/' read -r -a parts <<< "$action_path"
                if [[ ${#parts[@]} -ge 2 ]]; then
                    local owner="${parts[0]}"
                    local repo="${parts[1]}"
                    
                    local latest_sha
                    latest_sha=$(get_latest_commit_sha "$owner" "$repo")
                    
                    if [[ -n "$latest_sha" && "$latest_sha" != "null" && "$latest_sha" != "$current_sha" ]]; then
                        write_security_log "Update available: $action_path ($current_sha -> $latest_sha)" "Success" >&2
                        echo "$action_path@$latest_sha"
                        return
                    fi
                fi
            fi
        fi
        echo "$action_ref"
        return
    fi
    
    # Check map
    if [[ -n "${ACTION_SHA_MAP[$action_ref]}" ]]; then
        local pinned_ref="${ACTION_SHA_MAP[$action_ref]}"
        
        if [[ "$UPDATE_STALE" == "true" ]]; then
             if [[ "$pinned_ref" =~ ^([^@]+)@([a-fA-F0-9]{40})$ ]]; then
                local action_path="${BASH_REMATCH[1]}"
                local current_sha="${BASH_REMATCH[2]}"
                 IFS='/' read -r -a parts <<< "$action_path"
                 if [[ ${#parts[@]} -ge 2 ]]; then
                    local owner="${parts[0]}"
                    local repo="${parts[1]}"
                     local latest_sha
                    latest_sha=$(get_latest_commit_sha "$owner" "$repo")
                     if [[ -n "$latest_sha" && "$latest_sha" != "null" && "$latest_sha" != "$current_sha" ]]; then
                        write_security_log "Update available for map: $action_ref ($current_sha -> $latest_sha)" "Success" >&2
                        echo "$action_path@$latest_sha"
                        return
                    fi
                 fi
            fi
        fi

        echo "$pinned_ref"
        return
    fi
    
    echo ""
}

update_workflow_file() {
    local file_path="$1"
    local content
    content=$(cat "$file_path")
    local new_content="$content"
    local modified=false

    # Find uses: directives
    # Using simple grep/sed for now, assuming standard formatting
    # A more robust solution would parse YAML, but we want to preserve comments/formatting
    
    # Extract unique action references
    local refs
    refs=$(echo "$content" | grep -oE 'uses:\s*[^[:space:]]+' | sed 's/uses:\s*//' | sort -u)
    
    for ref in $refs; do
        # Skip local actions
        if [[ "$ref" == ./* ]]; then continue; fi
        
        local pinned_ref
        pinned_ref=$(get_sha_for_action "$ref")
        
        if [[ -n "$pinned_ref" && "$pinned_ref" != "$ref" ]]; then
            write_security_log "Pinning $ref -> $pinned_ref in $file_path" "Success"
            # Escape for sed
            local escaped_ref="${ref//
ltk

main() {
    if [[ "$SKIP_MAIN" == "1" ]]; then
        exit 0
    fi

    write_security_log "Starting GitHub Actions SHA pinning process..."
    
    if [[ ! -d "$WORKFLOW_PATH" ]]; then
        write_security_log "Workflow path not found: $WORKFLOW_PATH" "Error"
        exit 1
    fi
    
    local count=0
    local changed=0
    
    # Find YAML files
    while IFS= read -r file; do
        if update_workflow_file "$file"; then
            ((changed++))
        fi
        ((count++))
    done < <(find "$WORKFLOW_PATH" -name "*.yml" -o -name "*.yaml")
    
    write_security_log "Processed $count workflows, changed $changed"
}

main
