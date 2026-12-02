/**
 * Navigation item specification: State & Domain Models API Reference.
 */
window.DOCUMENTATION_ITEMS = window.DOCUMENTATION_ITEMS || {};
window.DOCUMENTATION_ITEMS["data/navigation-items/state-and-models-api.js"] = {
  "item_title": "State & Models API",
  "icon_name": "api",
  "header_container": {
    "title": "State & Domain Models API Reference",
    "description": "Complete specification of immutable domain models and BatchEditorController ChangeNotifier actions and validation rules.",
    "badge_list": [
      { "icon_name": "api", "badge_label": "BatchEditorController" },
      { "icon_name": "data_object", "badge_label": "Immutable Models" },
      { "icon_name": "verified", "badge_label": "Provider 6.1" }
    ],
    "mockup_card": {
      "mockup_title": "Domain Types",
      "mockup_options": [
        "VideoItemModel",
        "ExportOptions & BatchJobProgress",
        "BatchEditorController"
      ],
      "mockup_action_buttons": ["Inspect", "Validate"],
      "mockup_image_path": "assets/icon.png"
    }
  },
  "tab_list": [
    {
      "tab_title": "Models",
      "icon_name": "data_object",
      "section_blocks": [
        {
          "heading_title": "VideoItemModel Properties",
          "block_type": "table",
          "table_headers": ["Field", "Type", "Description"],
          "table_rows": [
            ["id", "String", "Unique row identifier for widget keys and player pool handles"],
            ["sourcePath / filename", "String", "Full disk path and basename of the picked video"],
            ["duration / trimStart / trimEnd", "Duration", "Total length and active trim bounds (enforcing trimmedDuration >= 200ms)"],
            ["mainCategory / stepLabel", "String", "Top box and smaller bottom box label strings"],
            ["sequenceIndexText", "String", "User-entered merge sequence index (parsed via parsedSequenceIndex)"],
            ["isSandboxCopy", "bool", "True for temporary iOS PHPicker copies that cannot be overwritten in place"]
          ]
        },
        {
          "heading_title": "ExportOptions Properties",
          "block_type": "table",
          "table_headers": ["Field", "Default", "Behavior"],
          "table_rows": [
            ["mergeVideos", "false", "When true, enables Index inputs, disables Create new copies, and outputs one merged MP4"],
            ["createNewCopies", "true", "When mergeVideos is false: true writes new copies to remembered folder; false modifies originals"],
            ["usesOutputFolder", "computed", "True whenever mergeVideos || createNewCopies"],
            ["applyMergeTransitions", "true", "Applies 0.40s head/tail black-blur + audio fades in Merge mode"],
            ["overlayDurationSeconds", "3.5", "Intro overlay fade-in/out duration (null = full trimmed clip)"]
          ]
        }
      ]
    },
    {
      "tab_title": "Controller",
      "icon_name": "terminal",
      "section_blocks": [
        {
          "heading_title": "BatchEditorController Key Methods",
          "block_type": "table",
          "table_headers": ["Method", "Purpose"],
          "table_rows": [
            ["initialize()", "Loads persisted savedOutputDirectory from SaveLocationRepository"],
            ["addVideoPaths(paths, {isSandboxCopy})", "Appends videos, deduplicates paths, and auto-seeds sequence indices 1..N"],
            ["updateTrimRange(id, start, end)", "Clamps bounds to [0, duration] while preserving >= 0.20s span"],
            ["setSavedOutputDirectory(path)", "Persists new output folder across restarts and notifies listeners"],
            ["validateForSave()", "Validates non-empty batch, valid trim spans, unique positive Merge indices, and in-place container support"],
            ["orderedItemsForMerge()", "Returns items sorted ascending by parsedSequenceIndex"]
          ]
        }
      ]
    }
  ]
};
