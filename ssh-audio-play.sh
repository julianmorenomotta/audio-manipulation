#!/usr/bin/env bash
# ssh-audio-play.sh — stream audio files from a remote host and play locally via ffplay
#
# Usage:
#   ./ssh-audio-play.sh [-e EXT] [-s] [-h] HOST DIR
#
#   HOST   SSH host or alias (e.g. nova, user@host)
#   DIR    Remote directory to crawl
#   -e EXT File extension to match, without dot (default: flac)
#   -s     Shuffle playback order
#   -h     Show this help

set -euo pipefail

usage() { sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }

EXT="flac"
SHUFFLE=0

while getopts ":e:sh" opt; do
    case "$opt" in
        e) EXT="$OPTARG" ;;
        s) SHUFFLE=1 ;;
        h) usage 0 ;;
        :) echo "Option -$OPTARG needs an argument" >&2; usage 1 ;;
        *) echo "Unknown option -$OPTARG" >&2; usage 1 ;;
    esac
done
shift $((OPTIND - 1))
[ $# -eq 2 ] || { echo "Error: HOST and DIR are required" >&2; usage 1; }

HOST="$1"
DIR="$2"

# Open one multiplexed SSH connection; reuse it for all find/cat calls
SOCK="/tmp/ssh-audio-$$"
ssh -fNM -o ControlPath="$SOCK" "$HOST"
cleanup() { ssh -O exit -o ControlPath="$SOCK" "$HOST" 2>/dev/null || true; }
trap cleanup EXIT INT TERM

FIND_CMD="find '$DIR' -type f -iname '*.$EXT' | sort"
[ "$SHUFFLE" -eq 1 ] && FIND_CMD="$FIND_CMD | shuf"

files=()
while IFS= read -r line; do
    [ -n "$line" ] && files+=("$line")
done < <(ssh -o ControlPath="$SOCK" "$HOST" "$FIND_CMD")
total="${#files[@]}"

if [ "$total" -eq 0 ]; then
    echo "No .$EXT files found in $HOST:$DIR"
    exit 0
fi

echo "Found $total .$EXT file(s) on $HOST:$DIR"
echo

for f in "${files[@]}"; do
    echo "Playing: $f"
    ssh -o ControlPath="$SOCK" "$HOST" "cat '$f'" | ffplay -nodisp -autoexit -
done

echo
echo "Done — played $total file(s)"