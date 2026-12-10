#!/usr/bin/env bash
# mp4_to_flac.sh — extract the audio of every .mp4 in one or more directories
# into FLAC files (lossless) that can be streamed directly, e.g.:
#   ssh user@host 'cat /path/file.flac' | ffplay -nodisp -autoexit -
#
# Usage:
#   ./mp4_to_flac.sh [-o OUTDIR] [-a] [-f] DIR [DIR ...]
#
#   -o OUTDIR  write FLACs under OUTDIR/<dirname>/..., mirroring the folder
#              structure (default: next to each .mp4)
#   -a         extract ALL audio tracks (file_a0.flac, file_a1.flac, ...);
#              default is only the first audio track (file.flac)
#   -f         overwrite FLACs that already exist (default: skip them)
#   -h         show this help


set -uo pipefail

usage() { sed -n '2,15' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}";}

OUTDIR=""
ALL_TRACKS=0
FORCE=0

while getopts ":o:afh" opt; do
    case "$opt" in
        o) OUTDIR="$OPTARG" ;;
        a) ALL_TRACKS=1 ;;
        f) FORCE=1 ;;
        h) usage 0 ;;
        :) echo "Option -$OPTARG needs an argument" >&2; usage 1 ;;
        *) echo "Unknown option -$OPTARG" >&2; usage 1 ;;
    esac
done
shift $((OPTIND - 1))
[ $# -ge 1 ] || usage 1

for cmd in ffmpeg ffprobe; do
    command -v "$cmd" >/dev/null || { echo "Error: $cmd not found (sudo apt install ffmpeg)" >&2; exit 1; }
done

converted=0; skipped=0; failed=0; noaudio=0

# Convert one audio track of $1 (track number $2) into $3
convert() {
    local in="$1" track="$2" out="$3"
    if [ -e "$out" ] && [ "$FORCE" -eq 0 ]; then
        echo "  skip (exists): $out"; skipped=$((skipped + 1)); return
    fi
    mkdir -p "$(dirname "$out")"
    # nice/ionice: be polite on a shared machine
    # -nostdin: stop ffmpeg from eating the loop's input
    # write to .part first so an interrupted run never leaves a broken .flac
    if nice -n 19 ionice -c3 ffmpeg -nostdin -loglevel error -y \
            -i "$in" -map "0:a:$track" -vn -c:a flac -compression_level 8 \
            -map_metadata 0 -f flac "$out.part"; then
        mv "$out.part" "$out"
        echo "  ok: $out"; converted=$((converted + 1))
    else
        rm -f "$out.part"
        echo "  FAILED: $in (track $track)" >&2; failed=$((failed + 1))
    fi
}

for dir in "$@"; do
    if [ ! -d "$dir" ]; then
        echo "Not a directory, skipping: $dir" >&2; continue
    fi
    dir="${dir%/}"
    echo "== $dir"
    sibling_dir="$(dirname "$dir")/$(basename "$dir")-audio-flac"

    while IFS= read -r -d '' mp4; do
        rel="${mp4#"$dir"/}"            # path relative to the input dir
        base="${rel%.*}"                # without extension
        if [ -n "$OUTDIR" ]; then
            stem="$OUTDIR/$(basename "$dir")/$base"
        else
            stem="$sibling_dir/$base"
        fi

        ntracks=$(ffprobe -v error -select_streams a -show_entries stream=index \
                  -of csv=p=0 "$mp4" 2>/dev/null | wc -l)
        if [ "$ntracks" -eq 0 ]; then
            echo "  no audio: $mp4"; noaudio=$((noaudio + 1)); continue
        fi

        if [ "$ALL_TRACKS" -eq 1 ]; then
            for ((t = 0; t < ntracks; t++)); do
                convert "$mp4" "$t" "${stem}_a${t}.flac"
            done
        else
            convert "$mp4" 0 "${stem}.flac"
        fi
    done < <(find "$dir" -type f -iname '*.mp4' -print0 | sort -z)
done

echo
echo "Done: $converted converted, $skipped skipped, $noaudio without audio, $failed failed"
[ "$failed" -eq 0 ]

