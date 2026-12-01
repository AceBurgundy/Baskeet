import 'dart:async';

import 'package:ffmpeg_kit_flutter_new_min_gpl/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_min_gpl/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new_min_gpl/return_code.dart';

import '../models/media_probe_info.dart';
import 'video_processing_backend.dart';

/// Embedded FFmpeg/FFprobe backend for iOS (and mobile/macOS builds) powered by
/// `ffmpeg_kit_flutter_new_min_gpl`. Always executes argument arrays directly
/// (`executeWithArgumentsAsync`) so spaced/special paths never break shell parsing.
class FfmpegKitBackend implements VideoProcessingBackend {
  int? _activeSessionId;
  bool _cancelRequested = false;

  @override
  Future<MediaProbeInfo> probe(String path) async {
    final session = await FFprobeKit.getMediaInformation(path);
    final info = session.getMediaInformation();
    final props = info?.getAllProperties();
    if (props == null) {
      final logs = await session.getAllLogsAsString();
      throw VideoProcessingException(
        'Failed to probe video metadata for "$path".',
        details: logs,
      );
    }
    return MediaProbeInfo.fromFfprobeJson(props);
  }

  @override
  Future<void> execute(
    List<String> args, {
    void Function(double timeSec)? onProgress,
  }) async {
    _cancelRequested = false;
    final completer = Completer<void>();

    final session = await FFmpegKit.executeWithArgumentsAsync(
      args,
      (completedSession) async {
        _activeSessionId = null;
        final returnCode = await completedSession.getReturnCode();
        if (ReturnCode.isSuccess(returnCode)) {
          if (!completer.isCompleted) {
            completer.complete();
          }
        } else if (_cancelRequested || ReturnCode.isCancel(returnCode)) {
          if (!completer.isCompleted) {
            completer.completeError(const VideoProcessingCancelledException());
          }
        } else {
          final logs = await completedSession.getAllLogsAsString();
          if (!completer.isCompleted) {
            completer.completeError(
              VideoProcessingException(
                'FFmpeg exited with return code ${returnCode?.getValue()}.',
                details: logs,
              ),
            );
          }
        }
      },
      null,
      (statistics) {
        if (onProgress != null) {
          final timeMs = statistics.getTime();
          if (timeMs >= 0) {
            onProgress(timeMs / 1000.0);
          }
        }
      },
    );

    _activeSessionId = session.getSessionId();
    if (_cancelRequested) {
      await cancel();
    }

    return completer.future;
  }

  @override
  Future<void> cancel() async {
    _cancelRequested = true;
    final id = _activeSessionId;
    if (id != null) {
      await FFmpegKit.cancel(id);
    } else {
      await FFmpegKit.cancel();
    }
  }
}
