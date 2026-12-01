import 'package:flutter/foundation.dart';

const Object _unset = Object();

@immutable
class ExportOptions {
  final bool mergeVideos;
  final bool createNewCopies;
  final bool applyMergeTransitions;
  final bool applyIndividualTransitions;
  final bool fadeOuterBoundaries;
  final double? overlayDurationSeconds;
  final bool alsoSaveToIosPhotos;

  const ExportOptions({
    this.mergeVideos = false,
    this.createNewCopies = true,
    this.applyMergeTransitions = true,
    this.applyIndividualTransitions = false,
    this.fadeOuterBoundaries = true,
    this.overlayDurationSeconds = 3.5,
    this.alsoSaveToIosPhotos = false,
  });

  /// True whenever outputs are written into the user's remembered save folder
  /// (both Merge mode and Individual + Create new copies mode).
  bool get usesOutputFolder => mergeVideos || createNewCopies;

  /// True only in Individual mode when the user unchecked "Create new copies"
  /// to modify original files in place.
  bool get modifiesOriginalsInPlace => !mergeVideos && !createNewCopies;

  ExportOptions copyWith({
    bool? mergeVideos,
    bool? createNewCopies,
    bool? applyMergeTransitions,
    bool? applyIndividualTransitions,
    bool? fadeOuterBoundaries,
    Object? overlayDurationSeconds = _unset,
    bool? alsoSaveToIosPhotos,
  }) {
    return ExportOptions(
      mergeVideos: mergeVideos ?? this.mergeVideos,
      createNewCopies: createNewCopies ?? this.createNewCopies,
      applyMergeTransitions:
          applyMergeTransitions ?? this.applyMergeTransitions,
      applyIndividualTransitions:
          applyIndividualTransitions ?? this.applyIndividualTransitions,
      fadeOuterBoundaries: fadeOuterBoundaries ?? this.fadeOuterBoundaries,
      overlayDurationSeconds: identical(overlayDurationSeconds, _unset)
          ? this.overlayDurationSeconds
          : overlayDurationSeconds as double?,
      alsoSaveToIosPhotos: alsoSaveToIosPhotos ?? this.alsoSaveToIosPhotos,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ExportOptions &&
        other.mergeVideos == mergeVideos &&
        other.createNewCopies == createNewCopies &&
        other.applyMergeTransitions == applyMergeTransitions &&
        other.applyIndividualTransitions == applyIndividualTransitions &&
        other.fadeOuterBoundaries == fadeOuterBoundaries &&
        other.overlayDurationSeconds == overlayDurationSeconds &&
        other.alsoSaveToIosPhotos == alsoSaveToIosPhotos;
  }

  @override
  int get hashCode => Object.hash(
    mergeVideos,
    createNewCopies,
    applyMergeTransitions,
    applyIndividualTransitions,
    fadeOuterBoundaries,
    overlayDurationSeconds,
    alsoSaveToIosPhotos,
  );
}
