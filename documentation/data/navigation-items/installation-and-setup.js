window.DOCUMENTATION_ITEMS = window.DOCUMENTATION_ITEMS || {};
window.DOCUMENTATION_ITEMS["data/navigation-items/installation-and-setup.js"] = {
  "item_title": "Installation & Setup",
  "icon_name": "download",
  "header_container": {
    "title": "Installation & Setup",
    "description": "Install Baskeet on Windows using the Inno Setup installer or build from source for Windows and iOS.",
    "badge_list": [
      { "icon_name": "desktop_windows", "badge_label": "Windows x64" },
      { "icon_name": "phone_iphone", "badge_label": "iOS 15.0+" }
    ]
  },
  "tab_list": [
    {
      "tab_title": "Setup",
      "icon_name": "build",
      "section_blocks": [
        {
          "heading_title": "Windows Installer",
          "block_type": "text_block",
          "description": "Download Baskeet_Setup_v1.0.0.exe from GitHub Releases and follow the Inno Setup wizard to install Baskeet with Start Menu and optional Desktop shortcuts."
        },
        {
          "heading_title": "Build from Source",
          "block_type": "code_block",
          "language": "powershell",
          "code": "git clone https://github.com/AceBurgundy/Baskeet-Batch-Video-Trimming-and-Labelling.git\ncd Baskeet-Batch-Video-Trimming-and-Labelling\nflutter pub get\nflutter build windows --release"
        }
      ]
    }
  ]
};
