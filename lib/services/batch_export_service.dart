import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/batch_job_progress.dart';
import '../models/export_options.dart';
import '../models/media_probe_info.dart';
import '../models/video_item_model.dart';
import '../state/batch_editor_controller.dart';
import 'ffmpeg_command_builder.dart';
import 'ios_export_service.dart';
import 'overlay_renderer.dart';
import 'video_processing_backend.dart';

@immutable
class BatchExportResult {
  final List<String> outputFiles;
  final bool wasMerged;
  final bool modifiedOriginals;
  final String? outputDirectory;

  const BatchExportResult({
    required this.outputFiles,
    required this.wasMerged,
    required this.modifiedOriginals,
    this.outputDirectory,
  });
}

typedef TempRootProvider = Future<Directory> Function();

/// Orchestrates Merge Mode, Individual Copy Mode (to remembered save folder),
/// and Individual Modify-Originals Mode (atomic temp-file + `.bak` swap), with
/// strict `finally` cleanup of per-job temporary artifacts.
class BatchExportService {
  final VideoProcessingBackend backend;
  final OverlayRenderer overlayRenderer;
  final FfmpegCommandBuilder commandBuilder;
  final IosExportService iosExportService;
  final TempRootProvider _tempRootProvider;
  final FfmpegVideoEncoder encoder;

  bool _cancelRequested = false;

  BatchExportService({
    required this.backend,
    OverlayRenderer? overlayRenderer,
    FfmpegCommandBuilder? commandBuilder,
    IosExportService? iosExportService,
    TempRootProvider? tempRootProvider,
    this.encoder = FfmpegVideoEncoder.libx264,
  }) : overlayRenderer = overlayRenderer ?? const OverlayRenderer(),
       commandBuilder = commandBuilder ?? const FfmpegCommandBuilder(),
       iosExportService = iosExportService ?? IosExportService(),
       _tempRootProvider = tempRootProvider ?? getTemporaryDirectory;

  Future<void> cancel() async {
    _cancelRequested = true;
    await backend.cancel();
  }

  Future<BatchExportResult> runBatch({
    required List<VideoItemModel> items,
    required ExportOptions options,
    String? outputDirectory,
    void Function(BatchJobProgress progress)? onProgress,
    Future<void> Function()? releaseFileLocks,
  }) async {
    _cancelRequested = false;

    if (items.isEmpty) {
      throw const VideoProcessingException(
        'Cannot export an empty video batch.',
      );
    }

    String? validatedOutDir;
    if (options.usesOutputFolder) {
      final candidate = outputDirectory?.trim();
      if (candidate == null ||
          candidate.isEmpty ||
          !Directory(candidate).existsSync()) {
        throw const VideoProcessingException(
          'Output save folder is not set or no longer exists.',
        );
      }
      validatedOutDir = candidate;
    }

    final baseTemp = await _tempRootProvider();
    final jobTempDir = await Directory(
      p.join(
        baseTemp.path,
        'baskeet_job_${DateTime.now().microsecondsSinceEpoch}',
      ),
    ).create(recursive: true);

    try {
      if (options.mergeVideos) {
        return await _runMergeBatch(
          items: items,
          options: options,
          outputDirectory: validatedOutDir!,
          jobTempDir: jobTempDir,
          onProgress: onProgress,
        );
      } else if (options.createNewCopies) {
        return await _runIndividualNewCopies(
          items: items,
          options: options,
          outputDirectory: validatedOutDir!,
          jobTempDir: jobTempDir,
          onProgress: onProgress,
        );
      } else {
        return await _runIndividualOverwriteOriginals(
          items: items,
          options: options,
          jobTempDir: jobTempDir,
          onProgress: onProgress,
          releaseFileLocks: releaseFileLocks,
        );
      }
    } finally {
      if (jobTempDir.existsSync()) {
        try {
          await jobTempDir.delete(recursive: true);
        } catch (_) {}
      }
    }
  }

