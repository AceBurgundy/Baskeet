---
plan_id: 04-ffmpeg-filtergraph-and-backend
plan_revision: 1
status: verified
changed_files: []
created_files:
  - lib/models/media_probe_info.dart
  - lib/services/ffmpeg_command_builder.dart
  - lib/services/video_processing_backend.dart
  - lib/services/ffmpeg_kit_backend.dart
  - lib/services/process_ffmpeg_backend.dart
  - test/services/ffmpeg_command_builder_test.dart
unplanned_files: []
verification:
  commands_run:
    - "flutter test test/services/ffmpeg_command_builder_test.dart"
    - "flutter analyze"
  exit_code: 0
  passed: true
  output_summary: "All 5 filtergraph, rotation, silent-audio anullsrc, ultra-short clip transition clamping, and concat escaping tests passed."
deviations: []
issues: []
discovered_facts:
  - "Used overlay=eof_action=pass:shortest=0 paired with -loop 1 -t <effectiveLabelSec> (matching merge_work_videos.py) so 3.5s intro overlays never truncate longer videos."
notes: "Implemented pure-Dart FfmpegCommandBuilder, MediaProbeInfo, VideoProcessingBackend, FfmpegKitBackend, and ProcessFfmpegBackend."
---

# Execution Summary
Implemented `MediaProbeInfo` (with 90°/270° rotation swap and 10-bit HDR detection), pure-Dart `FfmpegCommandBuilder` (input seeking `-ss`/`-t` before `-i`, `setpts=PTS-STARTPTS`, silent `anullsrc` synthesis, two-box PNG overlay compositing, sequential `0.40s` black-blur transitions, and concat list escaping), `FfmpegKitBackend`, and `ProcessFfmpegBackend`.
