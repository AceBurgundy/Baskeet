/**
 * Navigation item specification: Overview & Tenets.
 */
window.DOCUMENTATION_ITEMS = window.DOCUMENTATION_ITEMS || {};
window.DOCUMENTATION_ITEMS["data/navigation-items/overview-and-tenets.js"] = {
  "item_title": "Overview & Tenets",
  "icon_name": "dashboard",
  "header_container": {
    "title": "Overview & Architectural Tenets",
    "description": "Why Baskeet exists, the non-negotiable engineering invariants governing every layer, and how the batch trimming, two-box labelling, and sequenced merging studio works across Windows and iOS.",
    "badge_list": [
      { "icon_name": "devices", "badge_label": "Windows & iOS 15+" },
      { "icon_name": "code", "badge_label": "Flutter 3.44.6" },
      { "icon_name": "science", "badge_label": "37 Automated Tests" },
      { "icon_name": "verified", "badge_label": "MPL-2.0" }
    ],
    "mockup_card": {
      "mockup_title": "Core Modes",
      "mockup_options": [
        "1. Batch Inline Trim & Label",
        "2. Sequenced Merge with Blur Cuts",
        "3. Individual Copies or In-Place Edit"
      ],
      "mockup_action_buttons": ["Save", "Merge Videos"],
      "mockup_image_path": "assets/icon.png"
    }
  },
  "tab_list": [
    {
      "tab_title": "Concepts",
      "icon_name": "dashboard",
      "section_blocks": [
        {
          "heading_title": "Mission & Design Philosophy",
          "block_type": "paragraph",
          "paragraph_text": "Baskeet — Batch Video Trimming and Labelling eliminates the slow, repetitive overhead of opening full NLE timelines just to trim rough camera footage, stamp standardized top-left task banners, and assemble daily proof-of-work compilations. Immediately on launch, Baskeet opens a video-only multi-file picker and lays out every clip in a virtualized single-column workspace where playback, trimming, labelling, and sequence ordering happen in one pass."
        },
        {
          "heading_title": "Brand Identity",
          "block_type": "image",
          "image_path": "assets/icon.png",
          "alt_text": "Baskeet minimalist obsidian and emerald video trimming and two-box label icon",
          "caption_text": "Figure 1: Baskeet minimalist icon symbolizing start/end trim brackets and the two-box top-left overlay."
        },
        {
          "heading_title": "Non-Negotiable Engineering Invariants",
          "block_type": "diamond_list",
          "diamond_items": [
            {
              "highlighted_prefix": "Zero RAM-Buffered Video Exports:",
              "item_description": "Never calls FilePicker.saveFile() (which loads entire videos into Dart Uint8List RAM and OOM-crashes iOS). FFmpeg streams directly to disk paths inside the remembered output directory."
            },
            {
              "highlighted_prefix": "Bounded Playback Pool:",
              "item_description": "VideoPlayerPool caps concurrent native video decoders (3 on Windows, 2 on iOS) and evicts off-screen rows cleanly so batches of 20–50+ videos remain fluid."
            },
            {
              "highlighted_prefix": "Remembered Save Folder Persistence:",
              "item_description": "Default saves prompt FilePicker.pickDirectory() once and persist across restarts via SharedPreferences plus iOS security-scoped folder bookmarks until the user chooses another folder."
            },
            {
              "highlighted_prefix": "Guaranteed Temp Cleanup:",
              "item_description": "Every export job isolates intermediate segments and overlay PNGs in a per-job temp directory deleted inside a finally block on success, error, or cancellation."
            },
            {
              "highlighted_prefix": "Pure Testable Filtergraphs:",
              "item_description": "FfmpegCommandBuilder is pure Dart behind VideoProcessingBackend, enabling deterministic unit tests alongside real-FFmpeg end-to-end verification."
            }
          ]
        }
      ]
    },
    {
      "tab_title": "Architecture",
      "icon_name": "memory",
      "section_blocks": [
        {
          "heading_title": "Layered Module Map",
          "block_type": "table",
          "table_headers": ["Layer", "Directory / Files", "Primary Responsibility"],
          "table_rows": [
            ["Domain Models", "lib/models/*.dart", "Immutable VideoItemModel, ExportOptions, MediaProbeInfo, and BatchJobProgress"],
            ["Reactive State", "lib/state/batch_editor_controller.dart", "Batch list, trim clamping (>= 0.20s), merge index validation, and saved folder state"],
            ["Media & Export Services", "lib/services/*.dart", "OverlayRenderer, FfmpegCommandBuilder, BatchExportService, VideoPlayerPool, VideoPickerService, SaveLocationRepository"],
            ["Presentation UI", "lib/ui/screens & lib/ui/widgets", "BatchEditorScreen, VideoBatchRowCard, VideoPreviewCard, TrimAndPlayheadSliders, VideoMetadataInputs"],
            ["Platform Bridges", "windows/ & ios/Runner/AppDelegate.swift", "Windows Win32 runner (1360x860), iOS 15.0 Podfile/Info.plist, and baskeet/bookmarks MethodChannel"]
          ]
        }
      ]
    }
  ]
};
