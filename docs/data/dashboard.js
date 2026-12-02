/**
 * Navigation item specification: Dashboard Landing Page for Baskeet.
 */
window.DOCUMENTATION_ITEMS = window.DOCUMENTATION_ITEMS || {};
window.DOCUMENTATION_ITEMS["data/dashboard.js"] = {
  "item_title": "Dashboard",
  "icon_name": "dashboard",
  "header_container": {
    "title": "Baskeet — Batch Video Trimming & Labelling",
    "description": "Cross-platform Flutter desktop and mobile studio for Windows and iOS. Trim dozens of clips inline with dual-slider precision, burn borderless two-box Google Sans labels, and export individually or as one smoothly transitioned compilation straight to your remembered save folder.",
    "badge_list": [
      { "icon_name": "devices", "badge_label": "Windows & iOS 15+" },
      { "icon_name": "code", "badge_label": "Flutter >= 3.44.6" },
      { "icon_name": "terminal", "badge_label": "Dart >= 3.12.2" },
      { "icon_name": "verified", "badge_label": "MPL-2.0 License" }
    ],
    "banner_image": { "image_path": "assets/icon.png", "shrink": true },
    "mockup_card": { "image_path": "assets/icon.png", "shrink": true }
  },
  "tab_list": [
    {
      "tab_title": "Dashboard",
      "icon_name": "dashboard",
      "section_blocks": [
        {
          "heading_title": "Explore Core Capabilities",
          "block_type": "cards_container",
          "description": "Discover the three primary subsystems powering Baskeet's batch video workflow.",
          "layout_type": "three_cards",
          "cards": [
            {
              "title": "Auto-Play & Dual-Slider Trimming",
              "description": "Bounded VideoPlayerPool loops each clip within [trimStart, trimEnd] with left/right thumb timestamps and a drag-guarded playhead scrubber.",
              "label": "Playback & Trim",
              "link": "data/navigation-items/video-playback-and-trimming.js"
            },
            {
              "title": "Borderless Two-Box Overlay Engine",
              "description": "2x supersampled dart:ui PNG renderer with bundled Google Sans fonts, 1-gap vertical spacing, reduced corner radius, and zero white borders.",
              "label": "Label Renderer",
              "link": "data/navigation-items/two-box-overlay-engine.js"
            },
            {
              "title": "Batch Export & Remembered Folder",
              "description": "Merge Videos in sequence or save individual copies/in-place overwrites into a folder remembered across restarts until changed.",
              "label": "Export & Memory",
              "link": "data/navigation-items/batch-export-and-persistence.js"
            }
          ]
        },
        {
          "heading_title": "Architecture & Engineering Pillars",
          "block_type": "cards_container",
          "description": "Built on immutable Dart models, pure FFmpeg filtergraph builders, and platform-safe streaming disk I/O.",
          "layout_type": "five_cards",
          "cards": [
            {
              "title": "Overview & Core Tenets",
              "description": "Zero-RAM-buffering exports, startup multi-video picking, and guaranteed per-job temp directory cleanup.",
              "label": "Tenets",
              "link": "data/navigation-items/overview-and-tenets.js"
            },
            {
              "title": "FFmpeg Pipeline & Transitions",
              "description": "Input seeking, PTS normalization, 0.80s sequential black-blur + audio fades, silent clip anullsrc synthesis, and stream-copy concat.",
              "label": "FFmpeg Engine",
              "link": "data/navigation-items/ffmpeg-pipeline-and-transitions.js"
            },
            {
              "title": "Windows & iOS 15+ Support",
              "description": "Inno Setup 6 Windows x64 installer, FVP native playback, iOS security-scoped folder bookmarks, and Photos export via Gal.",
              "label": "Platforms",
              "link": "data/navigation-items/platform-support-windows-ios.js"
            },
            {
              "title": "State & Domain Models API",
              "description": "Complete reference for BatchEditorController, VideoItemModel, ExportOptions, and BatchJobProgress.",
              "label": "API Reference",
              "link": "data/navigation-items/state-and-models-api.js"
            },
            {
              "title": "Services & Backend API",
              "description": "Method signatures for OverlayRenderer, FfmpegCommandBuilder, BatchExportService, and SaveLocationRepository.",
              "label": "API Reference",
              "link": "data/navigation-items/services-api-reference.js"
            }
          ]
        },
        {
          "heading_title": "Get Started in Minutes",
          "block_type": "cards_container",
          "description": "Install Baskeet via the Windows setup wizard or run from source with 37 automated unit, widget, and FFmpeg integration tests.",
          "layout_type": "two_cards",
          "cards": [
            {
              "title": "Installation & System Setup",
              "description": "Download Baskeet_Setup_v1.0.0.exe from GitHub Releases or configure Flutter, FFmpeg, and Xcode prerequisites.",
              "label": "Setup Guide",
              "link": "data/navigation-items/installation-and-setup.js"
            },
            {
              "title": "Quickstart & Batch Workflows",
              "description": "Step-by-step walkthrough from multi-video startup picker to sequenced Merge or Individual Copy/Overwrite export.",
              "label": "Quickstart",
              "link": "data/navigation-items/quickstart-and-usage.js"
            }
          ]
        }
      ]
    }
  ]
};
