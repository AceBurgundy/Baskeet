/**
 * Navigation item specification: FFmpeg Pipeline & Transitions.
 */
window.DOCUMENTATION_ITEMS = window.DOCUMENTATION_ITEMS || {};
window.DOCUMENTATION_ITEMS["data/navigation-items/ffmpeg-pipeline-and-transitions.js"] = {
  "item_title": "FFmpeg Pipeline",
  "icon_name": "movie_filter",
  "header_container": {
    "title": "FFmpeg Filtergraphs & Black-Blur Transitions",
    "description": "Pure-Dart FFmpeg argument synthesis delivering accurate trims, VFR PTS normalization, borderless PNG overlay fades, silent-clip synthesis, and O(1)-memory sequential merging.",
    "badge_list": [
      { "icon_name": "movie", "badge_label": "H.264 / AAC 48kHz" },
      { "icon_name": "blur_on", "badge_label": "0.80s Black Blur" },
      { "icon_name": "memory", "badge_label": "O(1) Concat Copy" }
    ],
    "mockup_card": {
      "mockup_title": "Pipeline Stages",
      "mockup_options": [
        "1. Probe rotation, fps, audio",
        "2. Trim + PTS reset + Overlay PNG",
        "3. 0.40s Head/Tail Black-Blur Fade",
        "4. Stream-Copy Concat (-c copy)"
      ],
      "mockup_action_buttons": ["libx264", "faststart"],
      "mockup_image_path": "assets/icon.png"
    }
  },
  "tab_list": [
    {
      "tab_title": "Concepts",
      "icon_name": "dashboard",
      "section_blocks": [
        {
          "heading_title": "Sequential Dip-to-Black-Blur Architecture",
          "block_type": "paragraph",
          "paragraph_text": "Rather than stacking 30 decoded video inputs inside one massive xfade filtergraph (which exhausts memory on mobile and desktop), Baskeet renders each trimmed, labelled segment independently with a 0.40s progressive Gaussian blur + black fade-in at the head and 0.40s fade-out at the tail (0.80s total across every cut), then joins all segments losslessly with -f concat -safe 0 -c copy -movflags +faststart."
        },
        {
          "heading_title": "Handled Edge Cases",
          "block_type": "table",
          "table_headers": ["Edge Case", "FFmpeg Safeguard"],
          "table_rows": [
            ["VFR iPhone .mov timestamps", "Input -ss/-t before -i paired with setpts=PTS-STARTPTS and asetpts=PTS-STARTPTS"],
            ["Portrait 90°/270° display matrix", "MediaProbeInfo.fromFfprobeJson swaps width/height when side_data_list reports ±90° rotation"],
            ["Silent clips (no audio stream)", "Injects -f lavfi -t <dur> -i anullsrc=channel_layout=stereo:sample_rate=48000"],
            ["Audio ending before video", "Pads/clamps audio stream so zero-packet or partial-packet trim windows never fail with exit -22 or truncate video"],
            ["Spaces & single quotes in paths", "Uses argument arrays (never shell strings) and escapes single quotes in concat_list.txt"]
          ]
        }
      ]
    },
    {
      "tab_title": "Internals",
      "icon_name": "code",
      "section_blocks": [
        {
          "heading_title": "Stream-Copy Concat Arguments",
          "block_type": "code_block",
          "header_label": "Dart • FfmpegCommandBuilder.buildConcatArgs",
          "language_identifier": "dart",
          "code_content": "List<String> buildConcatArgs({\n  required String concatListPath,\n  required String outputPath,\n}) {\n  return <String>[\n    '-y', '-hide_banner', '-loglevel', 'error',\n    '-f', 'concat', '-safe', '0',\n    '-i', concatListPath,\n    '-c', 'copy',\n    '-movflags', '+faststart',\n    outputPath,\n  ];\n}"
        }
      ]
    }
  ]
};
