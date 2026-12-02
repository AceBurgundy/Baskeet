# IMPLEMENTATION PACKET: 03-two-box-overlay-renderer
**Revision**: 1 | **Generated**: 2026-12-01T13:16:12.133913+00:00
**Estimated Tokens**: ~2325 / Budget: 8000

---
## CONTEXT PROVENANCE
- Tier 4 [03-two-box-overlay-renderer.md]: Target contract
- Tier 0 [system-architecture.md]: Global invariants
- Tier 1 [system-architecture.md]: Required architecture
- Tier 1 [ADR-004.md]: Implements ADR-004
- Tier 2 [overlay-rendering.md]: Enclosing concept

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


## PARENT CONCEPT (Borderless Two-Box Overlay PNG Rendering):
# Concept: Borderless Two-Box Overlay PNG Rendering

## Scope
Generates crisp, resolution-independent top-left label overlays as transparent RGBA PNGs using Flutter's `dart:ui` canvas (2× supersampled and downscaled with `FilterQuality.high`), matching the finalized BoyGatas style:
- **Font**: Bundled static Google Sans TTFs (`assets/fonts/GoogleSans-{Regular,Medium,Bold}.ttf`).
- **Box 1 (Main Job Category)**: Larger bold white text (`max(22, round(h * 0.045))`) inside a borderless dark semi-opaque rounded box (`rgba(0,0,0,185)`, corner radius `14%` of box height, min `6px`).
- **Box 2 (Step)**: Smaller text (`max(15, round(h * 0.030))`) in its own separate borderless dark semi-opaque rounded box directly below Box 1 with `max(8, round(h * 0.008))` vertical gap (1-gap spacing), left-aligned, corner radius `14%` of step box height (min `5px`).
- **No White Border**: Strictly borderless boxes.
- **Wrapping & Null Safety**: Clamps text width to `frameW - 2*marginX - 2*padX` so portrait `1080x1920` clips never overflow. Handles all 4 combinations of empty/non-empty Main and Step cleanly (returning `null` when both are empty).


# CURRENT PLAN: Borderless Two-Box Overlay PNG Renderer via dart:ui

# Implementation Plan: 03 — Borderless Two-Box Overlay PNG Renderer (`dart:ui`)

## Objective
Implement `OverlayRenderer` to produce crisp 2× supersampled borderless RGBA PNGs (plus exact `(marginX, marginY)` coordinates) matching the finalized two-box design from `merge_work_videos.py`, with max-width text wrapping for portrait/long labels.

## Exact Specification
1. Output DTO `RenderedOverlay`:
   - `Uint8List pngBytes`, `int width`, `int height`, `int marginX`, `int marginY`.
2. `Future<RenderedOverlay?> render({required int frameWidth, required int frameHeight, required String mainTitle, required String stepTitle})`:
   - Trim both inputs. If both are empty, return `null`.
   - Supersampling factor `ss = 2.0`.
   - Margins (1×): `marginX = max(24, (frameWidth * 0.030).round())`, `marginY = max(24, (frameHeight * 0.035).round())`.
   - Font family: `'GoogleSans'`.
     - Main font size (1×): `max(22, (frameHeight * 0.045).round())`, `FontWeight.w700`, color `Color(0xFFFFFFFF)`.
     - Step font size (1×): `max(15, (frameHeight * 0.030).round())`, `FontWeight.w500`, color `Color(0xF0E6E6E6)`.
   - Padding (1×):
     - Main box: `padX = max(18, (frameWidth * 0.018).round())`, `padY = max(10, (frameHeight * 0.013).round())`.
     - Step box: `padX = max(14, (frameWidth * 0.014).round())`, `padY = max(8, (frameHeight * 0.010).round())`.
   - Gap between Box 1 and Box 2 (1×): `boxGap = max(8, (frameHeight * 0.008).round())`.
   - Max text width (2×): `((frameWidth - 2 * marginX) * ss) - (2 * padX * ss)` so long strings wrap cleanly onto multiple lines and never clip off portrait (`1080x1920`) frames.
   - Borderless dark rounded rects (`Paint()..color = const Color.fromARGB(185, 0, 0, 0)..style = PaintingStyle.fill`, **strictly zero stroke/border**):
     - Main radius (2×): `max(6 * ss, mainBoxH * 0.14)`.
     - Step radius (2×): `max(5 * ss, stepBoxH * 0.14)`.
   - Handle all 4 cases:
     - Both non-empty → Box 1 at `y = 0`, Box 2 at `y = mainBoxH + boxGap`, left-aligned at `x = 0`.
     - Main only → Box 1 only.
     - Step only → Box 2 only at `y = 0`.
     - Both empty → return `null`.
   - Render at 2× via `ui.PictureRecorder`, then draw onto 1× target canvas with `FilterQuality.high` and encode `ui.ImageByteFormat.png`.

## Verification Commands
```powershell
flutter test test/services/overlay_renderer_test.dart
flutter analyze
```

## Acceptance Criteria
- Unit tests verify:
  - Both empty returns `null`.
  - Valid PNG header bytes (`89 50 4E 47`) for Main+Step, Main-only, and Step-only.
  - Two-box height > single-box height, and exact transparent gap row exists between Box 1 and Box 2 (verifying two distinct boxes with 1-gap spacing).
  - Outer pixels of box corners have no bright white border pixel (`R=255,G=255,B=255`).
  - Very long text on a `1080x1920` portrait frame wraps and produces `overlay.width <= 1080 - 2 * marginX`.
