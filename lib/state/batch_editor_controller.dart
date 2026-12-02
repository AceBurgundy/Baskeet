import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../models/batch_job_progress.dart';
import '../models/export_options.dart';
import '../models/video_item_model.dart';
import '../services/save_location_repository.dart';

@immutable
class BatchValidationResult {
  final bool isValid;
  final List<String> errors;
  final Map<String, String> sequenceErrors;
  final Map<String, String> trimErrors;

  const BatchValidationResult({
    required this.isValid,
    this.errors = const [],
    this.sequenceErrors = const {},
    this.trimErrors = const {},
  });
}

class BatchEditorController extends ChangeNotifier {
  static const Set<String> kSupportedInPlaceExtensions = <String>{
    '.mp4',
    '.mov',
    '.m4v',
    '.mkv',
  };

  final SaveLocationRepository _saveLocationRepository;

  final List<VideoItemModel> _items = [];
  ExportOptions _options = const ExportOptions();
  String? _savedOutputDirectory;
  bool _isInitialized = false;
  bool _isExporting = false;
  BatchJobProgress? _activeProgress;

  Map<String, String> _sequenceErrors = const {};
  Map<String, String> _trimErrors = const {};
  String? _globalValidationError;
  int _nextIdCounter = 1;

  BatchEditorController({SaveLocationRepository? saveLocationRepository})
    : _saveLocationRepository =
          saveLocationRepository ?? SaveLocationRepository();

  UnmodifiableListView<VideoItemModel> get items =>
      UnmodifiableListView(_items);

  ExportOptions get options => _options;
  bool get mergeVideos => _options.mergeVideos;
  bool get createNewCopies => _options.createNewCopies;
  bool get isInitialized => _isInitialized;
  bool get isExporting => _isExporting;
  BatchJobProgress? get activeProgress => _activeProgress;

  String? get savedOutputDirectory => _savedOutputDirectory;

  Map<String, String> get sequenceErrors =>
      UnmodifiableMapView(_sequenceErrors);
  Map<String, String> get trimErrors => UnmodifiableMapView(_trimErrors);
  String? get globalValidationError => _globalValidationError;

  bool get hasAnySandboxCopyItems => _items.any((item) => item.isSandboxCopy);

  /// The "Create new copies" checkbox is enabled ONLY when Merge Videos is
  /// unchecked (and when items are writable local files rather than iOS temporary picker copies).
  bool get isCreateNewCopiesEnabled =>
      !_options.mergeVideos && !hasAnySandboxCopyItems;

  /// True when saving requires a destination folder AND either none has been
  /// remembered yet or the remembered folder no longer exists on disk.
  bool get needsOutputFolderPrompt {
    if (!_options.usesOutputFolder) return false;
    final dir = _savedOutputDirectory;
    if (dir == null || dir.trim().isEmpty) return true;
    return !Directory(dir).existsSync();
  }

  /// True when the user chose Individual mode with "Create new copies" unchecked,
  /// requiring an explicit overwrite confirmation before modifying originals.
  bool get requiresOverwriteConfirmation =>
      _options.modifiesOriginalsInPlace && _items.isNotEmpty;

  Future<void> initialize() async {
    _savedOutputDirectory = await _saveLocationRepository.loadSavedDirectory();
    _isInitialized = true;
    notifyListeners();
  }

  Future<void> setSavedOutputDirectory(String path) async {
    await _saveLocationRepository.saveDirectory(path);
    _savedOutputDirectory = path.trim();
    notifyListeners();
  }

  Future<void> clearSavedOutputDirectory() async {
    await _saveLocationRepository.clearDirectory();
    _savedOutputDirectory = null;
    notifyListeners();
  }

  void addVideoPaths(
    List<String> paths, {
    bool isSandboxCopy = false,
    Duration initialDuration = const Duration(seconds: 10),
  }) {
    if (paths.isEmpty) return;

    int nextSeq = _computeNextSequenceSeed();
    final created = <VideoItemModel>[];
    for (final rawPath in paths) {
      final cleanPath = rawPath.trim();
      if (cleanPath.isEmpty) continue;
      final id = 'video_${_nextIdCounter++}';
      created.add(
        VideoItemModel(
          id: id,
          sourcePath: cleanPath,
          filename: p.basename(cleanPath),
          duration: initialDuration,
          trimStart: Duration.zero,
          trimEnd: initialDuration,
          sequenceIndexText: '${nextSeq++}',
          isSandboxCopy: isSandboxCopy,
        ),
      );
    }

    addVideos(created);
  }

