# IMPLEMENTATION PACKET: 06-batch-export-orchestrator
**Revision**: 2 | **Generated**: 2026-12-01T13:16:18.908301+00:00
**Estimated Tokens**: ~2908 / Budget: 8000

---
## CONTEXT PROVENANCE
- Tier 4 [06-batch-export-orchestrator.md]: Target contract
- Tier 0 [system-architecture.md]: Global invariants
- Tier 1 [system-architecture.md]: Required architecture
- Tier 1 [ADR-002.md]: Implements ADR-002
- Tier 1 [ADR-003.md]: Implements ADR-003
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


## ADR ADR-003: Use FilePicker.pickFiles(type: FileType.video) for multi-video selection and FilePicker.pickDirectory() persisted via shared_preferences ^2.5.5 (+ iOS security-scoped folder bookmarks) as the default remembered save folder until changed by the user; forbid FilePicker.saveFile().

# ADR-003: Persistent Save Folder & Memory-Safe Picking

## Decision
1. **Multi-Video Picking (`file_picker: ^13.4.1`)**:
   - Use static `FilePicker.pickFiles(type: FileType.video)` on launch inside `WidgetsBinding.instance.addPostFrameCallback`.
2. **Default Remembered Save Folder (`SaveLocationRepository`)**:
   - By default (both **Merge Videos** mode and **Individual + Create new copies** mode), videos are saved into a user-selected folder chosen via `FilePicker.pickDirectory()`.
   - **Persistence Rule**:
     - On first Save (when no folder is stored yet, or if the stored folder was deleted/inaccessible), open `FilePicker.pickDirectory()` and persist the chosen directory in `shared_preferences: ^2.5.5`.
     - On all subsequent Saves (including across app restarts), reuse the remembered folder automatically **without** re-opening the folder picker, **until** the user explicitly clicks **"Change Save Folder"** in the header bar to select another folder.
   - **iOS Folder Bookmark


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
- gal: Gal.putVideo (Optional secondary save to iOS Photos Library by file path without RAM buffering)
- path_provider: getTemporaryDirectory (Isolated per-job temp directory for intermediate segments and overlay PNGs)


# CURRENT PLAN: Batch Export Service for Sequenced Merge and Individual Copy/Overwrite Modes

# Implementation Plan: 06 — Batch Export Orchestrator (Merge & Individual Copy/Overwrite Modes)

## Objective
Implement `BatchExportService` and `IosExportService` so that by default (both **Merge Videos** and **Individual + Create new copies**) outputs stream directly into the user's **remembered output folder** on both Windows and iOS, while **Individual + Modify originals** safely swaps original files in place, with cancellation and guaranteed `finally` temp cleanup.

## Exact Specification
1. `lib/services/ios_export_service.dart`:
   - Optional helper `Future<void> saveCopyToPhotosIfRequested(String filePath)` via `Gal.putVideo(filePath)` (file-path based, zero Dart RAM buffering).
2. `lib/services/batch_export_service.dart`:
   - `Future<BatchExportResult> runBatch({required List<VideoItemModel> items, required ExportOptions options, String? outputDirectory, void Function(BatchJobProgress)? onProgress, Future<void> Function()? releaseFileLocks})`:
     - Validates `outputDirectory != null && Directory(outputDirectory).existsSync()` whenever `options.usesOutputFolder` is `true`.
     - Creates unique temp workspace `baskeet_job_<timestamp>` inside `getTemporaryDirectory()`.
     - Wraps entire execution in `try { ... } finally { await tempDir.delete(recursive: true); }` so Drive `D:` / iOS storage is never leaked on success, error, or cancel.
     - **Path A — Merge Videos (`options.mergeVideos == true`)**:
       1. Sort items ascending by `parsedSequenceIndex`.
       2. Probe all clips; anchor `(targetW, targetH)` to `sortedItems.first` (even dimensions).
       3. Render each clip's `dart:ui` two-box overlay PNG (`tempDir/ov_<i>.png`) and trimmed/labeled/transitioned segment (`tempDir/seg_<i>.mp4`), checking cancellation between steps.
       4. Write `tempDir/concat.txt` and stream-copy concat (`-f concat -safe 0 -c copy -movflags +faststart`) directly into `<outputDirectory>/baskeet_merged_<YYYYMMDD_HHMMSS>.mp4` (generating a non-colliding suffix if needed).
     - **Path B — Individual Save (`options.mergeVideos == false`)**:
       - **Sub-mode B1 — Create New Copies (`options.createNewCopies == true`)**:
         - For each clip `i`: probe clip, render overlay PNG at native `(w, h)`, and stream trimmed+labeled MP4 directly into `<outputDirectory>/<stem>_trimmed_labeled.mp4` (appending `_2`, `_3` if a file of that name already exists in `outputDirectory`).
       - **Sub-mode B2 — Modify Originals (`options.createNewCopies == false`)**:
         - Invoke `await releaseFileLocks?.call()` FIRST so active preview players release file locks.
         - For each clip `i`: render into same-directory temp file `<sourceDir>/.<stem>_baskeet_tmp_<ts>.mp4`, verify output exists & size > 0, then atomically replace original file (rename original to `.bak`, move new file into place, delete `.bak`; restore `.bak` on failure).
     - `cancel()`: sets cancellation flag and calls `backend.cancel()`.

## Verification Commands
```powershell
flutter test test/services/batch_export_service_test.dart
flutter analyze
```

## Acceptance Criteria
- Unit tests verify:
  - Merge mode writes the merged MP4 directly into the remembered `outputDirectory` and cleans up `tempDir` in `finally`.
  - Individual + `createNewCopies=true` writes `<stem>_trimmed_labeled.mp4` into the remembered `outputDirectory` (with collision-safe `_2` suffixes) while leaving original source files untouched.
  - Individual + `createNewCopies=false` releases locks and atomically replaces originals in their source folders (restoring `.bak` on simulated error).
