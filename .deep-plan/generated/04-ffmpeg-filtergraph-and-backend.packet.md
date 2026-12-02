# IMPLEMENTATION PACKET: 04-ffmpeg-filtergraph-and-backend
**Revision**: 1 | **Generated**: 2026-12-01T13:16:14.463731+00:00
**Estimated Tokens**: ~2932 / Budget: 8000

---
## CONTEXT PROVENANCE
- Tier 4 [04-ffmpeg-filtergraph-and-backend.md]: Target contract
- Tier 0 [system-architecture.md]: Global invariants
- Tier 1 [system-architecture.md]: Required architecture
- Tier 1 [ADR-002.md]: Implements ADR-002
- Tier 1 [ADR-004.md]: Implements ADR-004
- Tier 2 [video-processing-export.md]: Enclosing concept
- Tier 5 [almanac_requirements]: External package APIs

---

## GLOBAL INVARIANTS (system-architecture):
- Project directory is D:\Documents\Programming\Frameworks\Flutter\projects\Baskeet - Batch Video Trimming and Labelling with Dart package name 'baskeet', Windows title 'Baskeet - Batch Video Trimming and Labelling', and iOS deployment target 15.0 (SPM compatible).
- Default save destination (for both Merge mode and Individual 'Create new copies' mode) is a user-chosen folder selected via FilePicker.pickDirectory() and persisted across app restarts via shared_preferences (plus iOS security-scoped folder bookmarking) until the user explicitly chooses another folder.
- Never use FilePicker.saveFile() for video exports (buffers entire file in RAM and OOMs iOS). FFmpeg must stream output directly to disk into the remembered target folder (or atomic in-place swap when modifying originals).
- Startup multi-video picker must launch inside WidgetsBinding.instance.addPostFrameCallback after the root Scaffold mounts (never inside main()), accepting video files only.
- Video playback must use a bounded VideoPlayerPool (max 2-3 active native players on Windows, 1-2 on iOS; cached thumbnails for off-screen rows) to prevent GPU/memory exhaustion.
- Each video row has a Top Row (auto-playing preview looping strictly within [trimStart, trimEnd], start/end trim range slider with left/right selected timestamps, and live playhead timestamp slider) and Bottom Row (Main Job Category, Step, and Index enabled only when Merge Videos is checked).
- Top bar places 'Merge Videos' beside the 'Save' button plus a 'Change Save Folder' indicator; when 'Merge Videos' is unchecked, a 'Create new copies' checkbox below is enabled (checked = write new trimmed+labeled files into remembered save folder; unchecked = modify original files in place with confirmation).
- Overlays are rendered as 2x supersampled PNGs via dart:ui using bundled Google Sans fonts: two separate borderless dark semi-opaque rounded boxes (rgba 0,0,0,185, radius 14% of box height, no white border, 1-gap vertical spacing, max-width wrapping).
- All temporary segments and overlay PNGs are created inside a unique per-job temp directory and deleted in a finally block to protect disk space (Drive D has ~11 GB free).
- FFmpeg command generation is pure Dart behind VideoProcessingBackend so filtergraphs are 100% unit-testable without invoking native binaries.


## RELEVANT ARCHITECTURE (system-architecture):
# Baskeet System Architecture

## Overview
**Baskeet - Batch Video Trimming and Labelling** is a cross-platform Flutter application targeting **Windows** and **iOS (15.0+)** for batch video trimming, two-box top-left label burning, and optional sequenced merging with smooth black-blur transitions.

## Layered Module Boundaries
1. **Domain Layer (`lib/models/`)**: Immutable models (`VideoItemModel`, `ExportOptions`, `MediaProbeInfo`, `BatchJobProgress`) and pure validation logic (minimum trimmed length `>= 0.20s`, sequence index validation).
2. **State Layer (`lib/state/`)**: `BatchEditorController` (`ChangeNotifier` via `provider`) owning the loaded video list, `savedOutputDirectory`, `mergeVideos`, `createNewCopies`, per-row trim/label/index mutations, and export lifecycle state.
3. **Media, Persistence & Rendering Services (`lib/services/`)**:
   - `VideoPickerService`: Wraps `file_picker` ^13.4.1 static API (`FilePicker.pickFiles`, `FilePicker.pickDirectory`).
   - `SaveLocationRepository`: Persists the user's chosen output folder across sessions via `shared_preferences` (`^2.5.5`), paired with an iOS security-scoped bookmark channel (`baskeet/bookmarks`) so external iOS Files folders stay writable across restarts.
   - `OverlayRenderer`: Renders 2× supersampled borderless two-box PNGs via `dart:ui` + bundled Google Sans TTFs.
   - `FfmpegCommandBuilder`: Pure Dart builder producing exact FFmpeg trim, normalization, overlay, black-blur transition, and concat arguments.
   ...


