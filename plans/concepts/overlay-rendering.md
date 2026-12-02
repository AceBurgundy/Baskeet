---
id: overlay-rendering
title: Borderless Two-Box Overlay PNG Rendering
type: concept
status: proposed
revision: 1
depends_on: []
touches: []
---

# Concept: Borderless Two-Box Overlay PNG Rendering

## Scope
Generates crisp, resolution-independent top-left label overlays as transparent RGBA PNGs using Flutter's `dart:ui` canvas (2× supersampled and downscaled with `FilterQuality.high`), matching the finalized BoyGatas style:
- **Font**: Bundled static Google Sans TTFs (`assets/fonts/GoogleSans-{Regular,Medium,Bold}.ttf`).
- **Box 1 (Main Job Category)**: Larger bold white text (`max(22, round(h * 0.045))`) inside a borderless dark semi-opaque rounded box (`rgba(0,0,0,185)`, corner radius `14%` of box height, min `6px`).
- **Box 2 (Step)**: Smaller text (`max(15, round(h * 0.030))`) in its own separate borderless dark semi-opaque rounded box directly below Box 1 with `max(8, round(h * 0.008))` vertical gap (1-gap spacing), left-aligned, corner radius `14%` of step box height (min `5px`).
- **No White Border**: Strictly borderless boxes.
- **Wrapping & Null Safety**: Clamps text width to `frameW - 2*marginX - 2*padX` so portrait `1080x1920` clips never overflow. Handles all 4 combinations of empty/non-empty Main and Step cleanly (returning `null` when both are empty).
