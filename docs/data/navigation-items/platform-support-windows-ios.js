/**
 * Navigation item specification: Platform Support (Windows & iOS 15+).
 */
window.DOCUMENTATION_ITEMS = window.DOCUMENTATION_ITEMS || {};
window.DOCUMENTATION_ITEMS["data/navigation-items/platform-support-windows-ios.js"] = {
  "item_title": "Windows & iOS 15+",
  "icon_name": "devices",
  "header_container": {
    "title": "Platform Support: Windows x64 & iOS 15.0+",
    "description": "Platform-specific engineering details covering Windows FVP playback, Inno Setup 6 packaging, iOS security-scoped folder bookmarks, and Apple Photos export.",
    "badge_list": [
      { "icon_name": "desktop_windows", "badge_label": "Windows 10/11 x64" },
      { "icon_name": "phone_iphone", "badge_label": "iOS 15.0+ SPM" },
      { "icon_name": "install_desktop", "badge_label": "Inno Setup 6" }
    ],
    "mockup_card": {
      "mockup_title": "Platform Matrix",
      "mockup_options": [
        "Windows: FVP + System/Kit FFmpeg + INO",
        "iOS: PHPicker / Files + Bookmarks + Gal",
        "Shared: 100% Dart UI & Filtergraphs"
      ],
      "mockup_action_buttons": ["Windows", "iOS"],
      "mockup_image_path": "assets/icon.png"
    }
  },
  "tab_list": [
    {
      "tab_title": "Concepts",
      "icon_name": "dashboard",
      "section_blocks": [
        {
          "heading_title": "Platform Capability Matrix",
          "block_type": "table",
          "table_headers": ["Capability", "Windows x64", "iOS 15.0+"],
          "table_rows": [
            ["Video Playback", "video_player ^2.14.1 + fvp ^0.40.0 (3 active pooled players)", "video_player ^2.14.1 + fvp ^0.40.0 (2 active pooled players)"],
            ["Multi-Video Picker", "FilePicker.pickFiles(type: FileType.video)", "PHPicker (Photos) + Pick from Files (UIDocumentPicker)"],
            ["Save Folder Memory", "FilePicker.pickDirectory() + SharedPreferences", "FilePicker.pickDirectory() + AppDelegate baskeet/bookmarks security-scoped URL bookmark"],
            ["Modify Originals", "Atomic temp-file + .baskeet_bak swap after lock release", "Guarded against overwriting temporary PHPicker sandbox copies"],
            ["Packaging", "Inno Setup 6 (Baskeet_Setup_v1.0.0.exe)", "Xcode 15+ Swift Package Manager / Podfile platform :ios, '15.0'"]
          ]
        }
      ]
    },
    {
      "tab_title": "Internals",
      "icon_name": "code",
      "section_blocks": [
        {
          "heading_title": "iOS Security-Scoped Bookmark Persistence",
          "block_type": "code_block",
          "header_label": "Swift • ios/Runner/AppDelegate.swift",
          "language_identifier": "swift",
          "code_content": "let data = try folderURL.bookmarkData(\n  options: [],\n  includingResourceValuesForKeys: nil,\n  relativeTo: nil\n)\nUserDefaults.standard.set(data, forKey: Self.bookmarkDefaultsKey)\n\n// On next app launch:\nlet resolvedURL = try URL(\n  resolvingBookmarkData: data,\n  options: [],\n  relativeTo: nil,\n  bookmarkDataIsStale: &isStale\n)\n_ = resolvedURL.startAccessingSecurityScopedResource()"
        }
      ]
    }
  ]
};