## ADR ADR-002: Abstract FFmpeg behind VideoProcessingBackend; default to ffmpeg_kit_flutter_new_min_gpl ^3.0.0 (or _min ^4.0.0 LGPL for App Store); use sequential per-clip dip-to-black-blur + concat -c copy with setpts=PTS-STARTPTS.

# ADR-002: Video Processing Backend & FFmpeg Pipeline

## Decision
1. **Backend Interface**: Define `VideoProcessingBackend` (`probe()`, `execute()`, `cancel()`) with:
   - `FfmpegKitBackend` for iOS and packaged Windows builds.
   - Optional `ProcessFfmpegBackend` on Windows delegating to local `ffmpeg.exe`/`ffprobe.exe` when available.
2. **Variant Selection** (linked to `Q-001`):
   - Default for private/internal builds: `ffmpeg_kit_flutter_new_min_gpl: ^3.0.0` (`libx264` + core filters, much smaller than `full-gpl`, critical for Drive `D:`'s `10.97 GB` free space).
   - If Apple App Store distribution is required: switch to `ffmpeg_kit_flutter_new_min: ^4.0.0` (LGPL-3.0) using `h264_videotoolbox` (iOS) / `h264_mf` (Windows).
3. **Trimming & Sequential Merge Topology**:
   - Seek with input `-ss <trimStart> -t <dur>` before `-i`, plus `setpts=PTS-STARTPTS` and `asetpts=PTS-STARTPTS` in the filtergraph to keep VFR iPhone `.mov` timestamps synchronized.
   - Normalize clips to target 


## ADR ADR-004: Render top-left Main Job Category and Step boxes as 2x supersampled borderless PNGs via dart:ui using bundled static Google Sans TTFs, with max-width text wrapping and full handling of empty Main/Step states.

# ADR-004: Borderless Two-Box Overlay Renderer (`dart:ui`)

## Decision
Replicate the verified `merge_work_videos.py` visual design natively in Flutter without relying on FFmpeg `libfreetype`/`drawtext`:
1. **Bundled Fonts**: Copy lightweight static `GoogleSans-{Regular,Medium,Bold}.ttf` (~118 KB each) from local `quick_gallery/assets/fonts/` into `assets/fonts/` and register in `pubspec.yaml`.
2. **Layout & Styling (2× supersampled, downsampled to 1×)**:
   - Main font size: `max(22, round(h * 0.045))` Bold, white `#FFFFFFFF`.
   - Step font size: `max(15, round(h * 0.030))` Medium/Bold, soft white `#F0E6E6E6`.
   - Separate borderless rounded boxes (`Color.fromARGB(185, 0, 0, 0)`, **no white border**), corner radius `14%` of each box's height (`min 6px` main, `min 5px` step at 1×).
   - Padding: Main `(max(18, round(w*0.018)), max(10, round(h*0.013)))`; Step `(max(14, round(w*0.014)), max(8, round(h*0.010)))`.
   - Vertical gap between boxes: `max(8, round(h * 0.008))`.
   - Top-left


## PARENT CONCEPT (FFmpeg Video Processing and Batch Export):
# Concept: FFmpeg Video Processing & Batch Export

## Scope
Executes deterministic, memory-safe video trimming, label burning, optional sequenced merging, and disk export across Windows and iOS:
1. **Pure Command Construction (`FfmpegCommandBuilder`)**:
   - Trims via input `-ss <start> -t <dur>` + `setpts=PTS-STARTPTS` / `asetpts=PTS-STARTPTS`.
   - Composites the `dart:ui` PNG overlay at `(marginX, marginY)` with smooth alpha fade-in/out.
   - In **Merge Mode**: sorts clips by user Sequence Index, anchors `(targetW, targetH)` to the first clip, scales+pads all clips to 30fps `yuv420p` + 48kHz stereo (`anullsrc` fallback for silent clips), applies sequential `0.40s` head/tail black-blur transitions (`gblur` + `fade` + `afade`), and stream-copies via `-f concat -safe 0 -c copy -movflags +faststart`.
2. **Save Destination & Modes**:
   - **Default Destination (Remembered Folder)**: Both **Merge Checked** and **Individual + Create new copies** stream output directly into the user's remembered folder (selected via `FilePicker.pickDirectory()` and persisted across restarts until changed).
   - **Individual + Modify Originals (`Create new copies` unchecked)**: Confirms overwrite, releas


## ALMANAC PACKAGE REQUIREMENTS:
- ffmpeg_kit_flutter_new_min_gpl: FFmpegKit.executeWithArgumentsAsync (Cross-platform FFmpeg execution with cancellation and statistics callback)
- ffmpeg_kit_flutter_new_min_gpl: FFprobeKit.getMediaInformation (Media stream probing (width, height, rotation, fps, duration, audio presence))


# CURRENT PLAN: FFmpeg Command Builder, Filtergraphs and Processing Backends

# Implementation Plan: 04 — FFmpeg Command Builder, Filtergraphs & Processing Backends

## Objective
Build the pure-Dart `FfmpegCommandBuilder` (producing exact argument lists for trimming, two-box overlay compositing, normalization, sequential black-blur transitions, and stream-copy concat) alongside the `VideoProcessingBackend` abstraction (`FfmpegKitBackend` + Windows `ProcessFfmpegBackend`).

## Exact Specification
1. `lib/models/media_probe_info.dart`:
   - `width`, `height` (accounting for 90°/270° rotation metadata from `side_data_list` display matrix!), `fps`, `duration`, `hasAudio`, `isHdr10Bit`.
2. `lib/services/ffmpeg_command_builder.dart` (pure Dart, zero I/O):
   - `buildClipRenderArgs(...)`:
     - Uses **input seeking**: `-ss <trimStartSec> -t <trimmedDurSec>` BEFORE `-i <inputPath>`.
     - If `overlayPngPath != null`, adds `-loop 1 -t <trimmedDurSec> -i <overlayPngPath>`.
     - If `!probe.hasAudio`, adds `-f lavfi -t <trimmedDurSec> -i anullsrc=channel_layout=stereo:sample_rate=48000`.
     - Video filter chain:
       - `setpts=PTS-STARTPTS` (guards VFR iPhone `.mov` timestamps).
       - In Merge mode (or when target size specified): `scale=W:H:force_original_aspect_ratio=decrease,pad=W:H:(ow-iw)/2:(oh-ih)/2:black,setsar=1,fps=30,format=yuv420p`.
       - In Individual mode: preserve source `(w, h)` (rounded to even dims) + `format=yuv420p`.
       - When transitions enabled (`applyTransitions == true`): `d_trans = min(0.40, max(0.05, dur / 3.0))`, `sigma = max(12.0, (min(w,h) * 0.025))`, `gblur=sigma=<sigma>:enable='...'`, `fade=t=in/out` respecting `fadeIn` / `fadeOut` flags.
       - When `overlayPngPath != null`: format PNG `format=rgba`, apply fade-in/out (`effectiveLabelSec = overlayDurationSeconds != null ? min(overlayDurationSeconds, max(0.5, dur - 0.1)) : dur`), composite at `overlay=x=<marginX>:y=<marginY>:shortest=1`.
     - Audio filter chain: `asetpts=PTS-STARTPTS,aresample=48000,aformat=sample_fmts=fltp:channel_layouts=stereo` + matching `afade` when transitions enabled.
     - Encoder args: `libx264 -preset medium -crf 18 -pix_fmt yuv420p` (or `h264_videotoolbox`/`h264_mf` when configured for LGPL backend) + `-c:a aac -b:a 192k -movflags +faststart`.
   - `buildConcatArgs({required String concatListPath, required String outputPath})`:
     - `['-y', '-f', 'concat', '-safe', '0', '-i', concatListPath, '-c', 'copy', '-movflags', '+faststart', outputPath]`.
   - `formatConcatList(List<String> segmentPaths)`: escapes single quotes safely for FFmpeg concat demuxer.
3. `lib/services/video_processing_backend.dart`:
   - Abstract methods: `Future<MediaProbeInfo> probe(String path)`, `Future<void> execute(List<String> args, {void Function(double timeSec)? onProgress})`, `Future<void> cancel()`.
4. `lib/services/ffmpeg_kit_backend.dart`:
   - Implements `VideoProcessingBackend` using `FFprobeKit` & `FFmpegKit.executeWithArgumentsAsync` (uses argument list, never shell string concatenation, so paths with spaces/quotes are 100% safe!).
5. `lib/services/process_ffmpeg_backend.dart`:
   - Windows fallback/accelerated backend using `Process.start('ffmpeg', args)` / `Process.run('ffprobe', ...)` with stderr `time=HH:MM:SS.xx` progress parsing and `process.kill()` cancellation.

## Verification Commands
```powershell
flutter test test/services/ffmpeg_command_builder_test.dart
flutter analyze
```

## Acceptance Criteria
- Unit tests verify exact argument ordering (`-ss`/`-t` before `-i`), `setpts=PTS-STARTPTS`, silent clip `anullsrc` injection, overlay fade expressions, transition blur sigma & `d_trans` clamping on ultra-short `0.30s` clips, concat file single-quote escaping, and portrait rotation dimension swap.
