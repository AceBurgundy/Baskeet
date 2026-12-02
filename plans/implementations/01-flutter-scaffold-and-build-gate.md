---
id: 01-flutter-scaffold-and-build-gate
title: Flutter Project Scaffold, Fonts, Platform Config and Windows Build Gate
type: implementation
status: verified
revision: 2
parent: batch-workspace-ui
children: []
depends_on:
  - system-architecture
used_by:
  - 02-domain-models-and-batch-state
  - 03-two-box-overlay-renderer
implements:
  - ADR-001
  - ADR-002
  - ADR-003
  - ADR-004
requires_architecture:
  - system-architecture
requires_concepts:
  - batch-workspace-ui
touches:
  - pubspec.yaml
  - pubspec.lock
  - analysis_options.yaml
  - assets/fonts/GoogleSans-Regular.ttf
  - assets/fonts/GoogleSans-Medium.ttf
  - assets/fonts/GoogleSans-Bold.ttf
  - windows/runner/main.cpp
  - windows/runner/Runner.rc
  - windows/flutter/generated_plugin_registrant.cc
  - windows/flutter/generated_plugin_registrant.h
  - windows/flutter/generated_plugins.cmake
  - ios/Podfile
  - ios/Runner/Info.plist
  - ios/Runner/AppDelegate.swift
  - ios/Runner.xcodeproj/project.pbxproj
priority: 1
complexity: high
reusable: false
tests_required: true
context_policy:
  target_tokens: 5500
  max_tokens: 9000
almanac_requirements:
  - package: file_picker
    symbol: FilePicker.pickDirectory
    purpose: Cross-platform Windows + iOS directory picker for persistent default save folder
  - package: shared_preferences
    symbol: SharedPreferences.getInstance
    purpose: Persist remembered save directory across app launches until changed
  - package: media_kit_video
    symbol: VideoController
    purpose: Hardware-accelerated video playback (v2.0.1+ mandatory on Flutter >=3.38)
  - package: ffmpeg_kit_flutter_new_min_gpl
    symbol: FFmpegKit.executeWithArgumentsAsync
    purpose: Embedded FFmpeg/FFprobe execution with libx264 (or LGPL _min per Q-001)
---

# Implementation Plan: 01 — Flutter Project Scaffold, Fonts, Platform Config & Windows Build Gate

## Objective
Scaffold the Flutter Windows/iOS project `baskeet` inside `D:\Documents\Programming\Frameworks\Flutter\projects\Baskeet - Batch Video Trimming and Labelling`, bundle lightweight static Google Sans fonts, configure Windows display title, iOS 15.0 deployment target + persistent folder bookmarking channel, and pass the **hard Phase-1 Windows native build gate** inside the spaced directory path.

## Exact Tasks
1. Run `flutter create --project-name baskeet --platforms=windows,ios .` inside `D:\Documents\Programming\Frameworks\Flutter\projects\Baskeet - Batch Video Trimming and Labelling` (preserving `plans/` and `.deep-plan/`).
2. Copy lightweight static TTF fonts (`GoogleSans-Regular.ttf`, `GoogleSans-Medium.ttf`, `GoogleSans-Bold.ttf`, ~118 KB each) from `D:\Documents\Programming\Frameworks\Flutter\projects\quick_gallery\assets\fonts\` into `assets/fonts/` and register font family `GoogleSans` in `pubspec.yaml`.
3. Configure `pubspec.yaml` (`environment: sdk: ^3.12.2`):
   - `provider: ^6.1.5+1`
   - `file_picker: ^13.4.1`
   - `shared_preferences: ^2.5.5`
   - `path: ^1.9.1`
   - `path_provider: ^2.1.6`
   - `gal: ^3.0.1`
   - `ffmpeg_kit_flutter_new_min_gpl: ^3.0.0` (or `ffmpeg_kit_flutter_new_min: ^4.0.0` if Q-001 chooses App Store LGPL)
   - Playback stack: `media_kit: ^1.2.6`, `media_kit_video: ^2.0.1`, `media_kit_libs_windows_video: ^1.0.11`, `media_kit_libs_ios_video: ^1.1.4`
   - Optional desktop window sizing: `window_manager: ^0.5.2` (strictly NOT `0.7.x`)
   - Dev: `flutter_lints: ^6.0.0`
4. Configure Windows display title (`"Baskeet - Batch Video Trimming and Labelling"`) in `windows/runner/main.cpp` and `windows/runner/Runner.rc`.
5. Configure iOS:
   - `ios/Podfile`: `platform :ios, '15.0'`
   - `ios/Runner.xcodeproj/project.pbxproj`: `IPHONEOS_DEPLOYMENT_TARGET = 15.0`
   - `ios/Runner/Info.plist`: `CFBundleDisplayName` = `Baskeet`, `CFBundleName` = `Baskeet - Batch Video Trimming and Labelling`, `NSPhotoLibraryUsageDescription`, `NSPhotoLibraryAddUsageDescription`, `UIFileSharingEnabled = true`, `LSSupportsOpeningDocumentsInPlace = true`.
   - `ios/Runner/AppDelegate.swift`: Register lightweight `FlutterMethodChannel(name: "baskeet/bookmarks")` implementing `saveFolderBookmark(path)`, `resolveFolderBookmark()`, and `stopAccessingFolder()` using `URL.bookmarkData()` + `startAccessingSecurityScopedResource()` so the user's picked folder remains writable across iOS app restarts.
6. **Hard Build Gate (ADR-001 Contingency)**:
   - Run `flutter pub get` and `flutter build windows --debug`.
   - **Failure Mode Handling**: If `media_kit_libs_windows_video-1.0.11/windows/CMakeLists.txt` fails due to spaces in `Baskeet - Batch Video Trimming and Labelling` (`\"${LIBMPV_ARCHIVE}\"` / `xcopy` error), immediately swap the playback dependencies in `pubspec.yaml` to `video_player: ^2.14.1` + `fvp: ^0.40.0` and re-run `flutter build windows --debug` until exit code `0`.

## Verification Commands
```powershell
flutter pub get
flutter analyze
flutter build windows --debug
```

## Acceptance Criteria
- `flutter build windows --debug` succeeds with exit code `0` inside the exact spaced directory path.
- `shared_preferences: ^2.5.5` is resolved and `assets/fonts/GoogleSans-{Regular,Medium,Bold}.ttf` are registered.
- `ios/Podfile` and `project.pbxproj` declare iOS `15.0` deployment target, and `ios/Runner/AppDelegate.swift` implements `baskeet/bookmarks`.
