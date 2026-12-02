window.DOCUMENTATION_ITEMS = window.DOCUMENTATION_ITEMS || {};
window.DOCUMENTATION_ITEMS["data/navigation-items/batch-export-and-persistence.js"] = {
  "item_title": "Batch Export & Persistence",
  "icon_name": "save",
  "header_container": {
    "title": "Batch Export & Persistent Save Folder",
    "description": "Merge Videos mode, Individual Copy/Overwrite modes, and cross-session output folder memory.",
    "badge_list": [
      { "icon_name": "folder", "badge_label": "Remembered Folder" },
      { "icon_name": "merge", "badge_label": "Black-Blur Merge" }
    ]
  },
  "tab_list": [
    {
      "tab_title": "Workflows",
      "icon_name": "list",
      "section_blocks": [
        {
          "heading_title": "Remembered Output Folder",
          "block_type": "text_block",
          "description": "SaveLocationRepository persists the user's chosen FilePicker.pickDirectory() path in SharedPreferences (plus iOS baskeet/bookmarks security-scoped bookmarks). The first Save prompts once; subsequent Saves reuse that folder automatically until the user clicks Change Save Folder..."
        },
        {
          "heading_title": "Merge vs Individual Save Modes",
          "block_type": "text_block",
          "description": "When Merge Videos is checked, clips are sorted by Index in Video and stitched with 0.80s black-blur transitions. When unchecked, Create new copies exports _trimmed_labeled.mp4 files, or unchecking it confirms and atomically replaces originals in place."
        }
      ]
    }
  ]
};
