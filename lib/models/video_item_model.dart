import 'package:flutter/foundation.dart';

/// Minimum allowed trimmed clip span (0.20 seconds) to prevent zero-frame FFmpeg outputs.
const Duration kMinTrimSpan = Duration(milliseconds: 200);

@immutable
class VideoItemModel {
  final String id;
  final String sourcePath;
  final String filename;
  final Duration duration;
  final Duration trimStart;
  final Duration trimEnd;
  final String mainCategory;
  final String stepLabel;
  final String sequenceIndexText;
  final int width;
  final int height;
  final double fps;
  final bool hasAudio;
  final bool isProbed;
  final bool isSandboxCopy;
  final int contentRevision;

  const VideoItemModel({
    required this.id,
    required this.sourcePath,
    required this.filename,
    required this.duration,
    required this.trimStart,
    required this.trimEnd,
    this.mainCategory = '',
    this.stepLabel = '',
    this.sequenceIndexText = '',
    this.width = 1920,
    this.height = 1080,
    this.fps = 30.0,
    this.hasAudio = true,
    this.isProbed = false,
    this.isSandboxCopy = false,
    this.contentRevision = 0,
  });

  Duration get trimmedDuration =>
      trimEnd > trimStart ? trimEnd - trimStart : Duration.zero;

  int? get parsedSequenceIndex {
    final trimmed = sequenceIndexText.trim();
    if (trimmed.isEmpty) return null;
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed <= 0) return null;
    return parsed;
  }

  bool get hasMainCategory => mainCategory.trim().isNotEmpty;

  bool get hasStepLabel => stepLabel.trim().isNotEmpty;

  bool get hasOverlayText => hasMainCategory || hasStepLabel;

  VideoItemModel copyWith({
    String? id,
    String? sourcePath,
    String? filename,
    Duration? duration,
    Duration? trimStart,
    Duration? trimEnd,
    String? mainCategory,
    String? stepLabel,
    String? sequenceIndexText,
    int? width,
    int? height,
    double? fps,
    bool? hasAudio,
    bool? isProbed,
    bool? isSandboxCopy,
    int? contentRevision,
  }) {
    return VideoItemModel(
      id: id ?? this.id,
      sourcePath: sourcePath ?? this.sourcePath,
      filename: filename ?? this.filename,
      duration: duration ?? this.duration,
      trimStart: trimStart ?? this.trimStart,
      trimEnd: trimEnd ?? this.trimEnd,
      mainCategory: mainCategory ?? this.mainCategory,
      stepLabel: stepLabel ?? this.stepLabel,
      sequenceIndexText: sequenceIndexText ?? this.sequenceIndexText,
      width: width ?? this.width,
      height: height ?? this.height,
      fps: fps ?? this.fps,
      hasAudio: hasAudio ?? this.hasAudio,
      isProbed: isProbed ?? this.isProbed,
      isSandboxCopy: isSandboxCopy ?? this.isSandboxCopy,
      contentRevision: contentRevision ?? this.contentRevision,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is VideoItemModel &&
        other.id == id &&
        other.sourcePath == sourcePath &&
        other.filename == filename &&
        other.duration == duration &&
        other.trimStart == trimStart &&
        other.trimEnd == trimEnd &&
        other.mainCategory == mainCategory &&
        other.stepLabel == stepLabel &&
        other.sequenceIndexText == sequenceIndexText &&
        other.width == width &&
        other.height == height &&
        other.fps == fps &&
        other.hasAudio == hasAudio &&
        other.isProbed == isProbed &&
        other.isSandboxCopy == isSandboxCopy &&
        other.contentRevision == contentRevision;
  }

  @override
  int get hashCode => Object.hash(
    id,
    sourcePath,
    filename,
    duration,
    trimStart,
    trimEnd,
    mainCategory,
    stepLabel,
    sequenceIndexText,
    width,
    height,
    fps,
    hasAudio,
    isProbed,
    isSandboxCopy,
    contentRevision,
  );
}
