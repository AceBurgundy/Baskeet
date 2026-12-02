/**
 * Navigation item specification: Services & Backend API Reference.
 */
window.DOCUMENTATION_ITEMS = window.DOCUMENTATION_ITEMS || {};
window.DOCUMENTATION_ITEMS["data/navigation-items/services-api-reference.js"] = {
  "item_title": "Services API",
  "icon_name": "hub",
  "header_container": {
    "title": "Services & Processing Backend API",
    "description": "Reference contracts for OverlayRenderer, FfmpegCommandBuilder, VideoProcessingBackend, BatchExportService, SaveLocationRepository, and VideoPickerService.",
    "badge_list": [
      { "icon_name": "hub", "badge_label": "6 Core Services" },
      { "icon_name": "verified", "badge_label": "Mock-Testable" }
    ],
    "mockup_card": {
      "mockup_title": "Service Contracts",
      "mockup_options": [
        "OverlayRenderer.render()",
        "FfmpegCommandBuilder.buildClipRenderArgs()",
        "BatchExportService.runBatch()",
        "SaveLocationRepository.loadSavedDirectory()"
      ],
      "mockup_action_buttons": ["FFmpeg", "IO"],
      "mockup_image_path": "assets/icon.png"
    }
  },
  "tab_list": [
    {
      "tab_title": "Services",
      "icon_name": "hub",
      "section_blocks": [
        {
          "heading_title": "Service Directory & Signatures",
          "block_type": "table",
          "table_headers": ["Class", "Primary Methods", "Role"],
          "table_rows": [
            ["VideoPickerService", "pickVideos(), pickOutputDirectory()", "Wraps file_picker ^13.4.1 static API without RAM-buffering saveFile()"],
            ["SaveLocationRepository", "loadSavedDirectory(), saveDirectory(), clearDirectory()", "Persists chosen save directory via SharedPreferences + iOS bookmarks"],
            ["OverlayRenderer", "render({frameWidth, frameHeight, mainTitle, stepTitle})", "Produces 2x supersampled borderless two-box RGBA PNG bytes + margins"],
            ["FfmpegCommandBuilder", "buildClipRenderArgs(), buildConcatArgs(), formatConcatList()", "Pure-Dart argument construction for trim, overlay, blur transitions, and concat"],
            ["VideoProcessingBackend", "probe(), execute(args, {onProgress}), cancel()", "Abstract backend implemented by ProcessFfmpegBackend and FfmpegKitBackend"],
            ["BatchExportService", "runBatch(...), cancel()", "End-to-end orchestration for Merge, New Copies, and Atomic Overwrite modes"]
          ]
        }
      ]
    },
    {
      "tab_title": "Testing",
      "icon_name": "science",
      "section_blocks": [
        {
          "heading_title": "Automated Test Coverage Map (37 Tests)",
          "block_type": "diamond_list",
          "diamond_items": [
            {
              "highlighted_prefix": "State & Persistence (batch_editor_controller_test.dart):",
              "item_description": "Verifies remembered save folder persistence, deleted-folder fallback, iOS bookmark calls, trim clamping, and Merge index validation."
            },
            {
              "highlighted_prefix": "Overlay Renderer (overlay_renderer_test.dart):",
              "item_description": "Verifies real GoogleSans glyph metrics, 0/1/2 box combinations, transparent gap rows, borderless corners, and 1080x1920 portrait wrapping."
            },
            {
              "highlighted_prefix": "FFmpeg & Export (ffmpeg_command_builder_test.dart, batch_export_service_test.dart):",
              "item_description": "Verifies filtergraph syntax, rotation swaps, atomic .bak rollback, and temp cleanup."
            },
            {
              "highlighted_prefix": "UI & E2E (batch_editor_screen_test.dart, trim_and_playhead_sliders_test.dart, end_to_end_pipeline_test.dart):",
              "item_description": "Verifies startup picker, top bar controls, dual sliders, and 5 real-FFmpeg end-to-end rendering scenarios."
            }
          ]
        }
      ]
    }
  ]
};
