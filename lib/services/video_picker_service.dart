import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

@immutable
class PickedVideoFile {
  final String path;
  final bool isSandboxCopy;

  const PickedVideoFile({
    required this.path,
    this.isSandboxCopy = false,
  });
}

typedef PickVideoFilesDelegate =
    Future<List<PickedVideoFile>> Function({required bool fromFilesOnIos});

typedef PickOutputDirectoryDelegate =
    Future<String?> Function({String? initialDirectory});

/// Multi-video file picker and persistent save-folder directory picker wrapper
/// built on `file_picker` ^13.4.1 (`FilePicker.pickFiles` & `FilePicker.pickDirectory`).
///
/// Strictly avoids `FilePicker.saveFile()` to prevent RAM OOM buffering on large videos.
class VideoPickerService {
  static const List<String> supportedVideoExtensions = <String>[
    'mp4',
    'mov',
    'm4v',
    'mkv',
    'avi',
    'webm',
    'wmv',
    'flv',
    '3gp',
  ];

  final PickVideoFilesDelegate? pickVideosOverride;
  final PickOutputDirectoryDelegate? pickDirectoryOverride;

  const VideoPickerService({
    this.pickVideosOverride,
    this.pickDirectoryOverride,
  });

  Future<List<PickedVideoFile>> pickVideos({
    bool fromFilesOnIos = false,
  }) async {
    if (pickVideosOverride != null) {
      return pickVideosOverride!(fromFilesOnIos: fromFilesOnIos);
    }

    final List<PlatformFile> files;
    if (Platform.isIOS && fromFilesOnIos) {
      files = await FilePicker.pickFiles(
        dialogTitle: 'Select Videos from Files',
        type: FileType.custom,
        allowedExtensions: supportedVideoExtensions,
      );
    } else {
      files = await FilePicker.pickFiles(
        dialogTitle: 'Select Videos to Trim & Label',
        type: FileType.video,
        darwinOptions: const DarwinOptions(
          assetRepresentationMode: DarwinAssetRepresentationMode.current,
        ),
      );
    }

    final results = <PickedVideoFile>[];
    for (final file in files) {
      final rawPath = file.path?.trim();
      if (rawPath != null && rawPath.isNotEmpty) {
        results.add(
          PickedVideoFile(
            path: rawPath,
            isSandboxCopy:
                Platform.isIOS &&
                (!fromFilesOnIos || isIosTemporaryPickerPath(rawPath)),
          ),
        );
      }
    }
    return results;
  }

  /// Detects temporary copies staged by `file_picker_darwin` inside
  /// `<NSTemporaryDirectory()>/flutter_file_picker/` (`UIDocumentPickerViewController`
  /// with `asCopy: true` or `PHPickerViewController`) so Baskeet never pretends
  /// to overwrite an original iOS asset in place when editing a staged temp copy.
  static bool isIosTemporaryPickerPath(String rawPath) {
    final normalized = rawPath.replaceAll(r'\', '/');
    return normalized.contains('/flutter_file_picker/') ||
        normalized.contains('/tmp/');
  }

  Future<String?> pickOutputDirectory({String? initialDirectory}) async {
    if (pickDirectoryOverride != null) {
      return pickDirectoryOverride!(initialDirectory: initialDirectory);
    }

    final uri = await FilePicker.pickDirectory(
      dialogTitle: 'Choose Save Folder for Processed Videos',
      initialDirectory: initialDirectory,
    );
    if (uri == null) return null;

    var resolved = uri.scheme == 'file'
        ? uri.toFilePath(windows: Platform.isWindows)
        : uri.toFilePath();

    resolved = resolved.trim();
    if (resolved.isEmpty) return null;

    // Trim trailing slash unless drive root (e.g. "D:\" or "/").
    if (resolved.length > 3 &&
        (resolved.endsWith(r'\') || resolved.endsWith('/'))) {
      resolved = resolved.substring(0, resolved.length - 1);
    }
    return resolved;
  }
}
