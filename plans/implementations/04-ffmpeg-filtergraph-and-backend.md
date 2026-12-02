---
id: 04-ffmpeg-filtergraph-and-backend
title: FFmpeg Command Builder, Filtergraphs and Processing Backends
type: implementation
status: verified
revision: 1
parent: video-processing-export
children: []
depends_on:
  - 02-domain-models-and-batch-state
  - 03-two-box-overlay-renderer
used_by:
  - 06-batch-export-orchestrator
implements:
  - ADR-002
  - ADR-004
requires_architecture:
  - system-architecture
requires_concepts:
  - video-processing-export
touches:
  - lib/models/media_probe_info.dart
  - lib/services/ffmpeg_command_builder.dart
  - lib/services/video_processing_backend.dart
  - lib/services/ffmpeg_kit_backend.dart
  - lib/services/process_ffmpeg_backend.dart
  - test/services/ffmpeg_command_builder_test.dart
priority: 3
complexity: high
reusable: false
tests_required: true
context_policy:
  target_tokens: 6500
  max_tokens: 10000
almanac_requirements:
  - package: ffmpeg_kit_flutter_new_min_gpl
    symbol: FFmpegKit.executeWithArgumentsAsync
    purpose: Cross-platform FFmpeg execution with cancellation and statistics callback
  - package: ffmpeg_kit_flutter_new_min_gpl
    symbol: FFprobeKit.getMediaInformation
    purpose: Media stream probing (width, height, rotation, fps, duration, audio presence)
---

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
