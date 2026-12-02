---
id: 07-main-workspace-ui-and-file-picker
title: Main Workspace Screen, Startup Multi-Video Picker, Persistent Save Folder UI and Row Cards
type: implementation
status: verified
revision: 2
parent: batch-workspace-ui
children: []
depends_on:
  - 05-bounded-player-pool-and-trim-controls
  - 06-batch-export-orchestrator
used_by:
  - 08-integration-verification-and-platform-polish
implements:
  - ADR-003
  - ADR-005
requires_architecture:
  - system-architecture
requires_concepts:
  - batch-workspace-ui
touches:
  - lib/services/video_picker_service.dart
  - lib/ui/widgets/video_metadata_inputs.dart
  - lib/ui/widgets/video_batch_row_card.dart
  - lib/ui/widgets/export_progress_dialog.dart
  - lib/ui/screens/batch_editor_screen.dart
  - lib/app.dart
  - lib/main.dart
  - test/ui/batch_editor_screen_test.dart
priority: 5
complexity: high
reusable: false
tests_required: true
context_policy:
  target_tokens: 6500
  max_tokens: 10000
almanac_requirements:
  - package: file_picker
    symbol: FilePicker.pickFiles
    purpose: Multi-video file picker on startup and Add Videos button (v13.4.1 static API)
  - package: file_picker
    symbol: FilePicker.pickDirectory
    purpose: Folder picker for choosing and changing the remembered save destination
---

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
