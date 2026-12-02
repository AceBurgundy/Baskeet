---
id: 08-integration-verification-and-platform-polish
title: End-to-End Windows Verification, Real Video Smoke Tests and iOS Checklist
type: implementation
status: verified
revision: 1
parent: batch-workspace-ui
children: []
depends_on:
  - 07-main-workspace-ui-and-file-picker
used_by: []
implements:
  - ADR-001
  - ADR-002
  - ADR-003
requires_architecture:
  - system-architecture
requires_concepts:
  - batch-workspace-ui
touches:
  - test/integration/end_to_end_pipeline_test.dart
  - README.md
priority: 6
complexity: medium
reusable: false
tests_required: true
context_policy:
  target_tokens: 5500
  max_tokens: 8500
almanac_requirements: []
---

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
