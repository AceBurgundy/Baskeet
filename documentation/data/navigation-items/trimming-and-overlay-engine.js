window.DOCUMENTATION_ITEMS = window.DOCUMENTATION_ITEMS || {};
window.DOCUMENTATION_ITEMS["data/navigation-items/trimming-and-overlay-engine.js"] = {
  "item_title": "Trimming & Two-Box Overlays",
  "icon_name": "movie_edit",
  "header_container": {
    "title": "Trimming & Two-Box Overlay Engine",
    "description": "Dual-slider preview controls and 2x supersampled borderless Google Sans PNG rendering.",
    "badge_list": [
      { "icon_name": "tune", "badge_label": "Dual Sliders" },
      { "icon_name": "text_fields", "badge_label": "Google Sans" }
    ]
  },
  "tab_list": [
    {
      "tab_title": "Details",
      "icon_name": "info",
      "section_blocks": [
        {
          "heading_title": "Top Row Preview & Dual Sliders",
          "block_type": "text_block",
          "description": "VideoPreviewCard pairs an auto-playing pooled video viewport (looping [trimStart, trimEnd]) with a Start/End RangeSlider flanked by formatted left/right thumb timestamps and an independent drag-guarded playhead Slider."
        },
        {
          "heading_title": "Borderless Two-Box Overlay Renderer",
          "block_type": "text_block",
          "description": "OverlayRenderer draws two separate borderless rgba(0,0,0,185) rounded boxes at 2x supersampling (Main Job Category top box + Step smaller box below with 1-gap vertical spacing, 14% corner radius, no white border, and portrait-safe wrapping)."
        }
      ]
    }
  ]
};