  void addVideos(List<VideoItemModel> newItems) {
    if (newItems.isEmpty) return;

    int nextSeq = _computeNextSequenceSeed();
    for (final item in newItems) {
      final seeded = item.sequenceIndexText.trim().isEmpty
          ? item.copyWith(sequenceIndexText: '${nextSeq++}')
          : item;
      if (seeded.parsedSequenceIndex != null &&
          seeded.parsedSequenceIndex! >= nextSeq) {
        nextSeq = seeded.parsedSequenceIndex! + 1;
      }
      _items.add(seeded);
    }

    if (hasAnySandboxCopyItems && !_options.createNewCopies) {
      _options = _options.copyWith(createNewCopies: true);
    }

    _globalValidationError = null;
    if (_options.mergeVideos) {
      _recomputeSequenceErrors();
    }
    notifyListeners();
  }

  void removeVideo(String id) {
    _items.removeWhere((item) => item.id == id);
    _trimErrors = Map.of(_trimErrors)..remove(id);
    if (_options.mergeVideos) {
      _recomputeSequenceErrors();
    } else {
      _sequenceErrors = Map.of(_sequenceErrors)..remove(id);
    }
    notifyListeners();
  }

  void clearVideos() {
    _items.clear();
    _sequenceErrors = const {};
    _trimErrors = const {};
    _globalValidationError = null;
    notifyListeners();
  }

  void applyProbeInfo(
    String id, {
    required Duration duration,
    required int width,
    required int height,
    required double fps,
    required bool hasAudio,
  }) {
    final idx = _items.indexWhere((item) => item.id == id);
    if (idx < 0) return;

    final current = _items[idx];
    final safeDuration = duration > Duration.zero
        ? duration
        : const Duration(milliseconds: 200);

    Duration newStart = current.trimStart;
    Duration newEnd = current.trimEnd;

    if (!current.isProbed ||
        newEnd <= newStart ||
        (current.trimStart == Duration.zero &&
            current.trimEnd == current.duration)) {
      newStart = Duration.zero;
      newEnd = safeDuration;
    } else {
      final minSpan = safeDuration < kMinTrimSpan ? safeDuration : kMinTrimSpan;
      if (newEnd > safeDuration) newEnd = safeDuration;
      if (newStart < Duration.zero) newStart = Duration.zero;
      if (newStart > safeDuration - minSpan) {
        newStart = safeDuration - minSpan;
      }
      if (newEnd - newStart < minSpan) {
        if (newStart + minSpan <= safeDuration) {
          newEnd = newStart + minSpan;
        } else {
          newEnd = safeDuration;
          newStart = safeDuration - minSpan;
        }
      }
    }

    _items[idx] = current.copyWith(
      duration: safeDuration,
      trimStart: newStart,
      trimEnd: newEnd,
      width: width > 0 ? width : current.width,
      height: height > 0 ? height : current.height,
      fps: fps > 0 ? fps : current.fps,
      hasAudio: hasAudio,
      isProbed: true,
    );
    notifyListeners();
  }

  /// Explicitly resets trim ranges to `[0, newDuration]` and increments
  /// `contentRevision` after original files have been overwritten in place so
  /// `VideoPreviewCard` instances reload the newly replaced files from disk.
  void markOriginalsModifiedInPlace(Map<String, Duration> newDurationsById) {
    var changed = false;
    for (var idx = 0; idx < _items.length; idx++) {
      final current = _items[idx];
      final updatedDur = newDurationsById[current.id];
      if (updatedDur == null) continue;
      final safeDur = updatedDur > Duration.zero
          ? updatedDur
          : const Duration(milliseconds: 200);
      _items[idx] = current.copyWith(
        duration: safeDur,
        trimStart: Duration.zero,
        trimEnd: safeDur,
        isProbed: true,
        contentRevision: current.contentRevision + 1,
      );
      changed = true;
    }
    if (changed) {
      notifyListeners();
    }
  }

