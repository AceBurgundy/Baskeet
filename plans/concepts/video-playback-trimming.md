---
id: video-playback-trimming
title: Video Playback Pool and Dual-Slider Trimming
type: concept
status: proposed
revision: 1
depends_on: []
touches: []
---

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
