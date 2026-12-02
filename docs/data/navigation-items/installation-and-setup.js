/**
 * Navigation item specification: Installation & Setup.
 */
window.DOCUMENTATION_ITEMS = window.DOCUMENTATION_ITEMS || {};
window.DOCUMENTATION_ITEMS["data/navigation-items/installation-and-setup.js"] = {
  "item_title": "Installation & Setup",
  "icon_name": "download",
  "header_container": {
    "title": "Installation & System Setup",
    "description": "Install Baskeet on Windows with the Inno Setup 6 wizard or configure a full Flutter development environment for Windows x64 and iOS 15.0+.",
    "badge_list": [
      { "icon_name": "desktop_windows", "badge_label": "Windows x64 Installer" },
      { "icon_name": "phone_iphone", "badge_label": "iOS 15.0+ SPM" },
      { "icon_name": "build", "badge_label": "Flutter 3.44.6" }
    ],
    "mockup_card": {
      "mockup_title": "Install Paths",
      "mockup_options": [
        "1. Windows Inno Setup (.exe)",
        "2. Build Windows from Source",
        "3. Build & Sign iOS on macOS"
      ],
      "mockup_action_buttons": ["Download", "Clone Repo"],
      "mockup_image_path": "assets/icon.png"
    }
  },
  "tab_list": [
    {
      "tab_title": "Concepts",
      "icon_name": "dashboard",
      "section_blocks": [
        {
          "heading_title": "System Prerequisites (pubspec.yaml)",
          "block_type": "table",
          "table_headers": ["Requirement", "Minimum Version", "Role"],
          "table_rows": [
            ["Dart SDK", "^3.12.2", "Core language runtime bundled with Flutter 3.44.6+"],
            ["Flutter SDK", ">= 3.44.6", "Cross-platform UI framework for Windows x64 & iOS 15.0+"],
            ["FFmpeg & FFprobe", "FFmpeg 7/8+", "System PATH backend on Windows; embedded FFmpegKit on iOS/packaged builds"],
            ["Visual Studio Build Tools", "2022 (17.12+)", "Desktop C++ toolchain required to compile Windows builds"],
            ["Xcode (macOS only)", ">= 15.0", "Required for iOS 15.0+ compilation, SPM resolution, and code signing"]
          ]
        }
      ]
    },
    {
      "tab_title": "Operations",
      "icon_name": "terminal",
      "section_blocks": [
        {
          "heading_title": "Option A: Windows Installer (Recommended)",
          "block_type": "paragraph",
          "paragraph_text": "Download Baskeet_Setup_v1.0.0.exe from the GitHub Releases page and run the Inno Setup 6 wizard. It installs the self-contained Windows x64 release bundle with Start Menu shortcuts, an optional Desktop icon, and a clean Windows uninstaller."
        },
        {
          "heading_title": "Option B: Clone & Run from Source (Windows)",
          "block_type": "code_block",
          "header_label": "PowerShell • Clone & Run",
          "language_identifier": "powershell",
          "code_content": "git clone https://github.com/AceBurgundy/Baskeet-Batch-Video-Trimming-and-Labelling.git\ncd Baskeet-Batch-Video-Trimming-and-Labelling\nflutter pub get\nflutter run -d windows"
        },
        {
          "heading_title": "Build Release Executable & Inno Setup Installer",
          "block_type": "code_block",
          "header_label": "PowerShell • Release Build",
          "language_identifier": "powershell",
          "code_content": "flutter analyze\nflutter test --reporter expanded\nflutter build windows --release\n\n# Compile Inno Setup 6 installer into installer\\output\\Baskeet_Setup_v1.0.0.exe\nISCC.exe .\\installer\\baskeet_setup.iss"
        }
      ]
    }
  ]
};