  Future<BatchExportResult> _runMergeBatch({
    required List<VideoItemModel> items,
    required ExportOptions options,
    required String outputDirectory,
    required Directory jobTempDir,
    void Function(BatchJobProgress progress)? onProgress,
  }) async {
    final sorted = _sortAndValidateMergeItems(items);
    final total = sorted.length;

    final probes = <MediaProbeInfo>[];
    for (var i = 0; i < total; i++) {
      _throwIfCancelled();
      final item = sorted[i];
      onProgress?.call(
        BatchJobProgress(
          currentClipIndex: i + 1,
          totalClips: total,
          phase: BatchExportPhase.probing,
          phaseLabel: 'Analyzing clip ${i + 1} of $total...',
          currentFilename: item.filename,
          fraction: (i / total) * 0.08,
        ),
      );
      probes.add(await backend.probe(item.sourcePath));
    }

    final targetDims = FfmpegCommandBuilder.computeTargetDimensions(
      sourceWidth: probes.first.width,
      sourceHeight: probes.first.height,
      maxHeight: null,
    );

    final segmentPaths = <String>[];
    for (var i = 0; i < total; i++) {
      _throwIfCancelled();
      final item = sorted[i];
      final probe = probes[i];

      onProgress?.call(
        BatchJobProgress(
          currentClipIndex: i + 1,
          totalClips: total,
          phase: BatchExportPhase.renderingOverlay,
          phaseLabel: 'Preparing label for clip ${i + 1} of $total...',
          currentFilename: item.filename,
          fraction: 0.08 + (i / total) * 0.82,
        ),
      );

      String? overlayPngPath;
      int marginX = 24;
      int marginY = 24;
      if (item.hasOverlayText) {
        final rendered = await overlayRenderer.render(
          frameWidth: targetDims.width,
          frameHeight: targetDims.height,
          mainTitle: item.mainCategory,
          stepTitle: item.stepLabel,
        );
        if (rendered != null) {
          overlayPngPath = p.join(jobTempDir.path, 'ov_$i.png');
          await File(overlayPngPath).writeAsBytes(
            rendered.pngBytes,
            flush: true,
          );
          marginX = rendered.marginX;
          marginY = rendered.marginY;
        }
      }

      _throwIfCancelled();
      final segPath = p.join(
        jobTempDir.path,
        'seg_${i.toString().padLeft(4, '0')}.mp4',
      );
      final fadeIn = options.fadeOuterBoundaries ? true : (i > 0);
      final fadeOut = options.fadeOuterBoundaries ? true : (i < total - 1);

      final renderArgs = commandBuilder.buildClipRenderArgs(
        inputPath: item.sourcePath,
        outputPath: segPath,
        trimStart: item.trimStart,
        trimEnd: item.trimEnd,
        probe: probe,
        targetWidth: targetDims.width,
        targetHeight: targetDims.height,
        targetFps: 30.0,
        overlayPngPath: overlayPngPath,
        overlayMarginX: marginX,
        overlayMarginY: marginY,
        overlayDurationSeconds: options.overlayDurationSeconds,
        applyTransitions: options.applyMergeTransitions,
        fadeIn: fadeIn,
        fadeOut: fadeOut,
        encoder: encoder,
      );

      final clipDurSec = math.max(
        0.20,
        item.trimmedDuration.inMicroseconds / 1000000.0,
      );
      await backend.execute(
        renderArgs,
        onProgress: (timeSec) {
          final clipFrac = (timeSec / clipDurSec).clamp(0.0, 1.0);
          onProgress?.call(
            BatchJobProgress(
              currentClipIndex: i + 1,
              totalClips: total,
              phase: BatchExportPhase.renderingClip,
              phaseLabel: 'Rendering clip ${i + 1} of $total...',
              currentFilename: item.filename,
              fraction: 0.08 + ((i + clipFrac) / total) * 0.82,
            ),
          );
        },
      );

      _verifyNonEmptyFile(segPath, contextLabel: item.filename);
      segmentPaths.add(segPath);
    }

    _throwIfCancelled();
    final concatListPath = p.join(jobTempDir.path, 'concat_list.txt');
    await File(concatListPath).writeAsString(
      commandBuilder.formatConcatList(segmentPaths),
      flush: true,
    );

    final mergedFilename = _timestampedMergedBaseName();
    final finalOutputPath = _buildUniqueOutputPath(
      directory: outputDirectory,
      stem: mergedFilename,
      extension: '.mp4',
    );
    final stagingOutputPath = p.join(
      outputDirectory,
      '.baskeet_merge_tmp_${DateTime.now().microsecondsSinceEpoch}.mp4',
    );

    onProgress?.call(
      BatchJobProgress(
        currentClipIndex: total,
        totalClips: total,
        phase: BatchExportPhase.concatenating,
        phaseLabel: 'Merging $total clips into final video...',
        currentFilename: p.basename(finalOutputPath),
        fraction: 0.92,
      ),
    );

    try {
      await backend.execute(
        commandBuilder.buildConcatArgs(
          concatListPath: concatListPath,
          outputPath: stagingOutputPath,
        ),
      );
      _throwIfCancelled();
      _verifyNonEmptyFile(stagingOutputPath, contextLabel: 'merged compilation');
      await _moveOrCopyTempFile(stagingOutputPath, finalOutputPath);
    } catch (_) {
      await _safeDelete(stagingOutputPath);
      rethrow;
    }

    await iosExportService.saveCopyToPhotosIfRequested(
      finalOutputPath,
      enabled: options.alsoSaveToIosPhotos,
    );

    onProgress?.call(
      BatchJobProgress(
        currentClipIndex: total,
        totalClips: total,
        phase: BatchExportPhase.completed,
        phaseLabel: 'Saved merged video!',
        currentFilename: p.basename(finalOutputPath),
        fraction: 1.0,
      ),
    );

    return BatchExportResult(
      outputFiles: <String>[finalOutputPath],
      wasMerged: true,
      modifiedOriginals: false,
      outputDirectory: outputDirectory,
    );
  }

