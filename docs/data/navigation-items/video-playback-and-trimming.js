/**
 * Navigation item specification: Video Playback & Trimming.
 */
window.DOCUMENTATION_ITEMS = window.DOCUMENTATION_ITEMS || {};
window.DOCUMENTATION_ITEMS["data/navigation-items/video-playback-and-trimming.js"] = {
  "item_title": "Playback & Trimming",
  "icon_name": "content_cut",
  "header_container": {
    "title": "Auto-Play Pool & Dual-Slider Trimming",
    "description": "Hardware-accelerated inline video previews governed by a bounded LRU VideoPlayerPool, paired with a start/end RangeSlider and a drag-guarded playhead Slider.",
    "badge_list": [
      { "icon_name": "memory", "badge_label": "Bounded LRU Pool" },
      { "icon_name": "tune", "badge_label": "Dual Sliders" },
      { "icon_name": "loop", "badge_label": "Trim-Loop Clamping" }
    ],
    "mockup_card": {
      "mockup_title": "Top Row Controls",
      "mockup_options": [
        "Auto-playing viewport (muted default)",
        "Start / End RangeSlider + timestamps",
        "Playhead Slider + Play/Pause & Mute"
      ],
      "mockup_action_buttons": ["Play", "Mute"],
      "mockup_image_path": "assets/icon.png"
    }
  },
  "tab_list": [
    {
      "tab_title": "Concepts",
      "icon_name": "dashboard",
      "section_blocks": [
        {
          "heading_title": "Why a Bounded VideoPlayerPool Is Essential",
          "block_type": "paragraph",
          "paragraph_text": "Instantiating 25 simultaneous native video decoders in a ListView quickly exhausts GPU textures on Windows and triggers Jetsam OOM kills on iOS. VideoPlayerPool enforces a strict concurrency cap (3 active players on Windows, 2 on iOS), automatically evicting the least-recently-used off-screen player into a lightweight paused placeholder that resumes on tap."
        },
        {
          "heading_title": "Dual-Slider Interaction Contract",
          "block_type": "diamond_list",
          "diamond_items": [
            {
              "highlighted_prefix": "Start & End Trim RangeSlider:",
              "item_description": "Flanked on the left by trimStart (MM:SS.t) and on the right by trimEnd (MM:SS.t). Enforces kMinTrimSpan = 200ms and immediately seeks the video frame to whichever thumb is moving."
            },
            {
              "highlighted_prefix": "Drag-Guarded Playhead Slider:",
              "item_description": "Tracks live playback across [0, duration]. Setting _isScrubbingPlayhead during drag prevents incoming player position ticks from snapping the thumb backward."
            },
            {
              "highlighted_prefix": "Automatic Loop Clamping:",
              "item_description": "Whenever active playback reaches trimEnd (or falls before trimStart), VideoPreviewCard seeks back to trimStart so you continuously audit the exact cut."
            },
            {
              "highlighted_prefix": "Windows File-Lock Release:",
              "item_description": "Before Individual Modify-Originals mode replaces files on disk, BatchEditorScreen calls playerPool.disposeAll() so Windows releases every open file handle cleanly."
            }
          ]
        }
      ]
    },
    {
      "tab_title": "Internals",
      "icon_name": "code",
      "section_blocks": [
        {
          "heading_title": "Timestamp Formatting Helper",
          "block_type": "code_block",
          "header_label": "Dart • lib/ui/widgets/trim_and_playhead_sliders.dart",
          "language_identifier": "dart",
          "code_content": "String formatVideoTimestamp(Duration duration) {\n  final safeMs = math.max(0, duration.inMilliseconds);\n  final hours = safeMs ~/ 3600000;\n  final minutes = (safeMs % 3600000) ~/ 60000;\n  final seconds = (safeMs % 60000) ~/ 1000;\n  final tenths = (safeMs % 1000) ~/ 100;\n\n  final mm = minutes.toString().padLeft(2, '0');\n  final ss = seconds.toString().padLeft(2, '0');\n  return hours > 0\n      ? '${hours.toString().padLeft(2, '0')}:$mm:$ss.$tenths'\n      : '$mm:$ss.$tenths';\n}"
        }
      ]
    }
  ]
};
