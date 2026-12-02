import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/batch_job_progress.dart';
import '../../services/batch_export_service.dart';
import '../../services/process_ffmpeg_backend.dart';
import '../../services/video_picker_service.dart';
import '../../services/video_player_pool.dart';
import '../../services/video_processing_backend.dart';
import '../../state/batch_editor_controller.dart';
import '../widgets/export_progress_dialog.dart';
import '../widgets/video_batch_row_card.dart';

class BatchEditorScreen extends StatefulWidget {
  final VideoPickerService pickerService;
  final VideoPlayerPool? playerPool;
  final BatchExportService? exportService;
  final VideoProcessingBackend? probeBackend;
  final bool autoOpenPickerOnStartup;

  const BatchEditorScreen({
    super.key,
    this.pickerService = const VideoPickerService(),
    this.playerPool,
    this.exportService,
    this.probeBackend,
    this.autoOpenPickerOnStartup = true,
  });

  @override
  State<BatchEditorScreen> createState() => _BatchEditorScreenState();
}

class _BatchEditorScreenState extends State<BatchEditorScreen> {
  late final VideoPlayerPool _playerPool;
  late final bool _ownsPlayerPool;
  final ValueNotifier<BatchJobProgress?> _progressNotifier =
      ValueNotifier<BatchJobProgress?>(null);

  VideoProcessingBackend? _resolvedBackend;
  BatchExportService? _activeExportService;
  bool _didTriggerStartupPicker = false;

