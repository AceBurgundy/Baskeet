/**
 * Navigation item specification: Batch Export & Persistent Save Folder.
 */
window.DOCUMENTATION_ITEMS = window.DOCUMENTATION_ITEMS || {};
window.DOCUMENTATION_ITEMS["data/navigation-items/batch-export-and-persistence.js"] = {
  "item_title": "Export & Save Folder",
  "icon_name": "save",
  "header_container": {
    "title": "Batch Export & Remembered Save Folder",
    "description": "Streaming disk export supporting Sequenced Merge, Individual New Copies, and Atomic In-Place Overwrite, backed by a folder picker remembered across app restarts.",
    "badge_list": [
      { "icon_name": "folder", "badge_label": "Remembered Folder" },
      { "icon_name": "merge", "badge_label": "Sequenced Merge" },
      { "icon_name": "security", "badge_label": "Atomic .bak Swap" }
    ],
    "mockup_card": {
      "mockup_title": "Save Destinations",
      "mockup_options": [
        "1. First Save -> Pick & Remember Folder",
        "2. Future Saves -> Auto-Reuse Folder",
        "3. Change Save Folder... Anytime"
      ],
      "mockup_action_buttons": ["Save", "Change Folder"],
      "mockup_image_path": "assets/icon.png"
    }
  },
  "tab_list": [
    {
      "tab_title": "Concepts",
      "icon_name": "dashboard",
      "section_blocks": [
        {
          "heading_title": "Persistent Save Folder Lifecycle",
          "block_type": "paragraph",
          "paragraph_text": "By default (both Merge Videos mode and Individual + Create New Copies mode), Baskeet saves processed videos into a folder selected via FilePicker.pickDirectory(). SaveLocationRepository persists that directory path in SharedPreferences (and via an iOS security-scoped bookmark in AppDelegate.swift). Subsequent saves reuse the remembered directory automatically until the user clicks Change Save Folder... or the folder is deleted from disk."
        },
        {
          "heading_title": "Export Safety Guarantees",
          "block_type": "diamond_list",
          "diamond_items": [
            {
              "highlighted_prefix": "Collision-Safe Copy Naming:",
              "item_description": "Individual copies write to <stem>_trimmed_labeled.mp4 inside the remembered folder, automatically appending _2, _3 if a file of that name already exists."
            },
            {
              "highlighted_prefix": "Atomic In-Place Overwrite:",
              "item_description": "When Create new copies is unchecked on Windows, Baskeet confirms overwrite, calls playerPool.disposeAll(), encodes to a same-directory temp file, renames the original to .baskeet_bak, moves the new file into place, and restores .baskeet_bak if any error occurs."
            },
            {
              "highlighted_prefix": "Mid-Render Cancellation:",
              "item_description": "Clicking Cancel in ExportProgressDialog kills the active FFmpeg process/session immediately and removes every temporary segment and staging file in finally."
            }
          ]
        }
      ]
    },
    {
      "tab_title": "Recipes",
      "icon_name": "code",
      "section_blocks": [
        {
          "heading_title": "Executing a Sequenced Merge Batch",
          "block_type": "code_block",
          "header_label": "Dart • BatchExportService.runBatch",
          "language_identifier": "dart",
          "code_content": "final service = BatchExportService(backend: ProcessFfmpegBackend());\nfinal result = await service.runBatch(\n  items: controller.items,\n  options: const ExportOptions(mergeVideos: true),\n  outputDirectory: controller.savedOutputDirectory,\n  onProgress: (p) => debugPrint('${p.phaseLabel} ${(p.fraction * 100).round()}%'),\n);\nprint('Saved merged video: ${result.outputFiles.first}');"
        }
      ]
    }
  ]
};
