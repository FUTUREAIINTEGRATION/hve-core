#!/bin/bash
# Copyright (c) Microsoft Corporation.
# SPDX-License-Identifier: MIT

# ci_helpers.sh
#
# Purpose: Shared CI platform detection and output utilities for hve-core scripts (Bash).
# Author: HVE Core Team

# Detects the current CI platform.
# Returns: 'github', 'azdo', or 'local'
get_ci_platform() {
    if [[ "${GITHUB_ACTIONS}" == "true" ]]; then
        echo "github"
    elif [[ "${TF_BUILD}" == "True" || "${AZURE_PIPELINES}" == "True" ]]; then
        echo "azdo"
    else
        echo "local"
    fi
}

# Escapes a string for safe use in GitHub Actions workflow commands.
convert_to_github_actions_escaped() {
    local value="$1"
    local for_property="$2"

    if [[ -z "$value" ]]; then
        return
    fi

    # Order matters: escape % first to avoid double-encoding
    local escaped="${value//%/25}"
    escaped="${escaped//$''/%0D}"
    escaped="${escaped//$'
'/%0A}"
    # Escape :: patterns
    escaped="${escaped//::/%3A%3A}"

    if [[ "$for_property" == "true" ]]; then
        escaped="${escaped//:/%3A}"
        escaped="${escaped//,/%2C}"
    fi

    echo "$escaped"
}

# Escapes a string for safe use in Azure DevOps logging commands.
convert_to_azure_devops_escaped() {
    local value="$1"
    local for_property="$2"

    if [[ -z "$value" ]]; then
        return
    fi

    # Order matters: escape % first to avoid double-encoding
    local escaped="${value//%/25}"
    escaped="${escaped//$''/%AZP0D}"
    escaped="${escaped//$'
'/%AZP0A}"
    # Escape brackets
    escaped="${escaped//[/25B}"
    escaped="${escaped//]/25D}"

    if [[ "$for_property" == "true" ]]; then
        escaped="${escaped//;/%AZP3B}"
    fi

    echo "$escaped"
}

# Writes a CI annotation (warning, error, notice).
write_ci_annotation() {
    local message="$1"
    local level="${2:-Warning}"
    local file="$3"
    local line="$4"
    local column="$5"

    local platform
    platform=$(get_ci_platform)

    case "$platform" in
        github)
            local level_lower
            level_lower=$(echo "$level" | tr '[:upper:]' '[:lower:]')
            local annotation="::$level_lower"
            local params=()

            if [[ -n "$file" ]]; then
                # Normalize path (bash mostly uses forward slashes anyway)
                local escaped_file
                escaped_file=$(convert_to_github_actions_escaped "$file" "true")
                params+=("file=$escaped_file")
            fi
            if [[ -n "$line" && "$line" -gt 0 ]]; then
                params+=("line=$line")
            fi
            if [[ -n "$column" && "$column" -gt 0 ]]; then
                params+=("col=$column")
            fi

            if [[ ${#params[@]} -gt 0 ]]; then
                local joined_params
                IFS=, eval 'joined_params="${params[*]}"'
                annotation+=" $joined_params"
            fi

            local escaped_message
            escaped_message=$(convert_to_github_actions_escaped "$message" "false")
            echo "${annotation}::${escaped_message}"
            ;;
        azdo)
            local ado_type
            case "$level" in
                Warning) ado_type="warning" ;; 
                Error)   ado_type="error" ;;   
                Notice)  ado_type="info" ;;    
                *)       ado_type="warning" ;; 
            esac

            local annotation="##vso[task.logissue type=$ado_type"
            if [[ -n "$file" ]]; then
                local escaped_file
                escaped_file=$(convert_to_azure_devops_escaped "$file" "true")
                annotation+=";sourcepath=$escaped_file"
            fi
            if [[ -n "$line" && "$line" -gt 0 ]]; then
                annotation+=";linenumber=$line"
            fi
            if [[ -n "$column" && "$column" -gt 0 ]]; then
                annotation+=";columnnumber=$column"
            fi

            local escaped_message
            escaped_message=$(convert_to_azure_devops_escaped "$message" "false")
            echo "${annotation}]${escaped_message}"
            ;;
        local)
            local prefix
            case "$level" in
                Warning) prefix="WARNING" ;; 
                Error)   prefix="ERROR" ;;   
                Notice)  prefix="NOTICE" ;;  
                *)       prefix="WARNING" ;; 
            esac
            local location=""
            if [[ -n "$file" ]]; then
                location=" [$file"
                if [[ -n "$line" ]]; then
                    location+=":$line"
                fi
                location+="]"
            fi
            # Use standard error for local logs
            echo "$prefix$location $message" >&2
            ;; 
    esac
}

# Sets a CI output variable.
set_ci_output() {
    local name="$1"
    local value="$2"
    local is_output="$3"

    local platform
    platform=$(get_ci_platform)

    case "$platform" in
        github) 
            if [[ -n "$GITHUB_OUTPUT" ]]; then
                local escaped_name
                escaped_name=$(convert_to_github_actions_escaped "$name" "false")
                local escaped_value
                escaped_value=$(convert_to_github_actions_escaped "$value" "false")
                echo "$escaped_name=$escaped_value" >> "$GITHUB_OUTPUT"
            else
                 echo "GITHUB_OUTPUT not set, would set: $name=$value" >&2
            fi
            ;; 
        azdo)
            local output_flag=""
            if [[ "$is_output" == "true" ]]; then
                output_flag=";isOutput=true"
            fi
            local escaped_name
            escaped_name=$(convert_to_azure_devops_escaped "$name" "true")
            local escaped_value
            escaped_value=$(convert_to_azure_devops_escaped "$value" "false")
            echo "##vso[task.setvariable variable=$escaped_name$output_flag]$escaped_value"
            ;; 
        local) 
             echo "CI Output: $name=$value" >&2
            ;; 
    esac
}