  /// Increments `contentRevision` for the given items so evicted preview cards
  /// re-acquire players after file locks were temporarily released.
  void bumpContentRevisions(Iterable<String> ids) {
    final targetIds = ids.toSet();
    var changed = false;
    for (var idx = 0; idx < _items.length; idx++) {
      final current = _items[idx];
      if (!targetIds.contains(current.id)) continue;
      _items[idx] = current.copyWith(
        contentRevision: current.contentRevision + 1,
      );
      changed = true;
    }
    if (changed) {
      notifyListeners();
    }
  }

  void updateTrimRange(String id, Duration requestedStart, Duration requestedEnd) {
    final idx = _items.indexWhere((item) => item.id == id);
    if (idx < 0) return;

    final current = _items[idx];
    final maxDur = current.duration;
    final minSpan = maxDur < kMinTrimSpan ? maxDur : kMinTrimSpan;

    var startMs = requestedStart.inMilliseconds.clamp(0, maxDur.inMilliseconds);
    var endMs = requestedEnd.inMilliseconds.clamp(0, maxDur.inMilliseconds);

    if (endMs - startMs < minSpan.inMilliseconds) {
      final prevStartMs = current.trimStart.inMilliseconds;
      final prevEndMs = current.trimEnd.inMilliseconds;
      final movedStartMore =
          (startMs - prevStartMs).abs() >= (endMs - prevEndMs).abs();

      if (movedStartMore) {
        startMs = (endMs - minSpan.inMilliseconds).clamp(
          0,
          maxDur.inMilliseconds - minSpan.inMilliseconds,
        );
        endMs = (startMs + minSpan.inMilliseconds).clamp(
          0,
          maxDur.inMilliseconds,
        );
      } else {
        endMs = (startMs + minSpan.inMilliseconds).clamp(
          minSpan.inMilliseconds,
          maxDur.inMilliseconds,
        );
        startMs = (endMs - minSpan.inMilliseconds).clamp(
          0,
          maxDur.inMilliseconds,
        );
      }
    }

    _items[idx] = current.copyWith(
      trimStart: Duration(milliseconds: startMs),
      trimEnd: Duration(milliseconds: endMs),
    );
    if (_trimErrors.containsKey(id)) {
      _trimErrors = Map.of(_trimErrors)..remove(id);
    }
    notifyListeners();
  }

  void updateLabels(String id, {String? mainCategory, String? stepLabel}) {
    final idx = _items.indexWhere((item) => item.id == id);
    if (idx < 0) return;

    final current = _items[idx];
    _items[idx] = current.copyWith(
      mainCategory: mainCategory ?? current.mainCategory,
      stepLabel: stepLabel ?? current.stepLabel,
    );
    notifyListeners();
  }

  void updateSequenceIndex(String id, String sequenceIndexText) {
    final idx = _items.indexWhere((item) => item.id == id);
    if (idx < 0) return;

    _items[idx] = _items[idx].copyWith(sequenceIndexText: sequenceIndexText);
    if (_options.mergeVideos) {
      _recomputeSequenceErrors();
    }
    notifyListeners();
  }

  void setMergeVideos(bool value) {
    if (_options.mergeVideos == value) return;
    _options = _options.copyWith(mergeVideos: value);
    if (value) {
      _recomputeSequenceErrors();
    } else {
      _sequenceErrors = const {};
    }
    _globalValidationError = null;
    notifyListeners();
  }

  void setCreateNewCopies(bool value) {
    if (_options.mergeVideos) return;
    if (!value && hasAnySandboxCopyItems) {
      _globalValidationError =
          'Videos picked via temporary iOS sandbox copies cannot overwrite originals in place. Keep "Create new copies" enabled.';
      notifyListeners();
      return;
    }
    if (_options.createNewCopies == value) return;
    _options = _options.copyWith(createNewCopies: value);
    _globalValidationError = null;
    notifyListeners();
  }

  void updateExportOptions(ExportOptions newOptions) {
    _options = newOptions;
    if (_options.mergeVideos) {
      _recomputeSequenceErrors();
    } else {
      _sequenceErrors = const {};
    }
    notifyListeners();
  }

  void setExportingState({
    required bool isExporting,
    BatchJobProgress? progress,
  }) {
    _isExporting = isExporting;
    _activeProgress = progress;
    notifyListeners();
  }

