import 'dart:io';

import 'package:baskeet/app.dart';
import 'package:baskeet/models/media_probe_info.dart';
import 'package:baskeet/services/batch_export_service.dart';
import 'package:baskeet/services/ios_export_service.dart';
import 'package:baskeet/services/save_location_repository.dart';
import 'package:baskeet/services/video_picker_service.dart';
import 'package:baskeet/services/video_player_pool.dart';
import 'package:baskeet/services/video_processing_backend.dart';
import 'package:baskeet/state/batch_editor_controller.dart';
import 'package:baskeet/ui/screens/batch_editor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

class _NoopManagedPlayer extends ManagedVideoPlayer {
  bool _initialized = false;
  bool _playing = false;
  Duration _pos = Duration.zero;
  double _vol = 0.0;

  @override
  bool get isInitialized => _initialized;

  @override
  bool get isPlaying => _playing;

  @override
  Duration get position => _pos;

  @override
  Duration get duration => const Duration(seconds: 8);

  @override
  Size get size => const Size(1280, 720);

  @override
  double get volume => _vol;

  @override
  String? get errorDescription => null;

  @override
  Future<void> initialize() async {
    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> play() async {
    _playing = true;
    notifyListeners();
  }

  @override
  Future<void> pause() async {
    _playing = false;
    notifyListeners();
  }

  @override
  Future<void> seekTo(Duration position) async {
    _pos = position;
    notifyListeners();
  }

  @override
  Future<void> setVolume(double volume) async {
    _vol = volume;
    notifyListeners();
  }

  @override
  Widget buildSurface() => const ColoredBox(color: Colors.black54);

  @override
  Future<void> disposeAsync() async {
    super.dispose();
  }
}

class _StubBackend implements VideoProcessingBackend {
  final List<List<String>> commands = [];
  bool holdExecutionUntilCancelled = false;
  bool _cancelled = false;

  @override
  Future<MediaProbeInfo> probe(String path) async {
    return const MediaProbeInfo(
      width: 1280,
      height: 720,
      fps: 30.0,
      duration: Duration(seconds: 8),
      hasAudio: true,
    );
  }

  @override
  Future<void> execute(
    List<String> args, {
    void Function(double timeSec)? onProgress,
  }) async {
    _cancelled = false;
    commands.add(List<String>.of(args));
    if (holdExecutionUntilCancelled) {
      onProgress?.call(0.5);
      for (var i = 0; i < 100; i++) {
        if (_cancelled) {
          throw const VideoProcessingCancelledException();
        }
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }
    final outPath = args.last;
    File(outPath).writeAsBytesSync(
      <int>[0, 0, 0, 24, 0x66, 0x74, 0x79, 0x70],
      flush: true,
    );
  }

  @override
  Future<void> cancel() async {
    _cancelled = true;
  }
}

Future<void> _pumpUntilExportCompletes(
  WidgetTester tester,
  BatchEditorController controller,
) async {
  for (var i = 0; i < 80; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    if (!controller.isExporting) break;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
  }
  await tester.pumpAndSettle();
}

Future<void> _tapSaveAndWaitExport(
  WidgetTester tester,
  BatchEditorController controller,
) async {
  await tester.tap(find.byKey(const Key('save_button')));
  await _pumpUntilExportCompletes(tester, controller);
}

void main() {
  late Directory workspace;
  late Directory saveFolderA;
  late Directory saveFolderB;
  late Directory tempJobs;
  late String sampleVideo1;
  late String sampleVideo2;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    workspace = await Directory.systemTemp.createTemp('baskeet_ui_test_');
    saveFolderA = Directory(p.join(workspace.path, 'folder_a'))..createSync();
    saveFolderB = Directory(p.join(workspace.path, 'folder_b'))..createSync();
    tempJobs = Directory(p.join(workspace.path, 'temp_jobs'))..createSync();

    sampleVideo1 = p.join(workspace.path, 'clip_one.mp4');
    sampleVideo2 = p.join(workspace.path, 'clip_two.mp4');
    File(sampleVideo1).writeAsBytesSync(<int>[1, 2, 3, 4]);
    File(sampleVideo2).writeAsBytesSync(<int>[5, 6, 7, 8]);
  });

