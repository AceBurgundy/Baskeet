---
id: 03-two-box-overlay-renderer
title: Borderless Two-Box Overlay PNG Renderer via dart:ui
type: implementation
status: verified
revision: 1
parent: overlay-rendering
children: []
depends_on:
  - 01-flutter-scaffold-and-build-gate
used_by:
  - 04-ffmpeg-filtergraph-and-backend
implements:
  - ADR-004
requires_architecture:
  - system-architecture
requires_concepts:
  - overlay-rendering
touches:
  - lib/services/overlay_renderer.dart
  - test/services/overlay_renderer_test.dart
priority: 2
complexity: medium
reusable: true
tests_required: true
context_policy:
  target_tokens: 4500
  max_tokens: 7500
almanac_requirements: []
---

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
