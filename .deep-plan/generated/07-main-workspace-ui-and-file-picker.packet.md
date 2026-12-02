# IMPLEMENTATION PACKET: 07-main-workspace-ui-and-file-picker
**Revision**: 2 | **Generated**: 2026-12-01T13:16:23.311590+00:00
**Estimated Tokens**: ~3181 / Budget: 8000

---
## CONTEXT PROVENANCE
- Tier 4 [07-main-workspace-ui-and-file-picker.md]: Target contract
- Tier 0 [system-architecture.md]: Global invariants
- Tier 1 [system-architecture.md]: Required architecture
- Tier 1 [ADR-003.md]: Implements ADR-003
- Tier 1 [ADR-005.md]: Implements ADR-005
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
- file_picker: FilePicker.pickFiles (Multi-video file picker on startup and Add Videos button (v13.4.1 static API))
- file_picker: FilePicker.pickDirectory (Folder picker for choosing and changing the remembered save destination)


# CURRENT PLAN: Main Workspace Screen, Startup Multi-Video Picker, Persistent Save Folder UI and Row Cards

# Implementation Plan: 07 — Main Workspace UI, Startup Multi-Video Picker, Persistent Save Folder & Row Cards

## Objective
Assemble the complete Baskeet user interface matching every exact layout and persistence requirement:
- Multi-video-only file picker triggered automatically on launch (`addPostFrameCallback`).
- Top bar with **Save** button right beside **"Merge Videos"**, a **"Save Folder"** indicator + **"Change Folder"** button showing the remembered destination, and a **"Create new copies"** checkbox enabled below ONLY when Merge Videos is unchecked.
- Automatic first-time folder picker on Save (persisted for all future runs until the user clicks "Change Folder").
- Virtualized list of video rows with **Top Row** (large auto-playing preview + Start/End range slider with left/right timestamps + timestamp playhead slider) and **Bottom Row** (Main Job Category, Step, and Merge-gated Index input).

## Exact Specification
1. `lib/services/video_picker_service.dart`:
   - `Future<List<String>> pickVideos({bool fromFilesOnIos = false})`: calls `FilePicker.pickFiles(...)` for video files only.
   - `Future<String?> pickOutputDirectory()`: calls `FilePicker.pickDirectory()` and converts `Uri?.toFilePath()`.
2. `lib/ui/widgets/video_metadata_inputs.dart` (**Bottom Row**):
   - **Main Job Category** `TextField` (top box), **Step** `TextField` (smaller box), and **Sequence Index** numeric `TextField` (`enabled: mergeVideos`, inline red error feedback when Merge is ON and blank/duplicate).
3. `lib/ui/widgets/video_batch_row_card.dart`:
   - Combines header + **Top Row** (`VideoPreviewCard`) + **Bottom Row** (`VideoMetadataInputs`).
4. `lib/ui/widgets/export_progress_dialog.dart`:
   - Non-dismissible modal showing clip `k / N`, phase label, progress bar, and **Cancel** button.
5. `lib/ui/screens/batch_editor_screen.dart`:
   - `initState`: loads remembered `savedOutputDirectory` via `controller.initialize()`, then schedules `WidgetsBinding.instance.addPostFrameCallback((_) => _pickInitialVideos())`.
   - **Top Action Bar**:
     - Primary row: App title `"Baskeet"`, **"Add Videos"**, **"Merge Videos"** checkbox placed directly beside the primary **"Save"** button.
     - Secondary bar right below:
       - Left: **"Create new copies (uncheck to modify original files)"** checkbox — **enabled ONLY when `!controller.mergeVideos`** (disabled/locked if iOS items are non-writable `PHPicker` temp copies).
       - Right: **Save Folder indicator + `"Change Save Folder..."` button** displaying the currently remembered folder path (or `"Choose on Save"` if unset, dimmed when modifying originals in place). Clicking `"Change Save Folder..."` opens `pickOutputDirectory()` and calls `controller.setSavedOutputDirectory(chosen)` so all future saves use the new folder.
   - **Save Flow**:
     1. Run `controller.validateForSave()`. Highlight any row errors if invalid.
     2. If `controller.options.usesOutputFolder`:
        - Check `controller.needsOutputFolderPrompt`.
        - If **unset or missing on disk**: automatically open `pickOutputDirectory()` (abort cleanly if user cancels), then call `await controller.setSavedOutputDirectory(chosen)` to remember it for next time!
        - If **already remembered**: use `controller.savedOutputDirectory!` directly **without** re-opening the folder picker!
     3. Else (`!mergeVideos && !createNewCopies` — modify originals): show overwrite confirmation dialog.
     4. Show `ExportProgressDialog` and run `BatchExportService.runBatch(..., outputDirectory: controller.savedOutputDirectory, releaseFileLocks: playerPool.disposeAll)`.
     5. Show completion summary with saved path(s) (plus "Open Folder" on Windows).
6. `lib/app.dart` & `lib/main.dart`:
   - Initialize `WidgetsFlutterBinding.ensureInitialized()`, `MediaKit.ensureInitialized()` (or `fvp.registerWith()`), dark Material 3 theme with `GoogleSans`, and `ChangeNotifierProvider<BatchEditorController>`.

## Verification Commands
```powershell
flutter test test/ui/batch_editor_screen_test.dart
flutter analyze
```

## Acceptance Criteria
- Widget tests verify:
  - First click on Save (when no folder is remembered yet) invokes `pickOutputDirectory()`, persists the chosen folder, and exports there.
  - Second click on Save reuses the remembered folder **without** calling `pickOutputDirectory()` again.
  - Clicking `"Change Save Folder..."` calls `pickOutputDirectory()`, updates the displayed & persisted folder, and subsequent Saves export to the newly selected folder.
  - Toggling `"Merge Videos"` enables/disables Sequence Index inputs and inversely disables/enables `"Create new copies"`.
