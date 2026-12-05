#!/usr/bin/env bash
# Automatically downscales live wallpapers in-place to match the monitor
# resolution (defaulting to 1920x1080) and strips unused audio tracks so
# mpvpaper can always use GPU hardware decoding with low CPU/battery usage.
#
# Usage:
#   optimize-live-wallpaper.sh <video-file>         # Optimize a single file, prints final path
#   optimize-live-wallpaper.sh --dir <directory>    # Optimize all videos in a directory

set -euo pipefail

LOCK_FILE="/tmp/optimize-live-wallpaper-$(id -u).lock"
NOTIFY_TAG="live-wallpaper-optimizer"

get_target_resolution() {
    local w="" h=""
    if command -v hyprctl &>/dev/null && command -v jq &>/dev/null; then
        read -r w h < <(
            hyprctl monitors -j 2>/dev/null \
                | jq -r '[([.[].width] | max // empty), ([.[].height] | max // empty)] | @tsv' \
                2>/dev/null || true
        )
    fi
    if [[ ! "$w" =~ ^[0-9]+$ || ! "$h" =~ ^[0-9]+$ || "$w" -lt 640 || "$h" -lt 360 ]]; then
        w=1920
        h=1080
    fi
    echo "$w $h"
}

is_video_file() {
    local name="${1##*/}"
    # Ignore hidden files, temp files, and browser partial downloads
    [[ "$name" == .* ]] && return 1
    [[ "$name" == *.tmp || "$name" == *.part || "$name" == *.crdownload ]] && return 1
    local ext="${name##*.}"
    ext="${ext,,}"
    [[ "$ext" == "mp4" || "$ext" == "webm" || "$ext" == "mkv" || "$ext" == "avi" || "$ext" == "mov" ]]
}

wait_for_stable_file() {
    local file="$1"
    local prev_size=-1 curr_size=0
    local attempts=0
    while (( attempts < 20 )); do
        [[ -f "$file" ]] || return 1
        curr_size=$(stat -c%s "$file" 2>/dev/null || echo 0)
        if (( curr_size > 0 && curr_size == prev_size )); then
            return 0
        fi
        prev_size=$curr_size
        sleep 1
        (( attempts += 1 ))
    done
    return 0
}

notify() {
    local title="$1" body="$2"
    if command -v notify-send &>/dev/null; then
        notify-send -a "Live Wallpaper" -h "string:x-canonical-private-synchronous:$NOTIFY_TAG" "$title" "$body" 2>/dev/null || true
    fi
}

optimize_file() {
    local file="$1"
    local wait_stable="${2:-0}"

    if [[ ! -f "$file" ]] || ! is_video_file "$file"; then
        echo "$file"
        return 0
    fi

    if ! command -v ffmpeg &>/dev/null || ! command -v ffprobe &>/dev/null; then
        echo "$file"
        return 0
    fi

    if [[ "$wait_stable" == "1" ]]; then
        wait_for_stable_file "$file" || return 0
    fi

    local target_w target_h
    read -r target_w target_h < <(get_target_resolution)

    local probe_line codec width height pix_fmt
    probe_line=$(ffprobe -v error -select_streams v:0 \
        -show_entries stream=codec_name,width,height,pix_fmt \
        -of csv=p=0 "$file" 2>/dev/null | head -n 1 || true)

    IFS=',' read -r codec width height pix_fmt <<< "$probe_line"
    if [[ ! "$width" =~ ^[0-9]+$ || ! "$height" =~ ^[0-9]+$ ]]; then
        echo "$file"
        return 0
    fi

    local has_audio=""
    has_audio=$(ffprobe -v error -select_streams a:0 \
        -show_entries stream=codec_type \
        -of csv=p=0 "$file" 2>/dev/null | head -n 1 || true)

    local needs_reencode=0
    if (( width > target_w || height > target_h )); then
        needs_reencode=1
    elif [[ "$pix_fmt" != "yuv420p" ]]; then
        needs_reencode=1
    elif [[ "$codec" != "h264" && "$codec" != "hevc" && "$codec" != "vp9" ]]; then
        needs_reencode=1
    fi

    if (( needs_reencode == 0 )) && [[ -z "$has_audio" ]]; then
        echo "$file"
        return 0
    fi

    local dir base ext out_ext final_path tmp_path
    dir="$(dirname "$file")"
    base="$(basename "$file")"
    ext="${base##*.}"
    ext="${ext,,}"

    if (( needs_reencode == 1 )); then
        # H.264 fits natively in mp4/mkv/mov; convert webm/avi to mp4 for HW decode
        if [[ "$ext" == "mkv" || "$ext" == "mov" || "$ext" == "mp4" ]]; then
            out_ext="$ext"
            final_path="$file"
        else
            out_ext="mp4"
            final_path="${dir}/${base%.*}.mp4"
        fi
        tmp_path="${dir}/.${base%.*}.opt.tmp.${out_ext}"

        local -a movflags=()
        [[ "$out_ext" == "mp4" || "$out_ext" == "mov" ]] && movflags=(-movflags +faststart)

        notify "Optimizing live wallpaper" "Downscaling ${base} (${width}x${height} -> <=${target_w}x${target_h})..."

        local vf="scale='min(${target_w},iw)':'min(${target_h},ih)':force_original_aspect_ratio=decrease:flags=lanczos,scale=trunc(iw/2)*2:trunc(ih/2)*2"
        if ffmpeg -nostdin -hide_banner -loglevel error -y \
            -i "$file" \
            -map 0:v:0 -an -sn -dn \
            -vf "$vf" \
            -c:v libx264 -preset fast -crf 18 -pix_fmt yuv420p \
            "${movflags[@]}" \
            "$tmp_path"; then
            mv -f "$tmp_path" "$final_path"
            if [[ "$final_path" != "$file" ]]; then
                rm -f "$file"
            fi
            local new_dims new_size
            new_dims=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0:s=x "$final_path" 2>/dev/null | head -n 1 || true)
            new_size=$(du -h "$final_path" 2>/dev/null | cut -f1 || true)
            notify "Live wallpaper ready" "$(basename "$final_path") (${new_dims}, ${new_size})"
            echo "$final_path"
            return 0
        else
            rm -f "$tmp_path"
            echo "$file"
            return 0
        fi
    else
        # Already <= target resolution & HW-decodable, just strip unused audio losslessly
        out_ext="$ext"
        tmp_path="${dir}/.${base%.*}.opt.tmp.${out_ext}"
        local -a movflags=()
        [[ "$out_ext" == "mp4" || "$out_ext" == "mov" ]] && movflags=(-movflags +faststart)

        if ffmpeg -nostdin -hide_banner -loglevel error -y \
            -i "$file" \
            -map 0:v:0 -an -sn -dn \
            -c:v copy \
            "${movflags[@]}" \
            "$tmp_path"; then
            mv -f "$tmp_path" "$file"
        else
            rm -f "$tmp_path"
        fi
        echo "$file"
        return 0
    fi
}

main() {
    exec 9>"$LOCK_FILE"
    flock 9

    if [[ "${1:-}" == "--dir" ]]; then
        local dir="${2:-}"
        [[ -d "$dir" ]] || exit 0
        shopt -s nullglob
        local f
        for f in "$dir"/*; do
            [[ -f "$f" ]] || continue
            is_video_file "$f" || continue
            optimize_file "$f" 1 >/dev/null
        done
    elif [[ -n "${1:-}" ]]; then
        optimize_file "$1" 0
    fi
}

main "$@"
