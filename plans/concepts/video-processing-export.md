---
id: video-processing-export
title: FFmpeg Video Processing and Batch Export
type: concept
status: proposed
revision: 2
depends_on: []
touches: []
---

# Concept: FFmpeg Video Processing & Batch Export

## Scope
Executes deterministic, memory-safe video trimming, label burning, optional sequenced merging, and disk export across Windows and iOS:
1. **Pure Command Construction (`FfmpegCommandBuilder`)**:
   - Trims via input `-ss <start> -t <dur>` + `setpts=PTS-STARTPTS` / `asetpts=PTS-STARTPTS`.
   - Composites the `dart:ui` PNG overlay at `(marginX, marginY)` with smooth alpha fade-in/out.
   - In **Merge Mode**: sorts clips by user Sequence Index, anchors `(targetW, targetH)` to the first clip, scales+pads all clips to 30fps `yuv420p` + 48kHz stereo (`anullsrc` fallback for silent clips), applies sequential `0.40s` head/tail black-blur transitions (`gblur` + `fade` + `afade`), and stream-copies via `-f concat -safe 0 -c copy -movflags +faststart`.
2. **Save Destination & Modes**:
   - **Default Destination (Remembered Folder)**: Both **Merge Checked** and **Individual + Create new copies** stream output directly into the user's remembered folder (selected via `FilePicker.pickDirectory()` and persisted across restarts until changed).
   - **Individual + Modify Originals (`Create new copies` unchecked)**: Confirms overwrite, releases preview locks, renders to same-dir temp file, and atomically swaps over the original file.
3. **Zero-RAM-Buffering & Temp Cleanup**: Never calls `FilePicker.saveFile()`; deletes per-job temp dirs in `finally`.