  Future<BatchExportResult> _runIndividualNewCopies({
    required List<VideoItemModel> items,
    required ExportOptions options,
    required String outputDirectory,
    required Directory jobTempDir,
    void Function(BatchJobProgress progress)? onProgress,
  }) async {
    final total = items.length;
    final savedPaths = <String>[];

    for (var i = 0; i < total; i++) {
      _throwIfCancelled();
      final item = items[i];

      onProgress?.call(
        BatchJobProgress(
          currentClipIndex: i + 1,
          totalClips: total,
          phase: BatchExportPhase.probing,
          phaseLabel: 'Analyzing clip ${i + 1} of $total...',
          currentFilename: item.filename,
          fraction: (i / total),
        ),
      );
      final probe = await backend.probe(item.sourcePath);

      String? overlayPngPath;
      int marginX = 24;
      int marginY = 24;
      if (item.hasOverlayText) {
        final rendered = await overlayRenderer.render(
          frameWidth: probe.evenWidth,
          frameHeight: probe.evenHeight,
          mainTitle: item.mainCategory,
          stepTitle: item.stepLabel,
        );
        if (rendered != null) {
          overlayPngPath = p.join(jobTempDir.path, 'ov_copy_$i.png');
          await File(overlayPngPath).writeAsBytes(
            rendered.pngBytes,
            flush: true,
          );
          marginX = rendered.marginX;
          marginY = rendered.marginY;
        }
      }

      _throwIfCancelled();
      final rawStem = p.basenameWithoutExtension(item.filename).trim();
      final safeStem = rawStem.isEmpty ? 'video_${i + 1}' : rawStem;
      final destPath = _buildUniqueOutputPath(
        directory: outputDirectory,
        stem: '${safeStem}_trimmed_labeled',
        extension: '.mp4',
      );
      final stagingPath = p.join(
        outputDirectory,
        '.baskeet_copy_tmp_${DateTime.now().microsecondsSinceEpoch}_$i.mp4',
      );

      final renderArgs = commandBuilder.buildClipRenderArgs(
        inputPath: item.sourcePath,
        outputPath: stagingPath,
        trimStart: item.trimStart,
        trimEnd: item.trimEnd,
        probe: probe,
        overlayPngPath: overlayPngPath,
        overlayMarginX: marginX,
        overlayMarginY: marginY,
        overlayDurationSeconds: options.overlayDurationSeconds,
        applyTransitions: options.applyIndividualTransitions,
        encoder: encoder,
      );

      final clipDurSec = math.max(
        0.20,
        item.trimmedDuration.inMicroseconds / 1000000.0,
      );

      try {
        await backend.execute(
          renderArgs,
          onProgress: (timeSec) {
            final clipFrac = (timeSec / clipDurSec).clamp(0.0, 1.0);
            onProgress?.call(
              BatchJobProgress(
                currentClipIndex: i + 1,
                totalClips: total,
                phase: BatchExportPhase.renderingClip,
                phaseLabel: 'Saving copy ${i + 1} of $total...',
                currentFilename: item.filename,
                fraction: (i + clipFrac) / total,
              ),
            );
          },
        );
        _throwIfCancelled();
        _verifyNonEmptyFile(stagingPath, contextLabel: item.filename);
        await _moveOrCopyTempFile(stagingPath, destPath);
      } catch (_) {
        await _safeDelete(stagingPath);
        rethrow;
      }

      await iosExportService.saveCopyToPhotosIfRequested(
        destPath,
        enabled: options.alsoSaveToIosPhotos,
      );
      savedPaths.add(destPath);
    }

    onProgress?.call(
      BatchJobProgress(
        currentClipIndex: total,
        totalClips: total,
        phase: BatchExportPhase.completed,
        phaseLabel: 'Saved $total video copies!',
        currentFilename: savedPaths.last,
        fraction: 1.0,
      ),
    );

    return BatchExportResult(
      outputFiles: savedPaths,
      wasMerged: false,
      modifiedOriginals: false,
      outputDirectory: outputDirectory,
    );
  }

