# audio-tools

Bash scripts for extracting audio from video files and streaming them from a remote machine.

## Dependencies

| where | tools |
|---|---|
| remote machine | `ffmpeg`, `ffprobe` |
| local Mac | `ffplay` (`brew install ffmpeg`) |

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
