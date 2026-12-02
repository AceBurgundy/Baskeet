---
id: 06-batch-export-orchestrator
title: Batch Export Service for Sequenced Merge and Individual Copy/Overwrite Modes
type: implementation
status: verified
revision: 2
parent: video-processing-export
children: []
depends_on:
  - 04-ffmpeg-filtergraph-and-backend
used_by:
  - 07-main-workspace-ui-and-file-picker
implements:
  - ADR-002
  - ADR-003
requires_architecture:
  - system-architecture
requires_concepts:
  - video-processing-export
touches:
  - lib/services/ios_export_service.dart
  - lib/services/batch_export_service.dart
  - test/services/batch_export_service_test.dart
priority: 4
complexity: high
reusable: false
tests_required: true
context_policy:
  target_tokens: 6000
  max_tokens: 9500
almanac_requirements:
  - package: gal
    symbol: Gal.putVideo
    purpose: Optional secondary save to iOS Photos Library by file path without RAM buffering
  - package: path_provider
    symbol: getTemporaryDirectory
    purpose: Isolated per-job temp directory for intermediate segments and overlay PNGs
---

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
