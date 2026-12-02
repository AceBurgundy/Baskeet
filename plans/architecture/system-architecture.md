---
id: system-architecture
title: Baskeet - Batch Video Trimming and Labelling Architecture
type: architecture
status: proposed
revision: 2
invariants:
  - "Project directory is D:\\Documents\\Programming\\Frameworks\\Flutter\\projects\\Baskeet - Batch Video Trimming and Labelling with Dart package name 'baskeet', Windows title 'Baskeet - Batch Video Trimming and Labelling', and iOS deployment target 15.0 (SPM compatible)."
  - "Default save destination (for both Merge mode and Individual 'Create new copies' mode) is a user-chosen folder selected via FilePicker.pickDirectory() and persisted across app restarts via shared_preferences (plus iOS security-scoped folder bookmarking) until the user explicitly chooses another folder."
  - "Never use FilePicker.saveFile() for video exports (buffers entire file in RAM and OOMs iOS). FFmpeg must stream output directly to disk into the remembered target folder (or atomic in-place swap when modifying originals)."
  - "Startup multi-video picker must launch inside WidgetsBinding.instance.addPostFrameCallback after the root Scaffold mounts (never inside main()), accepting video files only."
  - "Video playback must use a bounded VideoPlayerPool (max 2-3 active native players on Windows, 1-2 on iOS; cached thumbnails for off-screen rows) to prevent GPU/memory exhaustion."
  - "Each video row has a Top Row (auto-playing preview looping strictly within [trimStart, trimEnd], start/end trim range slider with left/right selected timestamps, and live playhead timestamp slider) and Bottom Row (Main Job Category, Step, and Index enabled only when Merge Videos is checked)."
  - "Top bar places 'Merge Videos' beside the 'Save' button plus a 'Change Save Folder' indicator; when 'Merge Videos' is unchecked, a 'Create new copies' checkbox below is enabled (checked = write new trimmed+labeled files into remembered save folder; unchecked = modify original files in place with confirmation)."
  - "Overlays are rendered as 2x supersampled PNGs via dart:ui using bundled Google Sans fonts: two separate borderless dark semi-opaque rounded boxes (rgba 0,0,0,185, radius 14% of box height, no white border, 1-gap vertical spacing, max-width wrapping)."
  - "All temporary segments and overlay PNGs are created inside a unique per-job temp directory and deleted in a finally block to protect disk space (Drive D has ~11 GB free)."
  - "FFmpeg command generation is pure Dart behind VideoProcessingBackend so filtergraphs are 100% unit-testable without invoking native binaries."
---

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
   - `VideoProcessingBackend`: Abstract interface with `FfmpegKitBackend` (`ffmpeg_kit_flutter_new_min_gpl` or `_min`) and Windows `ProcessFfmpegBackend` (`ffmpeg.exe`/`ffprobe.exe`).
   - `BatchExportService`: Orchestrates merge mode and individual mode (writing into the remembered output folder, or atomic temp-swap overwrite when modifying originals) with guaranteed `finally` cleanup.
   - `VideoPlayerPool`: Bounded LRU playback pool managing native video controllers and thumbnail fallbacks.
4. **Presentation Layer (`lib/ui/`)**:
   - `BatchEditorScreen`: Top bar (`Save`, `Merge Videos`, remembered `Save Folder` chip + `Change Folder` button, conditional `Create new copies` below), virtualized `ListView.builder` of `VideoBatchRowCard` widgets, startup `addPostFrameCallback` picker trigger, and progress/cancel dialog.
   - `VideoPreviewCard` (Top Row) + `VideoMetadataInputs` (Bottom Row).
