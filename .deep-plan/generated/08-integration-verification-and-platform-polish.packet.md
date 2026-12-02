# IMPLEMENTATION PACKET: 08-integration-verification-and-platform-polish
**Revision**: 1 | **Generated**: 2026-12-01T13:16:25.718611+00:00
**Estimated Tokens**: ~2824 / Budget: 8000

---
## CONTEXT PROVENANCE
- Tier 4 [08-integration-verification-and-platform-polish.md]: Target contract
- Tier 0 [system-architecture.md]: Global invariants
- Tier 1 [system-architecture.md]: Required architecture
- Tier 1 [ADR-001.md]: Implements ADR-001
- Tier 1 [ADR-002.md]: Implements ADR-002
- Tier 1 [ADR-003.md]: Implements ADR-003
- Tier 2 [batch-workspace-ui.md]: Enclosing concept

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


## ADR ADR-001: Scaffold Dart package 'baskeet' inside the spaced folder with iOS 15.0 (SPM), verify media_kit_video ^2.0.1 in Slice 1, and fall back to video_player ^2.14.1 + fvp ^0.40.0 if media_kit_libs_windows_video CMake fails on spaces.

# ADR-001: Project Naming, Spaced Directory, iOS 15.0 Target & Playback Engine

## Decision
1. Create the Flutter project at `D:\Documents\Programming\Frameworks\Flutter\projects\Baskeet - Batch Video Trimming and Labelling` using `flutter create --project-name baskeet --platforms=windows,ios .`.
2. Set display names: Windows title `"Baskeet - Batch Video Trimming and Labelling"`; iOS `CFBundleDisplayName` = `"Baskeet"`, `CFBundleName` = `"Baskeet - Batch Video Trimming and Labelling"`.
3. Set iOS deployment target to **`15.0`** (`ios/Podfile` and `IPHONEOS_DEPLOYMENT_TARGET = 15.0`) to match `ffmpeg_kit_flutter_new`, `media_kit_video` 2.0.1, and `media_kit_libs_ios_video` (all support Flutter 3.44.6 default SPM).
4. **Windows Playback Contingency**: `media_kit_libs_windows_video-1.0.11/windows/CMakeLists.txt` embeds `\"${LIBMPV_ARCHIVE}\"` inside quoted `add_custom_command` arguments, which can break extraction in spaced paths. Slice 01 MUST run `flutter build windows` as a hard gate;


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


## PARENT CONCEPT (Batch Workspace UI and Top Action Bar):
# Concept: Batch Workspace UI & Top Action Bar

## Scope
Defines the main application window/screen for **Baskeet - Batch Video Trimming and Labelling**:
1. **Startup Multi-Video Picker**: Automatically triggered via `addPostFrameCallback` on first launch; accepts video files only. If dismissed, renders an empty-state call-to-action ("Pick Videos").
2. **Top Header Bar**:
   - **Save** button (primary CTA) placed directly beside the **"Merge Videos"** checkbox/toggle.
   - **Save Folder Indicator & "Change Folder" Button**: Displays the currently remembered destination folder (persisted across app launches) and lets the user switch to a new folder at any time; if none is set yet, clicking Save prompts the folder picker once and remembers it for future runs.
   - Directly below (enabled ONLY when `Merge Videos` is unchecked): **"Create new copies"** checkbox (checked = save new trimmed+labeled files into the remembered save folder; unchecked = modify original files in place with confirmation).
3. **Virtualized Row List (`ListView.builder`)**:
   - **Top Row**: Large auto-playing video preview + Start/End range slider with left/right selected timestamps + live playhead timestamp slid


# CURRENT PLAN: End-to-End Windows Verification, Real Video Smoke Tests and iOS Checklist

# Implementation Plan: 08 — End-to-End Windows Verification, Real Video Smoke Tests & iOS Checklist

## Objective
Run full end-to-end verification of the compiled Windows application and real FFmpeg rendering pipeline (using real video clips copied into a temporary workspace), verify `flutter analyze`, `flutter test`, and `flutter build windows --release`, and document the macOS/iOS build & signing checklist in `README.md`.

## Exact Tasks
1. Create `test/integration/end_to_end_pipeline_test.dart`:
   - Copies 2 real short MP4 test clips into a temp directory (never modifying source files).
   - Executes `BatchExportService` with `OverlayRenderer` + `ProcessFfmpegBackend` across **all 3 save modes**:
     1. **Merge Mode** (reversed sequence indices `2, 1`, distinct trim slices `[1s..4s]` and `[0.5s..3.5s]`, distinct two-box labels) → verifies via `ffprobe` that merged MP4 exists, has `h264` + `aac` streams, duration matches ~`6.0s` (within `±0.5s`), and zero leftover temp files exist.
     2. **Individual + Create New Copies** → verifies 2 new `_trimmed_labeled.mp4` files are created with trimmed durations while original files remain byte-identical.
     3. **Individual + Modify Originals** → verifies originals are atomically replaced with trimmed durations and zero `.bak` or `.tmp` files remain.
2. Run full project verification gates:
   - `flutter analyze` (0 issues)
   - `flutter test` (100% pass across all unit, widget, and integration tests)
   - `flutter build windows --release` (succeeds cleanly inside the exact spaced directory path)
3. Write `README.md` documenting:
   - Windows run/build commands.
   - iOS macOS/Xcode build & signing steps (`IPHONEOS_DEPLOYMENT_TARGET = 15.0`, SPM/CocoaPods verification, `PHPicker` + `Gal` Photos permission verification, physical iPhone 10-bit HDR HEVC test checklist).

## Verification Commands
```powershell
flutter analyze
flutter test
flutter build windows --release
```

## Acceptance Criteria
- `flutter analyze` exits with `0` warnings/errors.
- `flutter test` passes 100% of unit, widget, and real-FFmpeg end-to-end tests.
- `flutter build windows --release` produces a runnable `build\windows\x64\runner\Release\baskeet.exe` with zero leftover temporary render directories.