  Future<BatchExportResult> _runIndividualOverwriteOriginals({
    required List<VideoItemModel> items,
    required ExportOptions options,
    required Directory jobTempDir,
    void Function(BatchJobProgress progress)? onProgress,
    Future<void> Function()? releaseFileLocks,
  }) async {
    if (items.any((it) => it.isSandboxCopy)) {
      throw const VideoProcessingException(
        'Cannot overwrite temporary iOS picker copies in place. Enable "Create new copies".',
      );
    }

    final seenCanonicalPaths = <String>{};
    for (final item in items) {
      final ext = p.extension(item.sourcePath).toLowerCase();
      if (!BatchEditorController.kSupportedInPlaceExtensions.contains(ext)) {
        throw VideoProcessingException(
          'In-place modification supports .mp4, .mov, .m4v, and .mkv files ("${item.filename}"). Enable "Create new copies".',
        );
      }
      final canonicalKey = BatchEditorController.canonicalSourcePathKey(
        item.sourcePath,
      );
      if (!seenCanonicalPaths.add(canonicalKey)) {
        throw VideoProcessingException(
          'Cannot overwrite "${item.filename}" in place multiple times in the same batch. Enable "Create new copies" or "Merge Videos".',
        );
      }
    }

    // Release active preview player file handles on Windows/iOS before overwriting!
    if (releaseFileLocks != null) {
      await releaseFileLocks();
    }

    final total = items.length;
    final modifiedPaths = <String>[];

    for (var i = 0; i < total; i++) {
      _throwIfCancelled();
      final item = items[i];
      final origFile = File(item.sourcePath);
      if (!origFile.existsSync()) {
        throw VideoProcessingException(
          'Original source video not found: "${item.sourcePath}".',
        );
      }

      onProgress?.call(
        BatchJobProgress(
          currentClipIndex: i + 1,
          totalClips: total,
          phase: BatchExportPhase.probing,
          phaseLabel: 'Analyzing clip ${i + 1} of $total...',
          currentFilename: item.filename,
          fraction: (i / total),
        ),
      );
      final probe = await backend.probe(item.sourcePath);

      String? overlayPngPath;
      int marginX = 24;
      int marginY = 24;
      if (item.hasOverlayText) {
        final rendered = await overlayRenderer.render(
          frameWidth: probe.evenWidth,
          frameHeight: probe.evenHeight,
          mainTitle: item.mainCategory,
          stepTitle: item.stepLabel,
        );
        if (rendered != null) {
          overlayPngPath = p.join(jobTempDir.path, 'ov_inplace_$i.png');
          await File(overlayPngPath).writeAsBytes(
            rendered.pngBytes,
            flush: true,
          );
          marginX = rendered.marginX;
          marginY = rendered.marginY;
        }
      }

      _throwIfCancelled();
      final sourceDir = p.dirname(item.sourcePath);
      final origStem = p.basenameWithoutExtension(item.sourcePath);
      final origExt = p.extension(item.sourcePath).toLowerCase();
      final muxExt = const {'.mp4', '.mov', '.m4v', '.mkv'}.contains(origExt)
          ? origExt
          : '.mp4';

      final sameDirTmpPath = p.join(
        sourceDir,
        '.${origStem}_baskeet_tmp_${DateTime.now().microsecondsSinceEpoch}_$i$muxExt',
      );

      final renderArgs = commandBuilder.buildClipRenderArgs(
        inputPath: item.sourcePath,
        outputPath: sameDirTmpPath,
        trimStart: item.trimStart,
        trimEnd: item.trimEnd,
        probe: probe,
        overlayPngPath: overlayPngPath,
        overlayMarginX: marginX,
        overlayMarginY: marginY,
        overlayDurationSeconds: options.overlayDurationSeconds,
        applyTransitions: options.applyIndividualTransitions,
        encoder: encoder,
      );

      final clipDurSec = math.max(
        0.20,
        item.trimmedDuration.inMicroseconds / 1000000.0,
      );

      try {
        await backend.execute(
          renderArgs,
          onProgress: (timeSec) {
            final clipFrac = (timeSec / clipDurSec).clamp(0.0, 1.0);
            onProgress?.call(
              BatchJobProgress(
                currentClipIndex: i + 1,
                totalClips: total,
                phase: BatchExportPhase.renderingClip,
                phaseLabel: 'Updating original ${i + 1} of $total...',
                currentFilename: item.filename,
                fraction: (i + clipFrac * 0.9) / total,
              ),
            );
          },
        );
        _throwIfCancelled();
        _verifyNonEmptyFile(sameDirTmpPath, contextLabel: item.filename);

        onProgress?.call(
          BatchJobProgress(
            currentClipIndex: i + 1,
            totalClips: total,
            phase: BatchExportPhase.replacingOriginal,
            phaseLabel: 'Replacing "${item.filename}"...',
            currentFilename: item.filename,
            fraction: (i + 0.95) / total,
          ),
        );

        await _atomicReplaceOriginal(
          originalPath: item.sourcePath,
          renderedTempPath: sameDirTmpPath,
        );
      } catch (_) {
        await _safeDelete(sameDirTmpPath);
        rethrow;
      }

      modifiedPaths.add(item.sourcePath);
    }

    onProgress?.call(
      BatchJobProgress(
        currentClipIndex: total,
        totalClips: total,
        phase: BatchExportPhase.completed,
        phaseLabel: 'Updated $total original videos!',
        currentFilename: modifiedPaths.last,
        fraction: 1.0,
      ),
    );

    return BatchExportResult(
      outputFiles: modifiedPaths,
      wasMerged: false,
      modifiedOriginals: true,
      outputDirectory: null,
    );
  }

