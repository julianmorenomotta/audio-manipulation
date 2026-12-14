#!/usr/bin/env bash
# ssh-video-play.sh — browse and stream video files from a remote host via ffplay
#
# Usage:
#   ./ssh-video-play.sh [-e EXT] [-r RES] [-c CRF] [-p] [-h] HOST DIR
#
#   HOST   SSH host or alias (e.g. nova, user@host)
#   DIR    Remote directory to crawl
#   -e EXT File extension to match, without dot (default: mp4)
#   -r RES Scale output to WxH, preserving aspect ratio (e.g. 1280:720 for slow links)
#   -c CRF Transcode quality 0-51, lower=better (default: 23)
#   -p     Play all files sequentially without a picker
#   -h     Show this help
#
# Requires fzf for interactive picker (brew install fzf); falls back to numbered menu.

set -euo pipefail

usage() { sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }

EXT="mp4"
RES=""
CRF=23
PLAYLIST=0

while getopts ":e:r:c:ph" opt; do
    case "$opt" in
        e) EXT="$OPTARG" ;;
        r) RES="$OPTARG" ;;
        c) CRF="$OPTARG" ;;
        p) PLAYLIST=1 ;;
        h) usage 0 ;;
        :) echo "Option -$OPTARG needs an argument" >&2; usage 1 ;;
        *) echo "Unknown option -$OPTARG" >&2; usage 1 ;;
    esac
done
shift $((OPTIND - 1))
[ $# -eq 2 ] || { echo "Error: HOST and DIR are required" >&2; usage 1; }

HOST="$1"
DIR="$2"

# Open one multiplexed SSH connection; reuse it for all find/ffmpeg calls
SOCK="/tmp/ssh-video-$$"
ssh -fNM -o ControlPath="$SOCK" "$HOST"
cleanup() { ssh -O exit -o ControlPath="$SOCK" "$HOST" 2>/dev/null || true; }
trap cleanup EXIT INT TERM

files=()
while IFS= read -r line; do
    [ -n "$line" ] && files+=("$line")
done < <(ssh -o ControlPath="$SOCK" "$HOST" "find '$DIR' -type f -iname '*.$EXT' | sort")
total="${#files[@]}"

if [ "$total" -eq 0 ]; then
    echo "No .$EXT files found in $HOST:$DIR"
    exit 0
fi

echo "Found $total .$EXT file(s) on $HOST:$DIR"
[ -n "$RES" ] && echo "Scale: $RES  CRF: $CRF" || echo "CRF: $CRF (native resolution)"
echo

play_file() {
    local f="$1"
    local scale_filter=""
    [ -n "$RES" ] && scale_filter="-vf scale=$RES"
    echo "Playing: $f"
    ssh -o ControlPath="$SOCK" "$HOST" \
        "ffmpeg -i '$f' $scale_filter -c:v libx264 -crf $CRF -preset ultrafast -c:a aac -f mpegts pipe:1 2>/dev/null" \
        | ffplay -autoexit - 2>/dev/null
}

if [ "$PLAYLIST" -eq 1 ]; then
    for f in "${files[@]}"; do
        play_file "$f"
    done
elif command -v fzf >/dev/null 2>&1; then
    # Interactive fzf picker — select a file, play it, return to picker
    while true; do
        selected=$(printf '%s\n' "${files[@]}" | \
            fzf --prompt="▶ pick video (Esc to quit): " \
                --height=50% \
                --layout=reverse \
                --preview='echo {}') || break
        [ -z "$selected" ] && break
        play_file "$selected"
    done
else
    # Fallback: numbered menu
    while true; do
        echo "--- Files ---"
        for i in "${!files[@]}"; do
            printf "  %3d) %s\n" "$((i+1))" "$(basename "${files[$i]}")"
        done
        echo "    q) quit"
        echo
        read -rp "Pick a number: " choice
        [[ "$choice" == "q" ]] && break
        if [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= total )); then
            play_file "${files[$((choice-1))]}"
        else
            echo "Invalid choice"
        fi
        echo
    done
fi

echo "Done."
