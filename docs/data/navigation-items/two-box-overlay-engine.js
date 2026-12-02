/**
 * Navigation item specification: Two-Box Overlay Engine.
 */
window.DOCUMENTATION_ITEMS = window.DOCUMENTATION_ITEMS || {};
window.DOCUMENTATION_ITEMS["data/navigation-items/two-box-overlay-engine.js"] = {
  "item_title": "Two-Box Overlay Engine",
  "icon_name": "subtitles",
  "header_container": {
    "title": "Borderless Two-Box Overlay Renderer",
    "description": "Resolution-independent 2x supersampled RGBA PNG label generator powered by dart:ui and bundled Google Sans static TTF fonts, matching both live preview and FFmpeg burn-in pixel-for-pixel.",
    "badge_list": [
      { "icon_name": "text_fields", "badge_label": "Google Sans TTF" },
      { "icon_name": "high_quality", "badge_label": "2x Supersampled PNG" },
      { "icon_name": "crop_portrait", "badge_label": "Portrait-Safe Wrap" }
    ],
    "mockup_card": {
      "mockup_title": "Overlay Anatomy",
      "mockup_options": [
        "Top Box: Main Job Category (Bold)",
        "1-Gap Vertical Spacing (0.8% H)",
        "Bottom Box: Step (Medium, Smaller)"
      ],
      "mockup_action_buttons": ["Zero Border", "RGBA 185"],
      "mockup_image_path": "assets/icon.png"
    }
  },
  "tab_list": [
    {
      "tab_title": "Concepts",
      "icon_name": "dashboard",
      "section_blocks": [
        {
          "heading_title": "Visual Specification & Proportions",
          "block_type": "paragraph",
          "paragraph_text": "Instead of relying on FFmpeg's libfreetype/drawtext (which varies across builds and lacks modern wrapping), OverlayRenderer renders transparent RGBA PNGs directly in Flutter's dart:ui canvas at 2x supersampling and downscales with FilterQuality.high. Both boxes use pure borderless dark fills with zero white outline strokes."
        },
        {
          "heading_title": "Exact Design Tokens (1x Logical Scale)",
          "block_type": "table",
          "table_headers": ["Property", "Top Box (Main Category)", "Bottom Box (Step)"],
          "table_rows": [
            ["Font Size", "max(22, round(frameH * 0.045))", "max(15, round(frameH * 0.030))"],
            ["Font Weight & Color", "GoogleSans Bold (700) • #FFFFFFFF", "GoogleSans Medium (500) • #F0E6E6E6"],
            ["Box Fill & Border", "rgba(0, 0, 0, 185) • Borderless (0px stroke)", "rgba(0, 0, 0, 185) • Borderless (0px stroke)"],
            ["Corner Radius", "max(6px, round(boxH * 0.14))", "max(5px, round(boxH * 0.14))"],
            ["Padding (X / Y)", "max(18, 1.8% W) / max(10, 1.3% H)", "max(14, 1.4% W) / max(8, 1.0% H)"],
            ["Inter-Box Gap", "—", "max(8px, round(frameH * 0.008)) below Top Box"],
            ["Top-Left Anchor", "marginX = max(24, 3.0% W)", "marginY = max(24, 3.5% H)"]
          ]
        }
      ]
    },
    {
      "tab_title": "Recipes",
      "icon_name": "code",
      "section_blocks": [
        {
          "heading_title": "Rendering an Overlay PNG Programmatically",
          "block_type": "code_block",
          "header_label": "Dart • OverlayRenderer Example",
          "language_identifier": "dart",
          "code_content": "const renderer = OverlayRenderer();\nfinal overlay = await renderer.render(\n  frameWidth: 1920,\n  frameHeight: 1080,\n  mainTitle: 'Silage Making',\n  stepTitle: 'Compacting',\n);\n\nif (overlay != null) {\n  // overlay.pngBytes -> write to job temp dir\n  // Composite at (overlay.marginX, overlay.marginY) in FFmpeg\n}"
        }
      ]
    }
  ]
};
