# IMPLEMENTATION PACKET: 05-bounded-player-pool-and-trim-controls
**Revision**: 1 | **Generated**: 2026-12-01T13:16:16.411879+00:00
**Estimated Tokens**: ~2778 / Budget: 8000

---
## CONTEXT PROVENANCE
- Tier 4 [05-bounded-player-pool-and-trim-controls.md]: Target contract
- Tier 0 [system-architecture.md]: Global invariants
- Tier 1 [system-architecture.md]: Required architecture
- Tier 1 [ADR-001.md]: Implements ADR-001
- Tier 1 [ADR-005.md]: Implements ADR-005
- Tier 2 [video-playback-trimming.md]: Enclosing concept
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


## ADR ADR-005: Maintain a bounded LRU VideoPlayerPool (max 2-3 active Windows players, 1-2 iOS) with cached thumbnails for inactive rows, paired with a drag-guarded playhead slider and range trim slider looping within [trimStart, trimEnd].

# ADR-005: Bounded VideoPlayerPool & Dual-Slider UX

## Decision
1. **Bounded Player Pool**:
   - Creating one native video decoder per row in a 20+ video batch exhausts GPU textures and crashes iOS.
   - `VideoPlayerPool` caps concurrent active players (`3` on Windows, `2` on iOS). Rows entering the viewport (or tapped by the user) acquire a player slot; least-recently-used off-screen players are paused/evicted and replaced with a cached thumbnail frame.
   - Players auto-play muted (with per-row mute/unmute toggle) so multiple visible rows do not clash audio while satisfying automatic playback.
2. **Dual-Slider Navigation Contract**:
   - **Start/End Trim RangeSlider**: Left label displays formatted `trimStart` (`MM:SS.t`), right label displays formatted `trimEnd`. Enforces minimum gap `>= 0.20s`. Dragging a thumb seeks the preview frame to that boundary.
   - **Timestamp Playhead Slider**: Tracks live playback position across `[0, duration]` (with visual highlight of `[trimStart, tr


## PARENT CONCEPT (Video Playback Pool and Dual-Slider Trimming):
# Concept: Video Playback Pool & Dual-Slider Trimming

## Scope
Provides smooth, memory-bounded automatic video playback and precise start/end trimming for every row in the batch list:
1. **Bounded `VideoPlayerPool`**: Caps active native players (`3` on Windows, `2` on iOS). Off-screen rows evict gracefully and show a cached thumbnail frame so batches of 20–50+ videos stay responsive.
2. **Automatic Playback & Looping**: Visible rows auto-play muted (with a per-row Play/Pause and Mute toggle) and loop continuously between `[trimStart, trimEnd]`.
3. **Start/End Trim RangeSlider**:
   - Displays formatted `trimStart` timestamp on the left and formatted `trimEnd` timestamp on the right.
   - Enforces a minimum trimmed span of `0.20s`.
   - Dragging either thumb seeks the video frame to that timestamp for instant visual alignment.
4. **Playhead Timestamp Slider**:
   - Independent slider tracking live playback position across the clip duration.
   - Drag-guarded (`_isScrubbing`) so live stream updates never fight user dragging.
5. **Live Overlay Preview**: Displays a Flutter-rendered mirror of the borderless two-box top-left label over the video surface as the user types.


## ALMANAC PACKAGE REQUIREMENTS:
- media_kit_video: Video (Hardware-accelerated embedded video surface widget (or VideoPlayer if ADR-001 fvp fallback triggered))


# CURRENT PLAN: Bounded VideoPlayerPool, Auto-Play Preview and Dual-Slider Trim Controls

# Implementation Plan: 05 — Bounded VideoPlayerPool, Auto-Play Preview & Dual-Slider Trim Controls

## Objective
Build the **Top Row** of each video card: a bounded LRU `VideoPlayerPool` (preventing memory/GPU exhaustion across large batches), auto-playing video preview looping strictly within `[trimStart, trimEnd]`, live Flutter preview of the borderless two-box label overlay, a Start/End trim `RangeSlider` flanked by selected left/right timestamps, and an independent drag-guarded playhead timestamp `Slider`.

## Exact Specification
1. `lib/services/video_player_pool.dart`:
   - Caps concurrent active native players (`maxActive = Platform.isIOS ? 2 : 3`).
   - `acquire(String itemId, String filePath)` returns a `PooledPlayerHandle` (auto-plays muted by default; evicts least-recently-used handle cleanly via async `dispose()` without race conditions).
   - Exposes `release(String itemId)` and `disposeAll()` (called on screen dispose AND before FFmpeg overwrite mode on Windows so file locks are released!).
2. `lib/ui/widgets/live_overlay_preview.dart`:
   - `IgnorePointer` top-left visual mirror of `OverlayRenderer` using `GoogleSans` (borderless `rgba(0,0,0,185)` boxes, 1-gap spacing, reduced radius) scaled proportionally to the preview viewport height so the user sees live changes as they type Main Category and Step.
3. `lib/ui/widgets/trim_and_playhead_sliders.dart`:
   - **Row A — Start/End Trim RangeSlider**:
     - Left `Text`: formatted `trimStart` (`MM:SS.t`, monospace tabular figures).
     - Center `RangeSlider(min: 0, max: durationMs, values: RangeValues(trimStartMs, trimEndMs))` enforcing `end - start >= 200ms`.
     - Right `Text`: formatted `trimEnd` (`MM:SS.t`, monospace tabular figures).
     - Dragging either thumb invokes `onTrimChanged(start, end)` and `onSeekPreview(activeThumbTime)` for immediate frame feedback.
   - **Row B — Playhead Timestamp Slider**:
     - Left: Play/Pause icon button + Mute/Unmute icon button + current timestamp readout (`MM:SS.t`).
     - Center `Slider(min: 0, max: durationMs, value: clampedPositionMs)` with drag guard (`onChangeStart` sets `_isScrubbing = true`, `onChanged` updates local preview pos + debounced seek, `onChangeEnd` commits seek and clears `_isScrubbing`).
     - Right: total trimmed length badge (`Cut: MM:SS.t`).
4. `lib/ui/widgets/video_preview_card.dart`:
   - Large 16:9 (aspect-adaptive, min height `260px` on Windows, `210px` on iOS) preview container combining the active pooled video widget (or tap-to-activate thumbnail when evicted), `LiveOverlayPreview`, and `TrimAndPlayheadSliders`.
   - Subscribes to playback `position` stream: whenever `!_isScrubbing && position >= trimEnd`, automatically seeks back to `trimStart` to loop the trimmed region seamlessly.

## Verification Commands
```powershell
flutter test test/ui/trim_and_playhead_sliders_test.dart
flutter analyze
```

## Acceptance Criteria
- Widget tests verify left/right trim timestamps update dynamically on `RangeSlider` changes, `>= 0.20s` minimum span is enforced, playhead scrubber drag guard prevents external position updates from fighting user drags, and `LiveOverlayPreview` renders 0, 1, or 2 borderless boxes accurately.
