import 'package:flutter/foundation.dart';

enum BatchExportPhase {
  probing,
  renderingOverlay,
  renderingClip,
  concatenating,
  replacingOriginal,
  completed,
  cancelled,
  failed,
}

@immutable
class BatchJobProgress {
  final int currentClipIndex;
  final int totalClips;
  final BatchExportPhase phase;
  final String phaseLabel;
  final String currentFilename;
  final double fraction;
  final String? errorMessage;

  const BatchJobProgress({
    required this.currentClipIndex,
    required this.totalClips,
    required this.phase,
    required this.phaseLabel,
    required this.currentFilename,
    required this.fraction,
    this.errorMessage,
  });

  BatchJobProgress copyWith({
    int? currentClipIndex,
    int? totalClips,
    BatchExportPhase? phase,
    String? phaseLabel,
    String? currentFilename,
    double? fraction,
    String? errorMessage,
  }) {
    return BatchJobProgress(
      currentClipIndex: currentClipIndex ?? this.currentClipIndex,
      totalClips: totalClips ?? this.totalClips,
      phase: phase ?? this.phase,
      phaseLabel: phaseLabel ?? this.phaseLabel,
      currentFilename: currentFilename ?? this.currentFilename,
      fraction: (fraction ?? this.fraction).clamp(0.0, 1.0),
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}