  tearDown(() async {
    if (workspace.existsSync()) {
      await workspace.delete(recursive: true);
    }
  });

  testWidgets(
    'launches multi-video picker on startup, remembers folder on first Save, reuses it across repeated Saves and app restarts, and switches folder on Change Save Folder',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      var videoPickerCalls = 0;
      var directoryPickerCalls = 0;
      var nextDirectoryToReturn = saveFolderA.path;

      final picker = VideoPickerService(
        pickVideosOverride: ({required fromFilesOnIos}) async {
          videoPickerCalls++;
          return <PickedVideoFile>[
            PickedVideoFile(path: sampleVideo1),
            PickedVideoFile(path: sampleVideo2),
          ];
        },
        pickDirectoryOverride: ({initialDirectory}) async {
          directoryPickerCalls++;
          return nextDirectoryToReturn;
        },
      );

      final backend = _StubBackend();
      final exportService = BatchExportService(
        backend: backend,
        iosExportService: IosExportService(isIosOverride: false),
        tempRootProvider: () async => tempJobs,
      );
      final pool = VideoPlayerPool(
        maxActive: 2,
        playerFactory: (_) => _NoopManagedPlayer(),
      );
      addTearDown(pool.dispose);

      final controller = BatchEditorController(
        saveLocationRepository: SaveLocationRepository(isIosOverride: false),
      );

      await tester.pumpWidget(
        BaskeetApp(
          controller: controller,
          homeOverride: BatchEditorScreen(
            pickerService: picker,
            playerPool: pool,
            exportService: exportService,
            probeBackend: backend,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Startup addPostFrameCallback automatically opened video picker and populated 2 rows.
      expect(videoPickerCalls, equals(1));
      expect(controller.items.length, equals(2));

      // Verify compact icon-only toolbar buttons with hover tooltips (zero TextButton / FilledButton / OutlinedButton / Checkbox).
      expect(find.byType(TextButton), findsNothing);
      expect(find.byType(OutlinedButton), findsNothing);
      expect(find.byType(FilledButton), findsNothing);
      expect(find.byType(Checkbox), findsNothing);
      expect(find.byTooltip('Add Videos'), findsOneWidget);
      expect(find.byTooltip('Save New Copies'), findsOneWidget);
      expect(
        find.byTooltip('Change Save Folder (Choose on first Save)'),
        findsOneWidget,
      );
      expect(
        find.byTooltip('Merge Videos (OFF — Click to merge in sequence)'),
        findsOneWidget,
      );

      // 2. Initially Merge Videos is OFF -> Index inputs are disabled and Create new copies icon button is enabled.
      final firstId = controller.items.first.id;
      final secondId = controller.items[1].id;
      var seqField = tester.widget<TextField>(
        find.byKey(Key('sequence_index_input_$firstId')),
      );
      var copiesBtn = tester.widget<IconButton>(
        find.byKey(const Key('create_new_copies_checkbox')),
      );
      expect(seqField.enabled, isFalse);
      expect(copiesBtn.onPressed, isNotNull);

      // 3. Toggling Merge Videos ON enables Index inputs and disables Create new copies icon button!
      await tester.tap(find.byKey(const Key('merge_videos_checkbox')));
      await tester.pumpAndSettle();

      seqField = tester.widget<TextField>(
        find.byKey(Key('sequence_index_input_$firstId')),
      );
      copiesBtn = tester.widget<IconButton>(
        find.byKey(const Key('create_new_copies_checkbox')),
      );
      expect(seqField.enabled, isTrue);
      expect(copiesBtn.onPressed, isNull);
      expect(find.byTooltip('Save Merged Video'), findsOneWidget);

      // 3b. Duplicate sequence index in Merge mode blocks Save before prompting folder picker.
      await tester.enterText(
        find.byKey(Key('sequence_index_input_$secondId')),
        '1',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();
      expect(directoryPickerCalls, equals(0));
      expect(backend.commands, isEmpty);

      // Fix sequence index back to '2' and switch back to Individual + Create new copies.
      await tester.enterText(
        find.byKey(Key('sequence_index_input_$secondId')),
        '2',
      );
      await tester.tap(find.byKey(const Key('merge_videos_checkbox')));
      await tester.pumpAndSettle();

      // 4. First click on Save: prompts folder picker ONCE, remembers saveFolderA, and exports there.
      expect(directoryPickerCalls, equals(0));
      await _tapSaveAndWaitExport(tester, controller);

      expect(directoryPickerCalls, equals(1));
      expect(controller.savedOutputDirectory, equals(saveFolderA.path));
      expect(find.byKey(const Key('export_success_dialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('export_success_ok_button')));
      await tester.pumpAndSettle();

      final folderACount = await tester.runAsync(
        () async => saveFolderA.listSync().whereType<File>().length,
      );
      expect(folderACount, equals(2));

      // 5. Second click on Save: reuses saveFolderA WITHOUT calling pickOutputDirectory again!
      await _tapSaveAndWaitExport(tester, controller);

      expect(
        directoryPickerCalls,
        equals(1),
        reason: 'Remembered folder must be reused without re-opening picker',
      );
      expect(find.byKey(const Key('export_success_dialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('export_success_ok_button')));
      await tester.pumpAndSettle();

      // 6. User clicks "Change Save Folder..." -> picks saveFolderB -> subsequent Save writes to saveFolderB!
      nextDirectoryToReturn = saveFolderB.path;
      await tester.tap(find.byKey(const Key('change_save_folder_button')));
      await tester.pumpAndSettle();

      expect(directoryPickerCalls, equals(2));
      expect(controller.savedOutputDirectory, equals(saveFolderB.path));

      await _tapSaveAndWaitExport(tester, controller);

      expect(directoryPickerCalls, equals(2));
      expect(find.byKey(const Key('export_success_dialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('export_success_ok_button')));
      await tester.pumpAndSettle();

      final folderBCount = await tester.runAsync(
        () async => saveFolderB.listSync().whereType<File>().length,
      );
      expect(folderBCount, equals(2));

      // 7. Simulate app restart with fresh BatchEditorController -> automatically restores saveFolderB!
      final restartedController = BatchEditorController(
        saveLocationRepository: SaveLocationRepository(isIosOverride: false),
      );
      addTearDown(restartedController.dispose);

      await tester.pumpWidget(
        BaskeetApp(
          controller: restartedController,
          homeOverride: BatchEditorScreen(
            key: const ValueKey<String>('restarted_screen'),
            pickerService: picker,
            playerPool: pool,
            exportService: exportService,
            probeBackend: backend,
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(restartedController.savedOutputDirectory, equals(saveFolderB.path));
      await _tapSaveAndWaitExport(tester, restartedController);
      expect(
        directoryPickerCalls,
        equals(2),
        reason: 'Restarted app must reuse persisted saveFolderB without prompting',
      );
      await tester.tap(find.byKey(const Key('export_success_ok_button')));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'unchecking Create new copies requires overwrite confirmation and atomically modifies originals after releasing preview locks',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final picker = VideoPickerService(
        pickVideosOverride: ({required fromFilesOnIos}) async =>
            <PickedVideoFile>[PickedVideoFile(path: sampleVideo1)],
        pickDirectoryOverride: ({initialDirectory}) async => saveFolderA.path,
      );

      final backend = _StubBackend();
      final exportService = BatchExportService(
        backend: backend,
        iosExportService: IosExportService(isIosOverride: false),
        tempRootProvider: () async => tempJobs,
      );
      final pool = VideoPlayerPool(
        maxActive: 2,
        playerFactory: (_) => _NoopManagedPlayer(),
      );
      addTearDown(pool.dispose);

      final controller = BatchEditorController(
        saveLocationRepository: SaveLocationRepository(isIosOverride: false),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        BaskeetApp(
          controller: controller,
          homeOverride: BatchEditorScreen(
            pickerService: picker,
            playerPool: pool,
            exportService: exportService,
            probeBackend: backend,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(pool.activeCount, equals(1));

      // Uncheck "Create new copies"
      await tester.tap(find.byKey(const Key('create_new_copies_checkbox')));
      await tester.pumpAndSettle();
      expect(controller.createNewCopies, isFalse);

      // Tap Save -> Overwrite confirmation dialog appears; Cancel icon button aborts cleanly.
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('overwrite_confirm_dialog')), findsOneWidget);
      expect(find.byTooltip('Cancel'), findsOneWidget);
      expect(find.byTooltip('Modify Originals'), findsOneWidget);
      await tester.tap(find.byKey(const Key('cancel_overwrite_button')));
      await tester.pumpAndSettle();
      expect(backend.commands, isEmpty);

      // Tap Save again -> Confirm Modify Originals -> releases player lock during overwrite, then reloads updated preview!
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_overwrite_button')));
      await _pumpUntilExportCompletes(tester, controller);

      expect(find.byKey(const Key('export_success_dialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('export_success_ok_button')));
      await tester.pumpAndSettle();

      expect(
        pool.activeCount,
        equals(1),
        reason:
            'After Modify Originals completes, VideoPreviewCard must reload the replaced file instead of staying dead',
      );

      final updatedBytes = await tester.runAsync(
        () async => File(sampleVideo1).readAsBytesSync(),
      );
      expect(updatedBytes!.sublist(4, 8), equals([0x66, 0x74, 0x79, 0x70]));
    },
  );

  testWidgets(
    'tapping Cancel inside ExportProgressDialog transitions button to Cancelling..., aborts export, and cleans up',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final picker = VideoPickerService(
        pickVideosOverride: ({required fromFilesOnIos}) async =>
            <PickedVideoFile>[PickedVideoFile(path: sampleVideo1)],
        pickDirectoryOverride: ({initialDirectory}) async => saveFolderA.path,
      );

      final backend = _StubBackend()..holdExecutionUntilCancelled = true;
      final exportService = BatchExportService(
        backend: backend,
        iosExportService: IosExportService(isIosOverride: false),
        tempRootProvider: () async => tempJobs,
      );
      final pool = VideoPlayerPool(
        maxActive: 2,
        playerFactory: (_) => _NoopManagedPlayer(),
      );
      addTearDown(pool.dispose);

      final controller = BatchEditorController(
        saveLocationRepository: SaveLocationRepository(isIosOverride: false),
      );
      addTearDown(controller.dispose);
      await controller.setSavedOutputDirectory(saveFolderA.path);

      await tester.pumpWidget(
        BaskeetApp(
          controller: controller,
          homeOverride: BatchEditorScreen(
            pickerService: picker,
            playerPool: pool,
            exportService: exportService,
            probeBackend: backend,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('save_button')));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)),
        );
        if (find.byKey(const Key('cancel_export_button')).evaluate().isNotEmpty) {
          break;
        }
      }

      expect(find.byKey(const Key('cancel_export_button')), findsOneWidget);
      expect(find.byTooltip('Cancel Export'), findsOneWidget);
      await tester.tap(find.byKey(const Key('cancel_export_button')));
      await tester.pump();
      expect(find.byTooltip('Cancelling...'), findsOneWidget);

      await _pumpUntilExportCompletes(tester, controller);
      expect(find.textContaining('Export cancelled'), findsOneWidget);

      final outFiles = await tester.runAsync(
        () async => saveFolderA.listSync(),
      );
      expect(outFiles, isEmpty);
    },
  );

  test(
    'VideoPickerService.isIosTemporaryPickerPath detects staged flutter_file_picker temp copies',
    () {
      expect(
        VideoPickerService.isIosTemporaryPickerPath(
          '/private/var/mobile/Containers/Data/Application/1234/tmp/flutter_file_picker/UUID/clip.mov',
        ),
        isTrue,
      );
      expect(
        VideoPickerService.isIosTemporaryPickerPath(
          '/private/var/mobile/Containers/Shared/AppGroup/Documents/Field Clips/clip.mov',
        ),
        isFalse,
      );
    },
  );
}
