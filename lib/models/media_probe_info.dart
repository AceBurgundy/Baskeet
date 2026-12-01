import 'dart:math' as math;

import 'package:flutter/foundation.dart';

@immutable
class MediaProbeInfo {
  final int width;
  final int height;
  final double fps;
  final Duration duration;
  final bool hasAudio;
  final bool isHdr10Bit;
  final int videoStreamOrdinal;

  const MediaProbeInfo({
    required this.width,
    required this.height,
    required this.fps,
    required this.duration,
    required this.hasAudio,
    this.isHdr10Bit = false,
    this.videoStreamOrdinal = 0,
  });

  int get evenWidth => math.max(2, width - (width % 2));
  int get evenHeight => math.max(2, height - (height % 2));

  /// Parses `ffprobe -print_format json -show_format -show_streams` output,
  /// skipping `attached_pic` cover thumbnails and swapping `(width, height)`
  /// when 90°/270° rotation metadata is present.
  factory MediaProbeInfo.fromFfprobeJson(Map<dynamic, dynamic> json) {
    int width = 1920;
    int height = 1080;
    double fps = 30.0;
    bool hasAudio = false;
    bool isHdr10Bit = false;
    int selectedVideoOrdinal = 0;

    double durationSec = 0.0;
    final formatMap = json['format'];
    if (formatMap is Map) {
      durationSec = _parseDouble(formatMap['duration']) ?? 0.0;
    }

    final streams = json['streams'];
    var foundVideoStream = false;
    var currentVideoOrdinal = 0;
    if (streams is Iterable) {
      for (final rawStream in streams) {
        if (rawStream is! Map) continue;
        final codecType = rawStream['codec_type']?.toString();

        if (codecType == 'video') {
          final disposition = rawStream['disposition'];
          final isAttachedPic =
              disposition is Map && _parseInt(disposition['attached_pic']) == 1;
          final thisVideoOrdinal = currentVideoOrdinal++;
          if (isAttachedPic || foundVideoStream) {
            continue;
          }
          foundVideoStream = true;
          selectedVideoOrdinal = thisVideoOrdinal;
          var w = _parseInt(rawStream['width']) ?? 1920;
          var h = _parseInt(rawStream['height']) ?? 1080;

          final rotation = _extractRotationDegrees(rawStream);
          if (rotation.abs() % 180 == 90) {
            final tmp = w;
            w = h;
            h = tmp;
          }
          width = w > 0 ? w : 1920;
          height = h > 0 ? h : 1080;

          final parsedFps =
              _parseFrameRate(rawStream['avg_frame_rate']) ??
              _parseFrameRate(rawStream['r_frame_rate']);
          if (parsedFps != null) {
            fps = parsedFps;
          }

          if (durationSec <= 0.0) {
            durationSec = _parseDouble(rawStream['duration']) ?? 0.0;
          }

          final pixFmt = (rawStream['pix_fmt']?.toString() ?? '').toLowerCase();
          final transfer = (rawStream['color_transfer']?.toString() ?? '')
              .toLowerCase();
          if (pixFmt.contains('10le') ||
              pixFmt.contains('10be') ||
              pixFmt.contains('p010') ||
              transfer == 'arib-std-b67' ||
              transfer == 'smpte2084') {
            isHdr10Bit = true;
          }
        } else if (codecType == 'audio') {
          hasAudio = true;
        }
      }
    }

    final safeDurMs = durationSec > 0
        ? (durationSec * 1000.0).round()
        : 1000;

    return MediaProbeInfo(
      width: width,
      height: height,
      fps: fps,
      duration: Duration(milliseconds: math.max(1, safeDurMs)),
      hasAudio: hasAudio,
      isHdr10Bit: isHdr10Bit,
      videoStreamOrdinal: selectedVideoOrdinal,
    );
  }

  static int _extractRotationDegrees(Map<dynamic, dynamic> stream) {
    final tags = stream['tags'];
    if (tags is Map && tags['rotate'] != null) {
      final parsed = _parseDouble(tags['rotate']);
      if (parsed != null) return parsed.round();
    }

    final sideDataList = stream['side_data_list'];
    if (sideDataList is Iterable) {
      for (final sd in sideDataList) {
        if (sd is Map && sd['rotation'] != null) {
          final parsed = _parseDouble(sd['rotation']);
          if (parsed != null) return parsed.round();
        }
      }
    }
    return 0;
  }

  static double? _parseFrameRate(Object? raw) {
    if (raw == null) return null;
    final text = raw.toString().trim();
    if (text.isEmpty) return null;
    if (text.contains('/')) {
      final parts = text.split('/');
      if (parts.length == 2) {
        final num = double.tryParse(parts[0]);
        final den = double.tryParse(parts[1]);
        if (num != null && den != null && den > 0) {
          final candidate = num / den;
          if (candidate >= 5.0 && candidate <= 120.0) {
            return candidate;
          }
        }
      }
      return null;
    }
    final direct = double.tryParse(text);
    if (direct != null && direct >= 5.0 && direct <= 120.0) {
      return direct;
    }
    return null;
  }

  static int? _parseInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value != null) return int.tryParse(value.toString());
    return null;
  }

  static double? _parseDouble(Object? value) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    if (value != null) return double.tryParse(value.toString());
    return null;
  }
}