  BatchValidationResult validateForSave() {
    final errors = <String>[];
    final seqErrs = <String, String>{};
    final trmErrs = <String, String>{};

    if (_items.isEmpty) {
      const msg = 'Please add at least one video before saving.';
      _globalValidationError = msg;
      _sequenceErrors = const {};
      _trimErrors = const {};
      notifyListeners();
      return const BatchValidationResult(isValid: false, errors: [msg]);
    }

    for (final item in _items) {
      final minAllowed = item.duration < kMinTrimSpan
          ? const Duration(milliseconds: 1)
          : kMinTrimSpan;
      if (item.trimmedDuration < minAllowed) {
        final msg =
            'Trimmed duration for "${item.filename}" must be at least 0.2s.';
        trmErrs[item.id] = msg;
        errors.add(msg);
      }
    }

    if (_options.mergeVideos) {
      seqErrs.addAll(_buildSequenceErrorsMap());
      for (final entry in seqErrs.entries) {
        final item = _items.firstWhere((it) => it.id == entry.key);
        errors.add('"${item.filename}": ${entry.value}');
      }
    } else if (_options.modifiesOriginalsInPlace) {
      if (hasAnySandboxCopyItems) {
        const msg =
            'Cannot overwrite temporary iOS picker copies in place. Enable "Create new copies".';
        errors.add(msg);
      }

      final seenSourceKeys = <String>{};
      for (final item in _items) {
        final ext = p.extension(item.sourcePath).toLowerCase();
        if (!kSupportedInPlaceExtensions.contains(ext)) {
          final msg =
              'In-place modification supports .mp4, .mov, .m4v, and .mkv files. Enable "Create new copies" to export "${item.filename}" as MP4.';
          trmErrs.putIfAbsent(item.id, () => msg);
          errors.add(msg);
        }

        final key = canonicalSourcePathKey(item.sourcePath);
        if (!seenSourceKeys.add(key)) {
          final msg =
              'Cannot modify "${item.filename}" in place when it appears multiple times in the batch. Enable "Create new copies" or "Merge Videos".';
          trmErrs.putIfAbsent(item.id, () => msg);
          errors.add(msg);
        }
      }
    }

    _sequenceErrors = seqErrs;
    _trimErrors = trmErrs;
    _globalValidationError = errors.isEmpty ? null : errors.first;
    notifyListeners();

    return BatchValidationResult(
      isValid: errors.isEmpty,
      errors: errors,
      sequenceErrors: seqErrs,
      trimErrors: trmErrs,
    );
  }

  List<VideoItemModel> orderedItemsForMerge() {
    final indexed = _items.asMap().entries.toList();
    indexed.sort((a, b) {
      final seqA = a.value.parsedSequenceIndex ?? 999999;
      final seqB = b.value.parsedSequenceIndex ?? 999999;
      final cmp = seqA.compareTo(seqB);
      if (cmp != 0) return cmp;
      return a.key.compareTo(b.key);
    });
    return indexed.map((e) => e.value).toList(growable: false);
  }

  int _computeNextSequenceSeed() {
    var maxIndex = 0;
    for (final item in _items) {
      final idx = item.parsedSequenceIndex;
      if (idx != null && idx > maxIndex) {
        maxIndex = idx;
      }
    }
    return maxIndex + 1;
  }

  void _recomputeSequenceErrors() {
    _sequenceErrors = _buildSequenceErrorsMap();
  }

  Map<String, String> _buildSequenceErrorsMap() {
    final seqErrs = <String, String>{};
    final seenByIndex = <int, List<String>>{};

    for (final item in _items) {
      final raw = item.sequenceIndexText.trim();
      if (raw.isEmpty) {
        seqErrs[item.id] = 'Index required';
        continue;
      }
      final parsed = int.tryParse(raw);
      if (parsed == null || parsed <= 0) {
        seqErrs[item.id] = 'Enter positive #';
        continue;
      }
      seenByIndex.putIfAbsent(parsed, () => <String>[]).add(item.id);
    }

    for (final entry in seenByIndex.entries) {
      if (entry.value.length > 1) {
        for (final duplicateId in entry.value) {
          seqErrs[duplicateId] = 'Duplicate index ${entry.key}';
        }
      }
    }

    return seqErrs;
  }

  static String canonicalSourcePathKey(String rawPath) {
    final normalized = p.normalize(rawPath.trim());
    if (Platform.isWindows) {
      return normalized.replaceAll('/', r'\').toLowerCase();
    }
    return normalized;
  }
}
