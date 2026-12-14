# audio-tools

Bash scripts for extracting audio from video files and streaming audio/video from a remote machine.

## Dependencies

| where | tools |
|---|---|
| remote machine | `ffmpeg`, `ffprobe` |
| local Mac | `ffplay`, `ffmpeg` (`brew install ffmpeg`), `fzf` (`brew install fzf`) |

---

## Server-side setup

The streaming scripts connect directly over SSH — no extra server process is needed for audio.
For video, `ffmpeg` on the remote transcodes on the fly before sending the stream.

Make sure `ffmpeg` is available on the remote:

```bash
# Debian/Ubuntu
sudo apt install ffmpeg

# Check
ffmpeg -version
```

---

## mp4-to-flac.sh

Extracts audio from every `.mp4` in a directory and writes lossless FLAC files into a
sibling folder named `<dir>-audio-flac`, mirroring the original folder structure.

```bash
./mp4-to-flac.sh [OPTIONS] DIR [DIR ...]
```

| flag | default | description |
|---|---|---|
| `-o OUTDIR` | sibling `<dir>-audio-flac/` | custom output root |
| `-a` | off | extract all audio tracks (not just the first) |
| `-f` | off | overwrite existing FLACs |
| `-h` | — | show help |

```bash
# Convert one directory
./mp4-to-flac.sh /data/clips/

# Custom output, force overwrite
./mp4-to-flac.sh -o /data/audio -f /data/clips/
```

---

## ssh-audio-play.sh

Streams audio files from a remote host over SSH and plays them locally via `ffplay`.
Opens a single multiplexed SSH connection for the whole session — no repeated passphrase prompts.

```bash
./ssh-audio-play.sh [OPTIONS] HOST DIR
```

| flag | default | description |
|---|---|---|
| `-e EXT` | `flac` | file extension to match (without dot) |
| `-s` | off | shuffle playback order |
| `-h` | — | show help |

```bash
# Play all FLACs in a remote directory
./ssh-audio-play.sh nova /data/clips-audio-flac/

# Shuffle, different extension
./ssh-audio-play.sh -s -e mp3 nova /data/clips-audio-flac/
```

---

## ssh-video-play.sh

Streams video files from a remote host over SSH. `ffmpeg` on the remote transcodes to a
manageable bitrate before sending — nothing is downloaded locally. Uses `fzf` as an
interactive file picker if available, otherwise falls back to a numbered menu.

```bash
./ssh-video-play.sh [OPTIONS] HOST DIR
```

| flag | default | description |
|---|---|---|
| `-e EXT` | `mp4` | file extension to match (without dot) |
| `-r RES` | `1920:1080` | output resolution (use `1280:720` for slower links) |
| `-c CRF` | `23` | transcode quality, 0–51, lower = better |
| `-h` | — | show help |

```bash
# Browse and play — fzf picker, 1080p
./ssh-video-play.sh nova /data/datasets/youtube-ugc/original_videos_h264/

# 720p for a slower connection
./ssh-video-play.sh -r 1280:720 nova /data/datasets/

# Higher quality preview
./ssh-video-play.sh -r 1920:1080 -c 18 nova /data/datasets/
```

With `fzf`: type to filter filenames, arrow keys to navigate, Enter to play, Esc to quit.
Without `fzf`: a numbered list is shown; type a number and press Enter to play.