  @override
  void initState() {
    super.initState();
    if (widget.playerPool != null) {
      _playerPool = widget.playerPool!;
      _ownsPlayerPool = false;
    } else {
      _playerPool = VideoPlayerPool();
      _ownsPlayerPool = true;
    }

    final controller = context.read<BatchEditorController>();
    unawaited(controller.initialize());

    if (widget.autoOpenPickerOnStartup) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _didTriggerStartupPicker) return;
        _didTriggerStartupPicker = true;
        unawaited(_pickAndAddVideos(fromFilesOnIos: false));
      });
    }
  }

  @override
  void dispose() {
    _progressNotifier.dispose();
    if (_ownsPlayerPool) {
      _playerPool.dispose();
    }
    super.dispose();
  }

  Future<VideoProcessingBackend> _getBackend() async {
    if (widget.probeBackend != null) return widget.probeBackend!;
    if (widget.exportService != null) return widget.exportService!.backend;
    return _resolvedBackend ??= await ProcessFfmpegBackend.createDefault();
  }

  Future<BatchExportService> _getExportService() async {
    if (widget.exportService != null) return widget.exportService!;
    final backend = await _getBackend();
    return BatchExportService(backend: backend);
  }

  Future<void> _pickAndAddVideos({required bool fromFilesOnIos}) async {
    final picked = await widget.pickerService.pickVideos(
      fromFilesOnIos: fromFilesOnIos,
    );
    if (!mounted || picked.isEmpty) return;

    final controller = context.read<BatchEditorController>();
    final prevIds = controller.items.map((e) => e.id).toSet();

    for (final file in picked) {
      controller.addVideoPaths(
        <String>[file.path],
        isSandboxCopy: file.isSandboxCopy,
      );
    }

    final addedItems = controller.items
        .where((it) => !prevIds.contains(it.id))
        .toList();
    unawaited(_probeItemsInBackground(addedItems.map((e) => e.id).toList()));
  }

  Future<void> _probeItemsInBackground(List<String> itemIds) async {
    VideoProcessingBackend backend;
    try {
      backend = await _getBackend();
    } catch (_) {
      return;
    }

    for (final id in itemIds) {
      if (!mounted) return;
      final controller = context.read<BatchEditorController>();
      final match = controller.items.where((e) => e.id == id).toList();
      if (match.isEmpty) continue;
      final item = match.first;

      try {
        final info = await backend.probe(item.sourcePath);
        if (!mounted) return;
        controller.applyProbeInfo(
          id,
          duration: info.duration,
          width: info.width,
          height: info.height,
          fps: info.fps,
          hasAudio: info.hasAudio,
        );
      } catch (_) {
        // Player initialization metadata fallback will still populate duration/dims.
      }
    }
  }

  Future<void> _onChangeSaveFolderPressed() async {
    final controller = context.read<BatchEditorController>();
    final chosen = await widget.pickerService.pickOutputDirectory(
      initialDirectory: controller.savedOutputDirectory,
    );
    if (!mounted || chosen == null || chosen.trim().isEmpty) return;

    await controller.setSavedOutputDirectory(chosen);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Default save folder set to: $chosen'),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _onSavePressed() async {
    final controller = context.read<BatchEditorController>();
    final validation = controller.validateForSave();
    if (!validation.isValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.error,
          content: Text(validation.errors.first),
        ),
      );
      return;
    }

    // 1. Persistent Save Folder resolution (Merge OR Individual + Create new copies)
    String? targetOutputDir;
    if (controller.options.usesOutputFolder) {
      if (controller.needsOutputFolderPrompt) {
        final pickedFolder = await widget.pickerService.pickOutputDirectory(
          initialDirectory: controller.savedOutputDirectory,
        );
        if (!mounted || pickedFolder == null || pickedFolder.trim().isEmpty) {
          return;
        }
        await controller.setSavedOutputDirectory(pickedFolder);
      }
      targetOutputDir = controller.savedOutputDirectory;
    } else {
      // 2. Modify originals in place -> explicit overwrite confirmation
      final confirmed = await _showOverwriteConfirmationDialog(
        controller.items.length,
      );
      if (!mounted || !confirmed) return;
    }

    final exportService = await _getExportService();
    if (!mounted) return;
    _activeExportService = exportService;

    _progressNotifier.value = null;
    controller.setExportingState(isExporting: true);

    final navigator = Navigator.of(context, rootNavigator: true);
    final progressRoute = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ExportProgressDialog(
        progressListenable: _progressNotifier,
        onCancel: () {
          unawaited(_activeExportService?.cancel());
        },
      ),
    );
    unawaited(navigator.push(progressRoute));

    void closeProgressDialog() {
      if (!mounted || !progressRoute.isActive) return;
      if (progressRoute.isCurrent) {
        navigator.pop();
      } else {
        navigator.removeRoute(progressRoute);
      }
    }

    final snapshotItems = controller.items.toList();
    var didReleasePlayerLocks = false;

    try {
      final result = await exportService.runBatch(
        items: snapshotItems,
        options: controller.options,
        outputDirectory: targetOutputDir,
        releaseFileLocks: () async {
          didReleasePlayerLocks = true;
          await _playerPool.disposeAll();
        },
        onProgress: (progress) {
          _progressNotifier.value = progress;
          controller.setExportingState(isExporting: true, progress: progress);
        },
      );

      if (result.modifiedOriginals && mounted) {
        controller.markOriginalsModifiedInPlace(<String, Duration>{
          for (final prev in snapshotItems) prev.id: prev.trimmedDuration,
        });
        unawaited(
          _probeItemsInBackground(snapshotItems.map((e) => e.id).toList()),
        );
      }

      closeProgressDialog();
      if (!mounted) return;

      await _showExportSuccessDialog(result);
    } on VideoProcessingCancelledException {
      if (didReleasePlayerLocks && mounted) {
        controller.bumpContentRevisions(snapshotItems.map((e) => e.id));
        unawaited(
          _probeItemsInBackground(snapshotItems.map((e) => e.id).toList()),
        );
      }
      closeProgressDialog();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Export cancelled. Temporary files were cleaned up.'),
          ),
        );
    } catch (e) {
      if (didReleasePlayerLocks && mounted) {
        controller.bumpContentRevisions(snapshotItems.map((e) => e.id));
        unawaited(
          _probeItemsInBackground(snapshotItems.map((e) => e.id).toList()),
        );
      }
      closeProgressDialog();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Export Failed'),
          content: SingleChildScrollView(child: SelectableText(e.toString())),
          actions: [
            IconButton.filledTonal(
              tooltip: 'OK',
              onPressed: () => Navigator.of(ctx).pop(),
              icon: const Icon(Icons.check_rounded),
            ),
          ],
        ),
      );
    } finally {
      _activeExportService = null;
      if (mounted) {
        controller.setExportingState(isExporting: false);
      }
    }
  }

  Future<bool> _showOverwriteConfirmationDialog(int count) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('overwrite_confirm_dialog'),
        title: const Text('Modify Original Videos?'),
        content: Text(
          'You unchecked "Create new copies". This will permanently replace $count original video file${count == 1 ? '' : 's'} with the trimmed and labelled versions.\n\nDo you want to continue?',
        ),
        actions: [
          IconButton(
            key: const Key('cancel_overwrite_button'),
            tooltip: 'Cancel',
            onPressed: () => Navigator.of(ctx).pop(false),
            icon: const Icon(Icons.close_rounded),
          ),
          IconButton.filled(
            key: const Key('confirm_overwrite_button'),
            tooltip: 'Modify Originals',
            style: IconButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.check_rounded),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _showExportSuccessDialog(BatchExportResult result) async {
    final title = result.wasMerged
        ? 'Merged Video Saved'
        : (result.modifiedOriginals
              ? 'Original Videos Updated'
              : 'Trimmed & Labelled Copies Saved');

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('export_success_dialog'),
        title: Row(
          children: [
            Icon(
              Icons.check_circle_rounded,
              color: Theme.of(ctx).colorScheme.primary,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(title)),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (result.outputDirectory != null) ...[
                Text(
                  'Saved in remembered folder:\n${result.outputDirectory}',
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 10),
              ],
              Text(
                'Output file${result.outputFiles.length == 1 ? '' : 's'} (${result.outputFiles.length}):',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 180),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: result.outputFiles.length,
                  itemBuilder: (_, idx) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: SelectableText(
                      result.outputFiles[idx],
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (Platform.isWindows && result.outputDirectory != null)
            IconButton.outlined(
              key: const Key('open_output_folder_button'),
              tooltip: 'Open Folder',
              onPressed: () {
                unawaited(
                  Process.run('explorer.exe', <String>[
                    result.outputDirectory!,
                  ]),
                );
              },
              icon: const Icon(Icons.folder_open_rounded, size: 20),
            ),
          IconButton.filled(
            key: const Key('export_success_ok_button'),
            tooltip: 'Done',
            onPressed: () => Navigator.of(ctx).pop(),
            icon: const Icon(Icons.check_rounded, size: 20),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<BatchEditorController>();
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildTopHeaderBar(context, controller, colorScheme),
            Expanded(
              child: controller.items.isEmpty
                  ? _buildEmptyState(context)
                  : ListView.builder(
                      key: const Key('video_batch_list'),
                      padding: const EdgeInsets.only(top: 8, bottom: 28),
                      itemCount: controller.items.length,
                      itemBuilder: (context, index) {
                        final item = controller.items[index];
                        return VideoBatchRowCard(
                          key: ValueKey<String>(item.id),
                          rowNumber: index + 1,
                          item: item,
                          mergeVideos: controller.mergeVideos,
                          sequenceError: controller.sequenceErrors[item.id],
                          trimError: controller.trimErrors[item.id],
                          playerPool: _playerPool,
                          onTrimChanged: (range) => controller.updateTrimRange(
                            item.id,
                            range.$1,
                            range.$2,
                          ),
                          onPlayerInitializedMetadata: (meta) {
                            controller.applyProbeInfo(
                              item.id,
                              duration: meta.$1,
                              width: meta.$2,
                              height: meta.$3,
                              fps: item.fps,
                              hasAudio: item.hasAudio,
                            );
                          },
                          onMainCategoryChanged: (val) =>
                              controller.updateLabels(
                                item.id,
                                mainCategory: val,
                              ),
                          onStepChanged: (val) =>
                              controller.updateLabels(item.id, stepLabel: val),
                          onSequenceIndexChanged: (val) =>
                              controller.updateSequenceIndex(item.id, val),
                          onRemove: () {
                            unawaited(_playerPool.release(item.id));
                            controller.removeVideo(item.id);
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopHeaderBar(
    BuildContext context,
    BatchEditorController controller,
    ColorScheme colorScheme,
  ) {
    final savedFolder = controller.savedOutputDirectory;
    final usesFolder = controller.options.usesOutputFolder;

    final folderTooltip = usesFolder
        ? (savedFolder != null
              ? 'Change Save Folder\nCurrent: $savedFolder'
              : 'Change Save Folder (Choose on first Save)')
        : 'Change Save Folder (Currently modifying originals in place)';

    final copiesTooltip = !controller.isCreateNewCopiesEnabled
        ? (controller.mergeVideos
              ? 'Create New Copies (Disabled while Merge Videos is ON)'
              : 'Create New Copies (Locked ON for iOS picker copies)')
        : (controller.createNewCopies
              ? 'Create New Copies (ON — Click to modify old videos)'
              : 'Modify Old Videos (Click to create new copies)');

    final mergeTooltip = controller.mergeVideos
        ? 'Merge Videos (ON — Click to save individually)'
        : 'Merge Videos (OFF — Click to merge in sequence)';

    final saveTooltip = controller.mergeVideos
        ? 'Save Merged Video'
        : (controller.createNewCopies
              ? 'Save New Copies'
              : 'Modify Original Videos');

    return Material(
      elevation: 2,
      color: colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            Icon(
              Icons.video_chat_rounded,
              color: colorScheme.primary,
              size: 22,
            ),
            const SizedBox(width: 8),
            const Text(
              'Baskeet',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 8),
            Tooltip(
              message:
                  '${controller.items.length} video${controller.items.length == 1 ? '' : 's'} loaded',
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${controller.items.length}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSecondaryContainer,
                  ),
                ),
              ),
            ),
            const Spacer(),
            // All compact Icon-Only buttons with instant hover tooltips
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: [
                IconButton.outlined(
                  key: const Key('add_videos_button'),
                  tooltip: 'Add Videos',
                  visualDensity: VisualDensity.compact,
                  onPressed: controller.isExporting
                      ? null
                      : () => _pickAndAddVideos(fromFilesOnIos: false),
                  icon: const Icon(Icons.video_library_outlined, size: 19),
                ),
                if (Platform.isIOS)
                  IconButton.outlined(
                    key: const Key('pick_from_files_button'),
                    tooltip: 'Pick from Files',
                    visualDensity: VisualDensity.compact,
                    onPressed: controller.isExporting
                        ? null
                        : () => _pickAndAddVideos(fromFilesOnIos: true),
                    icon: const Icon(Icons.folder_copy_outlined, size: 19),
                  ),
                IconButton(
                  key: const Key('change_save_folder_button'),
                  tooltip: folderTooltip,
                  visualDensity: VisualDensity.compact,
                  isSelected: usesFolder && savedFolder != null,
                  style: IconButton.styleFrom(
                    backgroundColor: (usesFolder && savedFolder != null)
                        ? colorScheme.secondaryContainer
                        : null,
                    foregroundColor: (usesFolder && savedFolder != null)
                        ? colorScheme.onSecondaryContainer
                        : colorScheme.onSurfaceVariant,
                    side: BorderSide(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.7),
                    ),
                  ),
                  onPressed: controller.isExporting
                      ? null
                      : _onChangeSaveFolderPressed,
                  icon: Icon(
                    (usesFolder && savedFolder != null)
                        ? Icons.folder_rounded
                        : Icons.drive_file_move_outline,
                    size: 19,
                  ),
                ),
                IconButton(
                  key: const Key('create_new_copies_checkbox'),
                  tooltip: copiesTooltip,
                  visualDensity: VisualDensity.compact,
                  isSelected: controller.createNewCopies,
                  style: IconButton.styleFrom(
                    backgroundColor:
                        (controller.isCreateNewCopiesEnabled &&
                            controller.createNewCopies)
                        ? colorScheme.secondaryContainer
                        : null,
                    foregroundColor: controller.isCreateNewCopiesEnabled
                        ? (controller.createNewCopies
                              ? colorScheme.onSecondaryContainer
                              : colorScheme.error)
                        : colorScheme.onSurface.withValues(alpha: 0.35),
                    side: BorderSide(
                      color: controller.isCreateNewCopiesEnabled
                          ? (controller.createNewCopies
                                ? colorScheme.primary.withValues(alpha: 0.5)
                                : colorScheme.error.withValues(alpha: 0.6))
                          : colorScheme.outlineVariant.withValues(alpha: 0.3),
                    ),
                  ),
                  onPressed:
                      (!controller.isExporting &&
                          controller.isCreateNewCopiesEnabled)
                      ? () => controller.setCreateNewCopies(
                          !controller.createNewCopies,
                        )
                      : null,
                  icon: Icon(
                    controller.createNewCopies
                        ? Icons.file_copy_rounded
                        : Icons.edit_document,
                    size: 19,
                  ),
                ),
                // "Merge Videos" toggle icon directly beside "Save"
                IconButton(
                  key: const Key('merge_videos_checkbox'),
                  tooltip: mergeTooltip,
                  visualDensity: VisualDensity.compact,
                  isSelected: controller.mergeVideos,
                  style: IconButton.styleFrom(
                    backgroundColor: controller.mergeVideos
                        ? colorScheme.primaryContainer
                        : null,
                    foregroundColor: controller.mergeVideos
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onSurfaceVariant,
                    side: BorderSide(
                      color: controller.mergeVideos
                          ? colorScheme.primary
                          : colorScheme.outlineVariant.withValues(alpha: 0.7),
                    ),
                  ),
                  onPressed: controller.isExporting
                      ? null
                      : () => controller.setMergeVideos(
                          !controller.mergeVideos,
                        ),
                  icon: const Icon(Icons.call_merge_rounded, size: 19),
                ),
                IconButton.filled(
                  key: const Key('save_button'),
                  tooltip: saveTooltip,
                  visualDensity: VisualDensity.compact,
                  onPressed:
                      (controller.items.isEmpty || controller.isExporting)
                      ? null
                      : _onSavePressed,
                  icon: const Icon(Icons.save_rounded, size: 19),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.video_collection_outlined,
              size: 64,
              color: colorScheme.primary.withValues(alpha: 0.75),
            ),
            const SizedBox(height: 16),
            const Text(
              'Select Videos to Start Trimming & Labelling',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              'Pick multiple videos to trim start/end timestamps, add Main Job Category & Step overlays, and export individually or as one sequenced merged video.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            IconButton.filled(
              key: const Key('empty_state_pick_button'),
              tooltip: 'Select Videos',
              iconSize: 28,
              padding: const EdgeInsets.all(14),
              onPressed: () => _pickAndAddVideos(fromFilesOnIos: false),
              icon: const Icon(Icons.video_call_rounded),
            ),
          ],
        ),
      ),
    );
  }
}
