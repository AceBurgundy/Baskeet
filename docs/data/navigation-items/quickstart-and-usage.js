/**
 * Navigation item specification: Quickstart & Usage.
 */
window.DOCUMENTATION_ITEMS = window.DOCUMENTATION_ITEMS || {};
window.DOCUMENTATION_ITEMS["data/navigation-items/quickstart-and-usage.js"] = {
  "item_title": "Quickstart & Usage",
  "icon_name": "bolt",
  "header_container": {
    "title": "Quickstart & Batch Workflows",
    "description": "Go from launching Baskeet to exporting trimmed, labelled individual clips or a sequenced merged compilation in under two minutes.",
    "badge_list": [
      { "icon_name": "play_circle", "badge_label": "Auto-Play Preview" },
      { "icon_name": "content_cut", "badge_label": "Dual-Slider Trim" },
      { "icon_name": "merge", "badge_label": "Sequenced Merge" }
    ],
    "mockup_card": {
      "mockup_title": "4-Step Workflow",
      "mockup_options": [
        "1. Pick multiple videos on launch",
        "2. Set Start/End thumbs & labels",
        "3. Choose Merge or Individual mode",
        "4. Click Save -> Remembered Folder"
      ],
      "mockup_action_buttons": ["Add Videos", "Save"],
      "mockup_image_path": "assets/icon.png"
    }
  },
  "tab_list": [
    {
      "tab_title": "Concepts",
      "icon_name": "dashboard",
      "section_blocks": [
        {
          "heading_title": "End-to-End User Journey",
          "block_type": "diamond_list",
          "diamond_items": [
            {
              "highlighted_prefix": "Step 1 — Automatic Multi-Video Picker:",
              "item_description": "Immediately after the main window renders, Baskeet opens a video-only multi-file picker. Select as many clips as needed (or click Add Videos later to append more)."
            },
            {
              "highlighted_prefix": "Step 2 — Top Row Preview & Dual Sliders:",
              "item_description": "Each clip renders in a large auto-playing viewport looping strictly inside [trimStart, trimEnd]. Drag the left and right range thumbs while watching the live timestamps on either side, or scrub with the playhead slider."
            },
            {
              "highlighted_prefix": "Step 3 — Bottom Row Category, Step & Index:",
              "item_description": "Enter the Main Job Category (top box) and Step (smaller box below) and see the live borderless two-box preview update immediately. Check Merge Videos beside Save to unlock each row's Index in Video input."
            },
            {
              "highlighted_prefix": "Step 4 — Save & Remembered Output Folder:",
              "item_description": "Click Save. The first time you save into a folder, Baskeet prompts a folder picker and remembers that folder for every future save until you click Change Save Folder..."
            }
          ]
        }
      ]
    },
    {
      "tab_title": "Recipes",
      "icon_name": "bolt",
      "section_blocks": [
        {
          "heading_title": "Mode Comparison Matrix",
          "block_type": "table",
          "table_headers": ["Merge Videos", "Create New Copies", "Index Input", "Output Behavior"],
          "table_rows": [
            ["Checked", "Disabled", "Enabled (1..N required)", "Merges all trimmed & labelled clips in Index order with 0.80s black-blur transitions into remembered Save Folder"],
            ["Unchecked", "Checked (Default)", "Disabled", "Exports individual <stem>_trimmed_labeled.mp4 files into remembered Save Folder; originals stay untouched"],
            ["Unchecked", "Unchecked", "Disabled", "Shows confirmation dialog, releases preview locks, and atomically replaces each original video in place"]
          ]
        },
        {
          "heading_title": "Running the Verification Suite",
          "block_type": "code_block",
          "header_label": "PowerShell • Verify Everything",
          "language_identifier": "powershell",
          "code_content": "# Static analysis (expects 0 issues)\nflutter analyze\n\n# Run all 37 unit, widget, and real-FFmpeg end-to-end integration tests\nflutter test --reporter expanded"
        }
      ]
    }
  ]
};
