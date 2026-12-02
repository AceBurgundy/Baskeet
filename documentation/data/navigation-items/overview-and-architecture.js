window.DOCUMENTATION_ITEMS = window.DOCUMENTATION_ITEMS || {};
window.DOCUMENTATION_ITEMS["data/navigation-items/overview-and-architecture.js"] = {
  "item_title": "Overview & Architecture",
  "icon_name": "architecture",
  "header_container": {
    "title": "Overview & Architecture",
    "description": "System invariants, layered module boundaries, and platform targets for Baskeet.",
    "badge_list": [
      { "icon_name": "layers", "badge_label": "Clean Architecture" },
      { "icon_name": "verified", "badge_label": "37 Automated Tests" }
    ]
  },
  "tab_list": [
    {
      "tab_title": "Overview",
      "icon_name": "article",
      "section_blocks": [
        {
          "heading_title": "Layered Module Boundaries",
          "block_type": "text_block",
          "description": "Baskeet separates domain models (lib/models/), ChangeNotifier state (lib/state/batch_editor_controller.dart), media & persistence services (lib/services/), and presentation widgets (lib/ui/) so FFmpeg command construction and validation remain 100% unit-testable."
        },
        {
          "heading_title": "Core Invariants",
          "block_type": "text_block",
          "description": "1) Startup multi-video picker launches inside addPostFrameCallback after mount. 2) VideoPlayerPool bounds concurrent native decoders (3 Windows, 2 iOS). 3) FFmpeg streams directly to disk (never FilePicker.saveFile() RAM buffering). 4) Every per-job temp directory is deleted inside a finally block."
        }
      ]
    }
  ]
};
