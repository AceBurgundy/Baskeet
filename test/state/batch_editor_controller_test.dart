import 'dart:io';

import 'package:baskeet/models/video_item_model.dart';
import 'package:baskeet/services/save_location_repository.dart';
import 'package:baskeet/state/batch_editor_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempRoot = await Directory.systemTemp.createTemp('baskeet_state_test_');
  });

  tearDown(() async {
    if (tempRoot.existsSync()) {
      await tempRoot.delete(recursive: true);
    }
  });

  group('SaveLocationRepository & persistent folder contract', () {
    test(
      'prompts when unset, persists across controller restarts, and updates only when changed',
      () async {
        final saveDirA = Directory(p.join(tempRoot.path, 'exports_a'))
          ..createSync(recursive: true);
        final saveDirB = Directory(p.join(tempRoot.path, 'exports_b'))
          ..createSync(recursive: true);

        final repo1 = SaveLocationRepository(isIosOverride: false);
        final controller1 = BatchEditorController(saveLocationRepository: repo1);
        await controller1.initialize();

        expect(controller1.savedOutputDirectory, isNull);
        expect(controller1.needsOutputFolderPrompt, isTrue);

        await controller1.setSavedOutputDirectory(saveDirA.path);
        expect(controller1.savedOutputDirectory, equals(saveDirA.path));
        expect(controller1.needsOutputFolderPrompt, isFalse);

        // Simulate app restart with a brand-new repository and controller.
        final repo2 = SaveLocationRepository(isIosOverride: false);
        final controller2 = BatchEditorController(saveLocationRepository: repo2);
        await controller2.initialize();

        expect(controller2.savedOutputDirectory, equals(saveDirA.path));
        expect(controller2.needsOutputFolderPrompt, isFalse);

        // Switching to Merge mode still reuses the remembered folder without re-prompting.
        controller2.setMergeVideos(true);
        expect(controller2.needsOutputFolderPrompt, isFalse);

        // User explicitly chooses another folder.
        await controller2.setSavedOutputDirectory(saveDirB.path);
        expect(controller2.savedOutputDirectory, equals(saveDirB.path));

        final controller3 = BatchEditorController(
          saveLocationRepository: SaveLocationRepository(isIosOverride: false),
        );
        await controller3.initialize();
        expect(controller3.savedOutputDirectory, equals(saveDirB.path));
      },
    );

    test(
      'returns null and sets needsOutputFolderPrompt=true if remembered folder was deleted on disk',
      () async {
        final ephemeralDir = Directory(p.join(tempRoot.path, 'deleted_later'))
          ..createSync(recursive: true);

        final controller1 = BatchEditorController(
          saveLocationRepository: SaveLocationRepository(isIosOverride: false),
        );
        await controller1.initialize();
        await controller1.setSavedOutputDirectory(ephemeralDir.path);
        expect(controller1.needsOutputFolderPrompt, isFalse);

        // Delete directory externally.
        await ephemeralDir.delete(recursive: true);
        expect(controller1.needsOutputFolderPrompt, isTrue);

        // Restarting app cleanly detects missing directory and returns null.
        final controller2 = BatchEditorController(
          saveLocationRepository: SaveLocationRepository(isIosOverride: false),
        );
        await controller2.initialize();
        expect(controller2.savedOutputDirectory, isNull);
        expect(controller2.needsOutputFolderPrompt, isTrue);
      },
    );

    test('invokes iOS security-scoped bookmark channel on iOS', () async {
      final iosFolder = Directory(p.join(tempRoot.path, 'ios_files_dir'))
        ..createSync(recursive: true);
      const channel = MethodChannel('baskeet/test_bookmarks');
      final calls = <MethodCall>[];

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            if (call.method == 'saveFolderBookmark') {
              return iosFolder.path;
            }
            if (call.method == 'resolveFolderBookmark') {
              return iosFolder.path;
            }
            return true;
          });

      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      final repo = SaveLocationRepository(
        bookmarkChannel: channel,
        isIosOverride: true,
      );
      await repo.saveDirectory(iosFolder.path);
      final resolved = await repo.loadSavedDirectory();

      expect(resolved, equals(iosFolder.path));
      expect(
        calls.map((c) => c.method),
        containsAll(['saveFolderBookmark', 'resolveFolderBookmark']),
      );
    });
  });

  group('BatchEditorController trim clamping, sequence index & save modes', () {
    test('auto-seeds sequence indices 1..N and sorts orderedItemsForMerge', () {
      final controller = BatchEditorController(
        saveLocationRepository: SaveLocationRepository(isIosOverride: false),
      );
      controller.addVideoPaths([
        r'C:\clips\a.mp4',
        r'C:\clips\b.mp4',
        r'C:\clips\c.mp4',
      ]);

      expect(
        controller.items.map((e) => e.sequenceIndexText).toList(),
        equals(['1', '2', '3']),
      );

      // Reorder to 3, 1, 2 in Merge mode.
      controller.setMergeVideos(true);
      controller.updateSequenceIndex(controller.items[0].id, '3');
      controller.updateSequenceIndex(controller.items[1].id, '1');
      controller.updateSequenceIndex(controller.items[2].id, '2');

      final validation = controller.validateForSave();
      expect(validation.isValid, isTrue);

      final ordered = controller.orderedItemsForMerge();
      expect(
        ordered.map((e) => e.filename).toList(),
        equals(['b.mp4', 'c.mp4', 'a.mp4']),
      );
    });

    test('blocks Save on blank, non-positive, or duplicate Merge indices', () {
      final controller = BatchEditorController(
        saveLocationRepository: SaveLocationRepository(isIosOverride: false),
      );
      controller.addVideoPaths([r'C:\clips\one.mp4', r'C:\clips\two.mp4']);
      controller.setMergeVideos(true);

      // Duplicate index 2.
      controller.updateSequenceIndex(controller.items[0].id, '2');
      controller.updateSequenceIndex(controller.items[1].id, '2');
      var res = controller.validateForSave();
      expect(res.isValid, isFalse);
      expect(res.sequenceErrors.length, equals(2));

      // Blank index.
      controller.updateSequenceIndex(controller.items[0].id, '   ');
      res = controller.validateForSave();
      expect(res.isValid, isFalse);
      expect(res.sequenceErrors[controller.items[0].id], isNotNull);

      // Turning Merge OFF clears sequence index errors and allows individual save!
      controller.setMergeVideos(false);
      res = controller.validateForSave();
      expect(res.isValid, isTrue);
      expect(controller.sequenceErrors, isEmpty);
    });

    test('enforces >= 0.20s minimum trim span on updateTrimRange', () {
      final controller = BatchEditorController(
        saveLocationRepository: SaveLocationRepository(isIosOverride: false),
      );
      controller.addVideoPaths(
        [r'C:\clips\trim.mp4'],
        initialDuration: const Duration(seconds: 5),
      );
      final id = controller.items.first.id;

      // Attempt to collapse end onto start at 2.00s.
      controller.updateTrimRange(
        id,
        const Duration(milliseconds: 2000),
        const Duration(milliseconds: 2050),
      );

      final updated = controller.items.first;
      expect(
        updated.trimmedDuration >= kMinTrimSpan,
        isTrue,
        reason: 'Trimmed span was ${updated.trimmedDuration}',
      );
    });

    test('toggles Create new copies availability and overwrite confirmation', () {
      final controller = BatchEditorController(
        saveLocationRepository: SaveLocationRepository(isIosOverride: false),
      );
      controller.addVideoPaths([r'C:\clips\orig.mp4']);

      expect(controller.isCreateNewCopiesEnabled, isTrue);
      expect(controller.requiresOverwriteConfirmation, isFalse);

      // Uncheck Create new copies -> Modify originals in place.
      controller.setCreateNewCopies(false);
      expect(controller.createNewCopies, isFalse);
      expect(controller.requiresOverwriteConfirmation, isTrue);
      expect(controller.needsOutputFolderPrompt, isFalse);

      // Checking Merge Videos disables Create new copies checkbox and uses output folder.
      controller.setMergeVideos(true);
      expect(controller.isCreateNewCopiesEnabled, isFalse);
      expect(controller.requiresOverwriteConfirmation, isFalse);
      expect(controller.needsOutputFolderPrompt, isTrue);
    });

    test(
      'preserves user trimStart when secondary ffprobe reports slightly shorter container duration',
      () {
        final controller = BatchEditorController(
          saveLocationRepository: SaveLocationRepository(isIosOverride: false),
        );
        controller.addVideoPaths([r'C:\clips\probe_race.mp4']);
        final id = controller.items.first.id;

        // Player metadata arrives first with 10.050s.
        controller.applyProbeInfo(
          id,
          duration: const Duration(milliseconds: 10050),
          width: 1920,
          height: 1080,
          fps: 30.0,
          hasAudio: true,
        );

        // User trims start to 3.000s (range [3.000s .. 10.050s]).
        controller.updateTrimRange(
          id,
          const Duration(milliseconds: 3000),
          const Duration(milliseconds: 10050),
        );
        expect(
          controller.items.first.trimStart,
          equals(const Duration(milliseconds: 3000)),
        );

        // Background ffprobe finishes later with 10.020s (30ms shorter).
        controller.applyProbeInfo(
          id,
          duration: const Duration(milliseconds: 10020),
          width: 1920,
          height: 1080,
          fps: 29.97,
          hasAudio: true,
        );

        expect(
          controller.items.first.trimStart,
          equals(const Duration(milliseconds: 3000)),
          reason: 'Secondary probe must not erase user trimStart edit',
        );
        expect(
          controller.items.first.trimEnd,
          equals(const Duration(milliseconds: 10020)),
        );
      },
    );

    test(
      'blocks Modify Originals when duplicate sourcePath entries or non-MP4/MOV/MKV containers are present',
      () {
        final controller = BatchEditorController(
          saveLocationRepository: SaveLocationRepository(isIosOverride: false),
        );
        controller.addVideoPaths([
          r'D:\Videos\Same_Clip.mp4',
          r'd:\videos\same_clip.mp4',
        ]);
        controller.setCreateNewCopies(false);

        final dupValidation = controller.validateForSave();
        expect(
          dupValidation.isValid,
          isFalse,
          reason:
              'In-place overwrite of duplicate sourcePath would clobber the file on cut 1 and break cut 2',
        );

        //Create new copies and Merge modes still allow multiple cuts from the same source file.
        controller.setCreateNewCopies(true);
        expect(controller.validateForSave().isValid, isTrue);

        // Non-H.264/AAC-compatible container (.webm) cannot be overwritten in-place with MP4 bytes.
        controller.clearVideos();
        controller.addVideoPaths([r'D:\Videos\browser_capture.webm']);
        controller.setCreateNewCopies(false);
        expect(
          controller.validateForSave().isValid,
          isFalse,
          reason: 'Cannot overwrite .webm in place with H.264/AAC MP4 mux',
        );
      },
    );
  });
}