  List<VideoItemModel> _sortAndValidateMergeItems(List<VideoItemModel> items) {
    final seenIndices = <int>{};
    for (final item in items) {
      final seq = item.parsedSequenceIndex;
      if (seq == null) {
        throw VideoProcessingException(
          'Missing or invalid Merge sequence index for "${item.filename}".',
        );
      }
      if (!seenIndices.add(seq)) {
        throw VideoProcessingException(
          'Duplicate Merge sequence index $seq detected.',
        );
      }
    }

    final sorted = List<VideoItemModel>.of(items);
    sorted.sort(
      (a, b) => a.parsedSequenceIndex!.compareTo(b.parsedSequenceIndex!),
    );
    return sorted;
  }

  Future<void> _atomicReplaceOriginal({
    required String originalPath,
    required String renderedTempPath,
  }) async {
    final origFile = File(originalPath);
    final tmpFile = File(renderedTempPath);
    final bakPath = '$originalPath.baskeet_bak';
    final bakFile = File(bakPath);

    if (bakFile.existsSync()) {
      await bakFile.delete();
    }

    await origFile.rename(bakPath);
    try {
      await tmpFile.rename(originalPath);
    } catch (e) {
      if (bakFile.existsSync() && !origFile.existsSync()) {
        try {
          await bakFile.rename(originalPath);
        } catch (_) {}
      }
      rethrow;
    }

    if (bakFile.existsSync()) {
      try {
        await bakFile.delete();
      } catch (_) {}
    }
  }

  Future<void> _moveOrCopyTempFile(String fromPath, String toPath) async {
    final fromFile = File(fromPath);
    try {
      await fromFile.rename(toPath);
    } on FileSystemException {
      await fromFile.copy(toPath);
      await fromFile.delete();
    }
  }

  static String _buildUniqueOutputPath({
    required String directory,
    required String stem,
    required String extension,
  }) {
    var candidate = p.join(directory, '$stem$extension');
    var suffix = 2;
    while (File(candidate).existsSync()) {
      candidate = p.join(directory, '${stem}_$suffix$extension');
      suffix++;
    }
    return candidate;
  }

  static String _timestampedMergedBaseName() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final ss = now.second.toString().padLeft(2, '0');
    return 'baskeet_merged_$y$m${d}_$hh$mm$ss';
  }

  static void _verifyNonEmptyFile(
    String path, {
    required String contextLabel,
  }) {
    final file = File(path);
    if (!file.existsSync() || file.lengthSync() <= 0) {
      throw VideoProcessingException(
        'Rendered output for "$contextLabel" was empty or missing.',
      );
    }
  }

  static Future<void> _safeDelete(String path) async {
    final f = File(path);
    if (f.existsSync()) {
      try {
        await f.delete();
      } catch (_) {}
    }
  }

  void _throwIfCancelled() {
    if (_cancelRequested) {
      throw const VideoProcessingCancelledException();
    }
  }
}
