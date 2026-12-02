---
id: 05-bounded-player-pool-and-trim-controls
title: Bounded VideoPlayerPool, Auto-Play Preview and Dual-Slider Trim Controls
type: implementation
status: verified
revision: 1
parent: video-playback-trimming
children: []
depends_on:
  - 02-domain-models-and-batch-state
used_by:
  - 07-main-workspace-ui-and-file-picker
implements:
  - ADR-001
  - ADR-005
requires_architecture:
  - system-architecture
requires_concepts:
  - video-playback-trimming
touches:
  - lib/services/video_player_pool.dart
  - lib/ui/widgets/live_overlay_preview.dart
  - lib/ui/widgets/trim_and_playhead_sliders.dart
  - lib/ui/widgets/video_preview_card.dart
  - test/ui/trim_and_playhead_sliders_test.dart
priority: 3
complexity: high
reusable: false
tests_required: true
context_policy:
  target_tokens: 6000
  max_tokens: 9500
almanac_requirements:
  - package: media_kit_video
    symbol: Video
    purpose: Hardware-accelerated embedded video surface widget (or VideoPlayer if ADR-001 fvp fallback triggered)
---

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
