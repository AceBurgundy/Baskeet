import 'dart:io';

import 'package:gal/gal.dart';

typedef SaveVideoToGalleryFn = Future<void> Function(String filePath);

/// Optional secondary iOS Photos Library export service using `gal` (`Gal.putVideo`),
/// streaming directly from disk path with zero Dart `Uint8List` memory buffering.
class IosExportService {
  final SaveVideoToGalleryFn _putVideo;
  final bool _isIos;

  IosExportService({
    SaveVideoToGalleryFn? putVideo,
    bool? isIosOverride,
  }) : _putVideo = putVideo ?? ((path) => Gal.putVideo(path)),
       _isIos = isIosOverride ?? Platform.isIOS;

  Future<void> saveCopyToPhotosIfRequested(
    String filePath, {
    required bool enabled,
  }) async {
    if (!enabled || !_isIos) return;
    await _putVideo(filePath);
  }
}
