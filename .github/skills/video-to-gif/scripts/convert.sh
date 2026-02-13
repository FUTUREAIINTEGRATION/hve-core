#!/bin/bash
# Copyright (c) Microsoft Corporation.
# SPDX-License-Identifier: MIT

# Convert video files to optimized GIF animations using FFmpeg.

set -e

INPUT_PATH=""
OUTPUT_PATH=""
FPS=10
WIDTH=1280
DITHER="sierra2_4a"
TONEMAP="hable"
LOOP=0
START=""
DURATION=""
SKIP_PALETTE=false

usage() {
    echo "Usage: $0 --input-path <path> [--output-path <path>] [--fps <n>] [--width <n>] [--dither <algo>] [--tonemap <algo>] [--loop <n>] [--start <n>] [--duration <n>] [--skip-palette]"
    exit 1
}

while [[ "$#" -gt 0 ]]; do
    case $1 in
        --input-path) INPUT_PATH="$2"; shift ;;
        --output-path) OUTPUT_PATH="$2"; shift ;;
        --fps) FPS="$2"; shift ;;
        --width) WIDTH="$2"; shift ;;
        --dither) DITHER="$2"; shift ;;
        --tonemap) TONEMAP="$2"; shift ;;
        --loop) LOOP="$2"; shift ;;
        --start) START="$2"; shift ;;
        --duration) DURATION="$2"; shift ;;
        --skip-palette) SKIP_PALETTE=true ;;
        -h|--help) usage ;;
        *) echo "Unknown option: $1"; usage ;;
    esac
    shift
done

if ! command -v ffmpeg &> /dev/null; then
    echo "Error: FFmpeg is required but not installed." >&2
    exit 1
fi

find_video_file() {
    local filename="$1"
    if [[ -f "$filename" ]]; then
        echo "$filename"
        return 0
    fi
    
    local search_dirs=("$PWD")
    local git_root
    git_root=$(git rev-parse --show-toplevel 2>/dev/null || true)
    if [[ -n "$git_root" ]]; then
        search_dirs+=("$git_root")
    fi
    
    if [[ "$OSTYPE" == "darwin"* ]]; then
        search_dirs+=("$HOME/Movies" "$HOME/Downloads" "$HOME/Desktop")
    elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
        search_dirs+=("$HOME/Videos" "$HOME/Downloads" "$HOME/Desktop")
    elif [[ "$OSTYPE" == "msys" || "$OSTYPE" == "cygwin" ]]; then
        search_dirs+=("$HOME/Videos" "$HOME/Downloads" "$HOME/Desktop")
    fi
    
    for dir in "${search_dirs[@]}"; do
        if [[ -f "$dir/$filename" ]]; then
            echo "$dir/$filename"
            return 0
        fi
    done
    return 1
}

if [[ -z "$INPUT_PATH" ]]; then
    echo "Error: Input path is required."
    usage
fi

RESOLVED_INPUT=$(find_video_file "$INPUT_PATH")
if [[ -z "$RESOLVED_INPUT" ]]; then
    echo "Error: Input file not found: $INPUT_PATH"
    exit 1
fi

if [[ -z "$OUTPUT_PATH" ]]; then
    dir=$(dirname "$RESOLVED_INPUT")
    base=$(basename "$RESOLVED_INPUT")
    name="${base%.*}"
    OUTPUT_PATH="$dir/$name.gif"
fi

# Check HDR
IS_HDR=false
if command -v ffprobe &> /dev/null; then
    color_info=$(ffprobe -v error -select_streams v:0 -show_entries stream=color_primaries,color_transfer -of csv=p=0 "$RESOLVED_INPUT" 2>/dev/null || true)
    if [[ "$color_info" =~ bt2020|smpte2084 ]]; then
        IS_HDR=true
    fi
fi

BASE_FILTER="fps=$FPS,scale=${WIDTH}:-1:flags=lanczos"

if [[ "$IS_HDR" == "true" ]]; then
    echo "HDR detected, applying $TONEMAP tonemapping"
    HDR_FILTER="zscale=t=linear:npl=100,format=gbrpf32le,zscale=p=bt709,tonemap=${TONEMAP}:desat=0,zscale=t=iec61966-2-1:m=bt709:r=full,format=rgb24"
    BASE_FILTER="$HDR_FILTER,$BASE_FILTER"
fi

TIME_ARGS=()
if [[ -n "$START" ]]; then
    TIME_ARGS+=("-ss" "$START")
fi
if [[ -n "$DURATION" ]]; then
    TIME_ARGS+=("-t" "$DURATION")
fi

echo "Converting: $RESOLVED_INPUT"
echo "Output:     $OUTPUT_PATH"

if [[ "$SKIP_PALETTE" == "true" ]]; then
    echo "Mode: Single-pass"
    ffmpeg "${TIME_ARGS[@]}" -i "$RESOLVED_INPUT" -vf "$BASE_FILTER" -loop "$LOOP" -y "$OUTPUT_PATH"
else
    echo "Mode: Two-pass palette optimization"
    PALETTE_FILE=$(mktemp --suffix=.png)
    
    # Pass 1
    echo "Pass 1: Generating palette..."
    PALETTE_FILTER="$BASE_FILTER,palettegen=stats_mode=diff"
    ffmpeg "${TIME_ARGS[@]}" -i "$RESOLVED_INPUT" -vf "$PALETTE_FILTER" -y "$PALETTE_FILE"
    
    # Pass 2
    echo "Pass 2: Creating GIF..."
    FILTER_COMPLEX="${BASE_FILTER}[x];[x][1:v]paletteuse=dither=${DITHER}:diff_mode=rectangle"
    ffmpeg "${TIME_ARGS[@]}" -i "$RESOLVED_INPUT" -i "$PALETTE_FILE" -filter_complex "$FILTER_COMPLEX" -loop "$LOOP" -y "$OUTPUT_PATH"
    
    rm -f "$PALETTE_FILE"
fi

if [[ -f "$OUTPUT_PATH" ]]; then
    size=$(du -h "$OUTPUT_PATH" | cut -f1)
    echo "Conversion complete: $OUTPUT_PATH ($size)"
else
    echo "Conversion failed."
    exit 1
fi