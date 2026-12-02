# IMPLEMENTATION PACKET: 01-flutter-scaffold-and-build-gate
**Revision**: 2 | **Generated**: 2026-12-01T13:16:05.726729+00:00
**Estimated Tokens**: ~3578 / Budget: 8000

---
## CONTEXT PROVENANCE
- Tier 4 [01-flutter-scaffold-and-build-gate.md]: Target contract
- Tier 0 [system-architecture.md]: Global invariants
- Tier 1 [system-architecture.md]: Required architecture
- Tier 1 [ADR-001.md]: Implements ADR-001
- Tier 1 [ADR-002.md]: Implements ADR-002
- Tier 1 [ADR-003.md]: Implements ADR-003
- Tier 1 [ADR-004.md]: Implements ADR-004
- Tier 2 [batch-workspace-ui.md]: Enclosing concept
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


## ALMANAC PACKAGE REQUIREMENTS:
- file_picker: FilePicker.pickDirectory (Cross-platform Windows + iOS directory picker for persistent default save folder)
- shared_preferences: SharedPreferences.getInstance (Persist remembered save directory across app launches until changed)
- media_kit_video: VideoController (Hardware-accelerated video playback (v2.0.1+ mandatory on Flutter >=3.38))
- ffmpeg_kit_flutter_new_min_gpl: FFmpegKit.executeWithArgumentsAsync (Embedded FFmpeg/FFprobe execution with libx264 (or LGPL _min per Q-001))


# CURRENT PLAN: Flutter Project Scaffold, Fonts, Platform Config and Windows Build Gate

# Implementation Plan: 01 — Flutter Project Scaffold, Fonts, Platform Config & Windows Build Gate

## Objective
Scaffold the Flutter Windows/iOS project `baskeet` inside `D:\Documents\Programming\Frameworks\Flutter\projects\Baskeet - Batch Video Trimming and Labelling`, bundle lightweight static Google Sans fonts, configure Windows display title, iOS 15.0 deployment target + persistent folder bookmarking channel, and pass the **hard Phase-1 Windows native build gate** inside the spaced directory path.

## Exact Tasks
1. Run `flutter create --project-name baskeet --platforms=windows,ios .` inside `D:\Documents\Programming\Frameworks\Flutter\projects\Baskeet - Batch Video Trimming and Labelling` (preserving `plans/` and `.deep-plan/`).
2. Copy lightweight static TTF fonts (`GoogleSans-Regular.ttf`, `GoogleSans-Medium.ttf`, `GoogleSans-Bold.ttf`, ~118 KB each) from `D:\Documents\Programming\Frameworks\Flutter\projects\quick_gallery\assets\fonts\` into `assets/fonts/` and register font family `GoogleSans` in `pubspec.yaml`.
3. Configure `pubspec.yaml` (`environment: sdk: ^3.12.2`):
   - `provider: ^6.1.5+1`
   - `file_picker: ^13.4.1`
   - `shared_preferences: ^2.5.5`
   - `path: ^1.9.1`
   - `path_provider: ^2.1.6`
   - `gal: ^3.0.1`
   - `ffmpeg_kit_flutter_new_min_gpl: ^3.0.0` (or `ffmpeg_kit_flutter_new_min: ^4.0.0` if Q-001 chooses App Store LGPL)
   - Playback stack: `media_kit: ^1.2.6`, `media_kit_video: ^2.0.1`, `media_kit_libs_windows_video: ^1.0.11`, `media_kit_libs_ios_video: ^1.1.4`
   - Optional desktop window sizing: `window_manager: ^0.5.2` (strictly NOT `0.7.x`)
   - Dev: `flutter_lints: ^6.0.0`
4. Configure Windows display title (`"Baskeet - Batch Video Trimming and Labelling"`) in `windows/runner/main.cpp` and `windows/runner/Runner.rc`.
5. Configure iOS:
   - `ios/Podfile`: `platform :ios, '15.0'`
   - `ios/Runner.xcodeproj/project.pbxproj`: `IPHONEOS_DEPLOYMENT_TARGET = 15.0`
   - `ios/Runner/Info.plist`: `CFBundleDisplayName` = `Baskeet`, `CFBundleName` = `Baskeet - Batch Video Trimming and Labelling`, `NSPhotoLibraryUsageDescription`, `NSPhotoLibraryAddUsageDescription`, `UIFileSharingEnabled = true`, `LSSupportsOpeningDocumentsInPlace = true`.
   - `ios/Runner/AppDelegate.swift`: Register lightweight `FlutterMethodChannel(name: "baskeet/bookmarks")` implementing `saveFolderBookmark(path)`, `resolveFolderBookmark()`, and `stopAccessingFolder()` using `URL.bookmarkData()` + `startAccessingSecurityScopedResource()` so the user's picked folder remains writable across iOS app restarts.
6. **Hard Build Gate (ADR-001 Contingency)**:
   - Run `flutter pub get` and `flutter build windows --debug`.
   - **Failure Mode Handling**: If `media_kit_libs_windows_video-1.0.11/windows/CMakeLists.txt` fails due to spaces in `Baskeet - Batch Video Trimming and Labelling` (`\"${LIBMPV_ARCHIVE}\"` / `xcopy` error), immediately swap the playback dependencies in `pubspec.yaml` to `video_player: ^2.14.1` + `fvp: ^0.40.0` and re-run `flutter build windows --debug` until exit code `0`.

## Verification Commands
```powershell
flutter pub get
flutter analyze
flutter build windows --debug
```

## Acceptance Criteria
- `flutter build windows --debug` succeeds with exit code `0` inside the exact spaced directory path.
- `shared_preferences: ^2.5.5` is resolved and `assets/fonts/GoogleSans-{Regular,Medium,Bold}.ttf` are registered.
- `ios/Podfile` and `project.pbxproj` declare iOS `15.0` deployment target, and `ios/Runner/AppDelegate.swift` implements `baskeet/bookmarks`.
