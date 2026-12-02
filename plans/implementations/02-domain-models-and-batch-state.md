---
id: 02-domain-models-and-batch-state
title: Domain Models, Persistent Save Location Repository and Batch Editor Controller
type: implementation
status: verified
revision: 2
parent: batch-workspace-ui
children: []
depends_on:
  - 01-flutter-scaffold-and-build-gate
used_by:
  - 04-ffmpeg-filtergraph-and-backend
  - 05-bounded-player-pool-and-trim-controls
implements:
  - ADR-003
  - ADR-005
requires_architecture:
  - system-architecture
requires_concepts:
  - batch-workspace-ui
touches:
  - lib/models/video_item_model.dart
  - lib/models/export_options.dart
  - lib/models/batch_job_progress.dart
  - lib/services/save_location_repository.dart
  - lib/state/batch_editor_controller.dart
  - test/state/batch_editor_controller_test.dart
priority: 2
complexity: medium
reusable: false
tests_required: true
context_policy:
  target_tokens: 5500
  max_tokens: 8500
almanac_requirements:
  - package: provider
    symbol: ChangeNotifier
    purpose: Reactive batch state management for video list, trim bounds, labels, save flags, and remembered save folder
  - package: shared_preferences
    symbol: SharedPreferences
    purpose: Persist selected output directory across app restarts until changed by user
---

# Implementation Plan: 02 — Domain Models, Persistent Save Location Repository & Batch Editor Controller

## Objective
Create immutable domain models, `SaveLocationRepository` (persisting the user's chosen save folder across sessions until they explicitly choose another folder), and `BatchEditorController` managing the video list, per-row trim bounds, Main Job Category / Step labels, Merge Videos toggle, Merge-gated Sequence Index validation, and Individual-mode "Create new copies" state.

## Exact Contracts
1. `lib/models/video_item_model.dart`:
   - Fields: `id`, `sourcePath`, `filename`, `duration`, `trimStart`, `trimEnd`, `mainCategory`, `stepLabel`, `sequenceIndexText`, `width`, `height`, `fps`, `hasAudio`, `isProbed`, `isSandboxCopy` (true for iOS `PHPicker` temp items).
   - Constants: `kMinTrimSpan = Duration(milliseconds: 200)`.
   - Helpers: `trimmedDuration`, `parsedSequenceIndex` (`int?`), `hasOverlayText`, `copyWith(...)`.
2. `lib/models/export_options.dart`:
   - `mergeVideos` (`bool`, default `false`)
   - `createNewCopies` (`bool`, default `true` — enabled only when `!mergeVideos`)
   - `applyMergeTransitions` (`bool`, default `true`), `applyIndividualTransitions` (`bool`, default `false`), `fadeOuterBoundaries` (`bool`, default `true`), `overlayDurationSeconds` (`double?`, default `3.5`).
   - Computed `bool get usesOutputFolder => mergeVideos || createNewCopies;` (true whenever saving to the user's remembered folder rather than modifying originals in place).
3. `lib/models/batch_job_progress.dart`:
   - `currentClipIndex`, `totalClips`, `phase`, `currentFilename`, `fraction`, `errorMessage`.
4. `lib/services/save_location_repository.dart`:
   - Key: `'baskeet.saved_output_directory'`.
   - `Future<String?> loadSavedDirectory()`: loads stored path from `SharedPreferences` (and on iOS invokes `baskeet/bookmarks` `resolveFolderBookmark` first); verifies `Directory(path).existsSync()`, returning `null` if missing/revoked so the app cleanly re-prompts once.
   - `Future<void> saveDirectory(String path)`: persists `path` in `SharedPreferences` (and on iOS invokes `saveFolderBookmark(path)`).
   - `Future<void> clearDirectory()`.
5. `lib/state/batch_editor_controller.dart`:
   - Exposes `String? savedOutputDirectory` loaded on `initialize()` from `SaveLocationRepository`.
   - `Future<void> setSavedOutputDirectory(String path)`: persists via `SaveLocationRepository.saveDirectory(path)` and notifies listeners; kept across saves and app restarts until the user chooses another folder.
   - `bool get needsOutputFolderPrompt`: returns `options.usesOutputFolder && (savedOutputDirectory == null || !Directory(savedOutputDirectory!).existsSync())`.
   - `addVideos(...)`, `updateTrimRange(...)`, `updateLabels(...)`, `updateSequenceIndex(...)`, `setMergeVideos(...)`, `setCreateNewCopies(...)`, `validateForSave()`, `orderedItemsForMerge()`, `requiresOverwriteConfirmation`.

## Verification Commands
```powershell
flutter test test/state/batch_editor_controller_test.dart
flutter analyze
```

## Acceptance Criteria
- Unit tests verify:
  - `SaveLocationRepository` persists and reloads `savedOutputDirectory` across controller instances using `SharedPreferences.setMockInitialValues`, and returns `null` (triggering `needsOutputFolderPrompt == true`) when unset or if the directory was deleted on disk.
  - Once set, `needsOutputFolderPrompt` stays `false` across subsequent saves until `setSavedOutputDirectory(newDir)` is called.
  - Trim clamping (`>= 0.20s`), auto-seeding indices `1..N`, duplicate/blank index errors when Merge is ON, and `orderedItemsForMerge()` sorting all pass.
