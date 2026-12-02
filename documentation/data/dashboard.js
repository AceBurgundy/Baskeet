window.DOCUMENTATION_ITEMS = window.DOCUMENTATION_ITEMS || {};
window.DOCUMENTATION_ITEMS["data/dashboard.js"] = {
  "item_title": "Dashboard",
  "icon_name": "dashboard",
  "header_container": {
    "title": "Baskeet — Batch Video Trimming and Labelling",
    "description": "Cross-platform Flutter desktop and mobile studio for batch video trimming, borderless two-box Google Sans label burning, and sequenced compilation merging on Windows and iOS.",
    "badge_list": [
      { "icon_name": "devices", "badge_label": "Windows & iOS 15+" },
      { "icon_name": "code", "badge_label": "Flutter 3.44 / Dart 3.12" },
      { "icon_name": "movie", "badge_label": "FFmpeg H.264 / AAC" },
      { "icon_name": "verified", "badge_label": "MPL 2.0" }
    ],
    "banner_image": {
      "image_path": "assets/baskeet_icon.png",
      "shrink": true
    },
    "mockup_card": {
      "image_path": "assets/baskeet_icon.png",
      "shrink": true
    }
  },
  "tab_list": [
    {
      "tab_title": "Dashboard",
      "icon_name": "dashboard",
      "section_blocks": [
        {
          "heading_title": "Core Capabilities",
          "block_type": "cards_container",
          "description": "Explore Baskeet's batch video workspace, overlay renderer, and export orchestrator.",
          "layout_type": "three_cards",
          "cards": [
            {
              "title": "Overview & Architecture",
              "description": "Layered Flutter architecture separating immutable models, ChangeNotifier state, FFmpeg filtergraphs, and platform I/O.",
              "label": "Architecture",
              "link": "data/navigation-items/overview-and-architecture.js",
              "image_path": "",
              "shrink": false
            },
            {
              "title": "Trimming & Two-Box Overlays",
              "description": "Bounded VideoPlayerPool, dual-slider trim/playhead controls, and 2x supersampled borderless Google Sans PNG labels.",
              "label": "Media Engine",
              "link": "data/navigation-items/trimming-and-overlay-engine.js",
              "image_path": "",
              "shrink": false
            },
            {
              "title": "Batch Export & Persistence",
              "description": "Sequenced Merge mode with black-blur transitions, Individual Copy/Overwrite modes, and remembered Save Folder persistence.",
              "label": "Export Pipeline",
              "link": "data/navigation-items/batch-export-and-persistence.js",
              "image_path": "",
              "shrink": false
            }
          ]
        },
        {
          "heading_title": "Get Started in Minutes",
          "block_type": "cards_container",
          "description": "Install via the Windows Inno Setup installer or build from source.",
          "layout_type": "two_cards",
          "cards": [
            {
              "title": "Installation & Setup",
              "description": "Windows installer, Flutter SDK prerequisites, FFmpeg setup, and iOS macOS build checklist.",
              "label": "Setup",
              "link": "data/navigation-items/installation-and-setup.js",
              "image_path": "",
              "shrink": false
            },
            {
              "title": "Export & Persistent Save Folder",
              "description": "Learn how Baskeet remembers your chosen output directory across launches until you switch folders.",
              "label": "Workflow",
              "link": "data/navigation-items/batch-export-and-persistence.js",
              "image_path": "",
              "shrink": false
            }
          ]
        }
      ]
    }
  ]
};
