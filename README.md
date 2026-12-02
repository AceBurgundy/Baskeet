# 🎬 Baskeet — Batch Video Trimming and Labelling ✂️

🎞️ **A cross-platform Flutter desktop and mobile application for batch video trimming, borderless two-box label burning, and sequenced compilation merging on Windows and iOS.**

Built specifically for Flutter (`Windows` & `iOS 15.0+`), **Baskeet** eliminates repetitive manual video editing by letting you pick multiple videos at once, preview and trim every clip inline with dual-slider precision, attach top-left **Main Job Category** and **Step** overlays rendered with bundled Google Sans typography, and export either as a single smoothly transitioned compilation or as individual trimmed and labelled videos straight to your remembered save folder! 🚀

![Baskeet Minimalist App Icon](assets/icon/baskeet_icon.png)

**Homepage & Documentation**: [Baskeet Documentation Portal (GitHub Pages)](https://aceburgundy.github.io/Baskeet-Batch-Video-Trimming-and-Labelling/)

## 📦 Requirements & Installation

Before building from source, ensure your environment meets the minimum version constraints defined in `pubspec.yaml`:

* **Dart SDK (`^3.12.2`):** Core language runtime bundled with Flutter `3.44.6+`.
* **Flutter (`>= 3.44.6`):** Cross-platform UI framework targeting Windows (`x64`) and iOS (`15.0+`).
* **FFmpeg & FFprobe (Windows):** System `ffmpeg` and `ffprobe` on `PATH` (or embedded via `ffmpeg_kit_flutter_new_min_gpl: ^3.0.0`).
* **Visual Studio Build Tools 2022 (Windows):** Desktop C++ workload required for native Windows builds.
* **Xcode (`>= 15.0`, macOS only):** Required for iOS signing and deployment.

### Option A: Windows Installer or Portable Archive (Recommended)

Download from the [GitHub Releases](https://github.com/AceBurgundy/Baskeet-Batch-Video-Trimming-and-Labelling/releases/tag/v1.0.0) page:
* **Setup Installer:** `Baskeet_Setup_v1.0.0.exe` (Inno Setup wizard with Start Menu & optional Desktop shortcuts)
* **Portable Archive:** `Baskeet_Portable_v1.0.0_win_x64.zip` (extract anywhere and run `baskeet.exe` directly — no installation required)

### Option B: Run or Build from Source

```powershell
git clone https://github.com/AceBurgundy/Baskeet-Batch-Video-Trimming-and-Labelling.git
cd Baskeet-Batch-Video-Trimming-and-Labelling
flutter pub get
flutter run -d windows
```

## 🚀 Core Features

* 📂 **Automatic Multi-Video Startup Picker:** Launches a video-only multi-file picker via `FilePicker.pickFiles` as soon as the workspace mounts, with an **Add Videos** toolbar button for expanding batches anytime.
* 🎞️ **Bounded Auto-Play Preview & Dual Sliders:** Each row features a large auto-playing video viewport managed by `VideoPlayerPool` (looping strictly within `[trimStart, trimEnd]`), a **Start/End Trim `RangeSlider`** flanked by live left/right selected timestamps, and an independent drag-guarded playhead **Timestamp `Slider`**.
* 🏷️ **Borderless Two-Box Google Sans Overlays:** Renders 2× supersampled RGBA PNGs via `OverlayRenderer` (`dart:ui`) featuring a bold **Main Job Category** top box and a smaller **Step** box directly below with 1-gap vertical spacing, reduced corner radius, and zero white borders.
* 🔀 **Sequenced Merge with Black-Blur Transitions:** Toggle **Merge Videos** beside the **Save** button to enable per-row **Index in Video** inputs and stitch all trimmed, labelled clips in sequence with `0.80s` (`0.40s` head/tail) progressive black-blur and audio cross-fade transitions.
* 💾 **Individual Copy or In-Place Overwrite Modes:** With **Merge Videos** unchecked, enable **Create new copies** to export `_trimmed_labeled.mp4` files, or uncheck it to confirm and atomically replace original videos in place (releasing active preview file locks first).
* 📌 **Remembered Save Folder:** Prompts `FilePicker.pickDirectory()` once on first save and persists your chosen output folder via `SaveLocationRepository` (`shared_preferences` + iOS security-scoped folder bookmarks) across app restarts until you click **Change Save Folder...**.

## 💻 Quick Start & Usage Examples

Below is a step-by-step walkthrough of how to launch `BaskeetApp` and execute each core batch workflow.

### 1️⃣ Launch & Pick Videos ⚙️

Run the Windows release binary (`baskeet.exe`) or start via Flutter CLI. The multi-video file picker opens automatically on launch:

```powershell
flutter build windows --release
.\build\windows\x64\runner\Release\baskeet.exe
```

### 2️⃣ Trim & Label Each Video Row ✂️

For every loaded video row:
1. Drag the left and right thumbs on the **Start/End Trim Slider** — the exact selected timestamps update live on the left and right edges, and the preview loops your cut automatically.
2. Enter your **Main Job Category** (top box) and **Step** (smaller box below) in the bottom row — a live preview mirrors both borderless boxes in the top-left corner of the video.

### 3️⃣ Save Merged Compilation or Individual Videos 💾

* **Merged Video:** Check **Merge Videos** beside **Save**, set each row's **Index in Video** (`1, 2, 3...`), and click **Save**.
* **Individual Videos:** Leave **Merge Videos** unchecked, choose whether **Create new copies** is checked (new `_trimmed_labeled.mp4` files in your remembered save folder) or unchecked (atomic in-place overwrite after confirmation), and click **Save**.

### 4️⃣ Run Automated Verification & E2E FFmpeg Tests 🧪

Baskeet ships with 37 unit, widget, and real-FFmpeg end-to-end integration tests:

```powershell
flutter analyze
flutter test --reporter expanded
```

## 🧩 The Core Processing & State System

Baskeet leverages immutable Dart models and pure command builders to keep UI state, FFmpeg filtergraphs, and platform I/O cleanly separated:

* **`BatchEditorController`:** Central `ChangeNotifier` managing the batch list, trim clamping (`>= 0.20s`), sequence index validation, `mergeVideos`, `createNewCopies`, and `savedOutputDirectory`.
* **`OverlayRenderer`:** Renders 2× supersampled borderless two-box PNGs via `dart:ui` with portrait-safe max-width text wrapping.
* **`FfmpegCommandBuilder`:** Pure Dart filtergraph builder generating `-ss`/`-t` input trims, `setpts=PTS-STARTPTS`, `gblur` + `fade` + `afade` transitions, `anullsrc` silent-clip synthesis, and `-f concat -c copy` args.
* **`BatchExportService`:** Orchestrates Merge, Individual New Copies, and Individual Atomic Overwrite modes with mid-render cancellation and guaranteed `finally` temp-directory cleanup.
* **`SaveLocationRepository`:** Persists the user's chosen save directory in `SharedPreferences` plus iOS `baskeet/bookmarks` security-scoped bookmarks.

## 🗂️ Project Architecture

For contributors, the codebase is modular and easy to navigate:

* **`lib/main.dart` & `lib/app.dart`:** Application bootstrap (`fvp.registerWith()`, Material 3 dark theme with `GoogleSans`, `ChangeNotifierProvider`).
* **`lib/models/`:** Immutable domain models (`video_item_model.dart`, `export_options.dart`, `media_probe_info.dart`, `batch_job_progress.dart`).
* **`lib/state/batch_editor_controller.dart`:** Reactive batch state, validation, and persistent save-folder coordination.
* **`lib/services/`:** Media and I/O engines (`overlay_renderer.dart`, `ffmpeg_command_builder.dart`, `batch_export_service.dart`, `video_player_pool.dart`, `video_picker_service.dart`, `save_location_repository.dart`, `process_ffmpeg_backend.dart`, `ffmpeg_kit_backend.dart`).
* **`lib/ui/`:** Workspace screen and widgets (`batch_editor_screen.dart`, `video_batch_row_card.dart`, `video_preview_card.dart`, `trim_and_playhead_sliders.dart`, `video_metadata_inputs.dart`, `live_overlay_preview.dart`, `export_progress_dialog.dart`).
* **`installer/baskeet_setup.iss`:** Inno Setup 6 Windows installer script.
* **`docs/`:** Interactive Material Design 3 documentation portal generated with `/documentation-builder` and hosted on GitHub Pages.

## 🔗 Links & Repository

* **Repository & Source Code**: [https://github.com/AceBurgundy/Baskeet-Batch-Video-Trimming-and-Labelling](https://github.com/AceBurgundy/Baskeet-Batch-Video-Trimming-and-Labelling)
* **Live Documentation (GitHub Pages)**: [https://aceburgundy.github.io/Baskeet-Batch-Video-Trimming-and-Labelling/](https://aceburgundy.github.io/Baskeet-Batch-Video-Trimming-and-Labelling/)
* **Releases & Windows Installer**: [https://github.com/AceBurgundy/Baskeet-Batch-Video-Trimming-and-Labelling/releases](https://github.com/AceBurgundy/Baskeet-Batch-Video-Trimming-and-Labelling/releases)

## 📜 License

This project is licensed and distributed under the **Mozilla Public License (MPL)**.

## 👤 Author

* **Name:** AceBurgundy
* **Email:** samadriansabalo99@gmail.com
