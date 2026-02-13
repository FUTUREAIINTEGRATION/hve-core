#!/bin/bash
# Copyright (c) Microsoft Corporation.
# SPDX-License-Identifier: MIT

# Generates the Copilot PR reference XML using git history and diff data.
# Creates .copilot-tracking/pr/pr-reference.xml relative to the repository root.

set -e

# Source CI helpers
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Resolve the path to ci_helpers.sh assuming strict structure
if [[ -f "$SCRIPT_DIR/../../lib/ci_helpers.sh" ]]; then
    source "$SCRIPT_DIR/../../lib/ci_helpers.sh"
else
    echo "Error: Could not find ci_helpers.sh at $SCRIPT_DIR/../../lib/ci_helpers.sh" >&2
    exit 1
fi

BASE_BRANCH="main"
EXCLUDE_MARKDOWN_DIFF=false

usage() {
    echo "Usage: $0 [--base-branch <branch>] [--exclude-markdown-diff]"
    exit 1
}

# Parse arguments
while [[ "$#" -gt 0 ]]; do
    case $1 in
        --base-branch) BASE_BRANCH="$2"; shift ;;
        --exclude-markdown-diff) EXCLUDE_MARKDOWN_DIFF=true ;; 
        -h|--help) usage ;; 
        *) echo "Unknown parameter passed: $1"; usage ;; 
    esac
    shift
done

test_git_availability() {
    if ! command -v git &> /dev/null; then
        echo "Git is required but was not found on PATH." >&2
        exit 1
    fi
}

get_repository_root() {
    local repo_root
    repo_root=$(git rev-parse --show-toplevel)
    if [[ -z "$repo_root" ]]; then
        echo "Unable to determine repository root." >&2
        exit 1
    fi
    echo "$repo_root"
}

new_pr_directory() {
    local repo_root="$1"
    local pr_directory="$repo_root/.copilot-tracking/pr"
    
    if [[ ! -d "$pr_directory" ]]; then
        mkdir -p "$pr_directory"
    fi
    echo "$pr_directory"
}

resolve_comparison_reference() {
    local base_branch="$1"
    local candidates=()
    
    # Add origin/branch and branch to candidates
    if [[ "$base_branch" != "origin/"* && "$base_branch" != "refs/"* ]]; then
        candidates+=("origin/$base_branch")
    fi
    candidates+=("$base_branch")

    for candidate in "${candidates[@]}"; do
        if git rev-parse --verify "$candidate" &> /dev/null; then
            echo "$candidate"
            return 0
        fi
    done

    echo "Branch '$base_branch' does not exist or is not accessible." >&2
    exit 1
}

get_short_commit_hash() {
    local ref="$1"
    local commit
    commit=$(git rev-parse --short "$ref")
    echo "$commit"
}

get_current_branch_or_ref() {
    local branch_output
    branch_output=$(git --no-pager branch --show-current 2>/dev/null || true)
    
    if [[ -n "$branch_output" ]]; then
        echo "$branch_output"
        return
    fi

    # Detached HEAD - fall back to short SHA
    local sha
    sha=$(git rev-parse --short HEAD 2>/dev/null || true)
    if [[ -n "$sha" ]]; then
        echo "detached@$sha"
        return
    fi

    echo "unknown"
}

get_commit_entry() {
    local comparison_ref="$1"
    
    git --no-pager log \
        --pretty=format:'<commit hash="%h" date="%cd"><message><subject><![CDATA[%s]]></subject><body><![CDATA[%b]]></body></message></commit>'
        --date=short \
        "${comparison_ref}..HEAD"
}

get_commit_count() {
    local comparison_ref="$1"
    local count
    count=$(git --no-pager rev-list --count "${comparison_ref}..HEAD")
    if [[ -z "$count" ]]; then
        echo "0"
    else
        echo "$count"
    fi
}

get_diff_output() {
    local comparison_ref="$1"
    local exclude_markdown="$2"
    
    local args=("--no-pager" "diff" "$comparison_ref")
    if [[ "$exclude_markdown" == "true" ]]; then
        args+=("--" ":!*.md")
    fi
    
    git "${args[@]}"
}

get_diff_summary() {
    local comparison_ref="$1"
    local exclude_markdown="$2"

    local args=("--no-pager" "diff" "--shortstat" "$comparison_ref")
    if [[ "$exclude_markdown" == "true" ]]; then
        args+=("--" ":!*.md")
    fi

    local summary
    summary=$(git "${args[@]}")
    
    if [[ -z "$summary" ]]; then
        echo "0 files changed"
    else
        echo "$summary"
    fi
}

get_line_impact() {
    local diff_summary="$1"
    local insertions=0
    local deletions=0
    
    if [[ "$diff_summary" =~ ([0-9]+)\ insertions ]]; then
        insertions="${BASH_REMATCH[1]}"
    fi
    
    if [[ "$diff_summary" =~ ([0-9]+)\ deletions ]]; then
        deletions="${BASH_REMATCH[1]}"
    fi
    
    echo $((insertions + deletions))
}

invoke_pr_reference_generation() {
    test_git_availability

    local repo_root
    repo_root=$(get_repository_root)
    
    local pr_directory
    pr_directory=$(new_pr_directory "$repo_root")
    local pr_reference_path="$pr_directory/pr-reference.xml"
    
    local diff_summary="0 files changed"
    local commit_count=0
    local comparison_ref=""
    local base_commit=""
    
    # Save current directory
    local push_dir
    push_dir=$(pwd)
    cd "$repo_root"

    # Main logic
    {
        local current_branch
        current_branch=$(get_current_branch_or_ref)
        
        comparison_ref=$(resolve_comparison_reference "$BASE_BRANCH")
        base_commit=$(get_short_commit_hash "$comparison_ref")
        
        local commit_entries
        commit_entries=$(get_commit_entry "$comparison_ref")
        
        commit_count=$(get_commit_count "$comparison_ref")
        
        local diff_output
        diff_output=$(get_diff_output "$comparison_ref" "$EXCLUDE_MARKDOWN_DIFF")
        
        diff_summary=$(get_diff_summary "$comparison_ref" "$EXCLUDE_MARKDOWN_DIFF")
        
        # Generate XML
        cat <<EOF > "$pr_reference_path"
<commit_history>
  <current_branch>
    $current_branch
  </current_branch>

  <base_branch>
    $BASE_BRANCH
  </base_branch>

  <commits>
$commit_entries
  </commits>

  <full_diff>
$diff_output
  </full_diff>
</commit_history>
EOF
    }
    
    # Restore directory
    cd "$push_dir"
    
    # Count lines in generated file
    local line_count
    line_count=$(wc -l < "$pr_reference_path")
    
    local line_impact
    line_impact=$(get_line_impact "$diff_summary")
    
    echo "Created $pr_reference_path"
    if [[ "$EXCLUDE_MARKDOWN_DIFF" == "true" ]]; then
        echo "Note: Markdown files were excluded from diff output"
    fi
    echo "Lines: $line_count"
    echo "Base branch: $comparison_ref (@ $base_commit)"
    echo "Commits compared: $commit_count"
    echo "Diff summary: $diff_summary"
    
    if [[ "$line_impact" -gt 1000 ]]; then
        echo "Large diff detected. Rebase onto the intended base branch or narrow your changes if this scope is unexpected."
    fi
    
    echo "$pr_reference_path"
}

# Main execution
# Capture errors for annotation
if ! invoke_pr_reference_generation; then
    write_ci_annotation "Generate PR Reference failed." "Error"
    exit 1
fi
