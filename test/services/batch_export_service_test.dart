import 'dart:io';

import 'package:baskeet/models/export_options.dart';
import 'package:baskeet/models/media_probe_info.dart';
import 'package:baskeet/models/video_item_model.dart';
import 'package:baskeet/services/batch_export_service.dart';
import 'package:baskeet/services/ios_export_service.dart';
import 'package:baskeet/services/video_processing_backend.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class FakeVideoBackend implements VideoProcessingBackend {
  final List<List<String>> executedCommands = [];
  bool failOnSecondClip = false;
  int _renderCalls = 0;

  @override
  Future<MediaProbeInfo> probe(String path) async {
    return const MediaProbeInfo(
      width: 1280,
      height: 720,
      fps: 30.0,
      duration: Duration(seconds: 10),
      hasAudio: true,
    );
  }

  @override
  Future<void> execute(
    List<String> args, {
    void Function(double timeSec)? onProgress,
  }) async {
    executedCommands.add(List<String>.of(args));
    final outputPath = args.last;

    if (!args.contains('concat')) {
      _renderCalls++;
      if (failOnSecondClip && _renderCalls == 2) {
        throw const VideoProcessingException('Simulated FFmpeg failure');
      }
    }

    onProgress?.call(1.0);
    await File(outputPath).writeAsBytes(
      <int>[0x00, 0x00, 0x00, 0x18, 0x66, 0x74, 0x79, 0x70],
      flush: true,
    );
  }

  @override
  Future<void> cancel() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory workspace;
  late Directory sourceDir;
  late Directory exportDir;
  late Directory tempRoot;

  setUp(() async {
    workspace = await Directory.systemTemp.createTemp('baskeet_export_test_');
    sourceDir = Directory(p.join(workspace.path, 'sources'))..createSync();
    exportDir = Directory(p.join(workspace.path, 'remembered_exports'))
      ..createSync();
    tempRoot = Directory(p.join(workspace.path, 'temp_jobs'))..createSync();
  });

  tearDown(() async {
    if (workspace.existsSync()) {
      await workspace.delete(recursive: true);
    }
  });

  VideoItemModel makeClip(String name, String seq, {String cat = 'Forage', String step = 'Chopping'}) {
    final path = p.join(sourceDir.path, name);
    File(path).writeAsBytesSync(<int>[1, 2, 3, 4, 5], flush: true);
    return VideoItemModel(
      id: name,
      sourcePath: path,
      filename: name,
      duration: const Duration(seconds: 10),
      trimStart: const Duration(seconds: 1),
      trimEnd: const Duration(seconds: 4),
      mainCategory: cat,
      stepLabel: step,
      sequenceIndexText: seq,
    );
  }

  test(
    'Merge mode orders clips by sequence index, writes merged MP4 into remembered outputDirectory, and deletes job tempDir',
    () async {
      final backend = FakeVideoBackend();
      final service = BatchExportService(
        backend: backend,
        iosExportService: IosExportService(isIosOverride: false),
        tempRootProvider: () async => tempRoot,
      );

      final clipA = makeClip('first_selected.mp4', '2', cat: 'Feeding');
      final clipB = makeClip('second_selected.mp4', '1', cat: 'Forage');

      final res = await service.runBatch(
        items: [clipA, clipB],
        options: const ExportOptions(mergeVideos: true),
        outputDirectory: exportDir.path,
      );

      expect(res.wasMerged, isTrue);
      expect(res.outputFiles.length, equals(1));
      expect(File(res.outputFiles.first).existsSync(), isTrue);
      expect(p.dirname(res.outputFiles.first), equals(exportDir.path));

      // Verify sequence index 1 (second_selected.mp4) was rendered BEFORE index 2 (first_selected.mp4).
      expect(backend.executedCommands.length, equals(3)); // 2 clips + 1 concat
      expect(
        backend.executedCommands[0],
        contains(clipB.sourcePath),
      );
      expect(
        backend.executedCommands[1],
        contains(clipA.sourcePath),
      );

      // Verify temp job folder was completely deleted in finally.
      expect(tempRoot.listSync(), isEmpty);
    },
  );

  test(
    'Individual + createNewCopies=true writes collision-safe copies into remembered outputDirectory without touching originals',
    () async {
      final backend = FakeVideoBackend();
      final service = BatchExportService(
        backend: backend,
        iosExportService: IosExportService(isIosOverride: false),
        tempRootProvider: () async => tempRoot,
      );

      final clip = makeClip('barn_clean.mp4', '1');
      final origBytes = File(clip.sourcePath).readAsBytesSync();

      final res1 = await service.runBatch(
        items: [clip],
        options: const ExportOptions(mergeVideos: false, createNewCopies: true),
        outputDirectory: exportDir.path,
      );
      final res2 = await service.runBatch(
        items: [clip],
        options: const ExportOptions(mergeVideos: false, createNewCopies: true),
        outputDirectory: exportDir.path,
      );

      expect(
        p.basename(res1.outputFiles.first),
        equals('barn_clean_trimmed_labeled.mp4'),
      );
      expect(
        p.basename(res2.outputFiles.first),
        equals('barn_clean_trimmed_labeled_2.mp4'),
      );
      // Original file bytes remain untouched!
      expect(File(clip.sourcePath).readAsBytesSync(), equals(origBytes));
      expect(tempRoot.listSync(), isEmpty);
    },
  );

  test(
    'Individual + createNewCopies=false releases file locks, atomically overwrites originals, and preserves untouched originals on failure',
    () async {
      final backend = FakeVideoBackend();
      var locksReleased = false;
      final service = BatchExportService(
        backend: backend,
        iosExportService: IosExportService(isIosOverride: false),
        tempRootProvider: () async => tempRoot,
      );

      final clip1 = makeClip('orig_one.mp4', '1');
      final clip2 = makeClip('orig_two.mp4', '2');
      final origTwoInitialBytes = File(clip2.sourcePath).readAsBytesSync();

      backend.failOnSecondClip = true;

      await expectLater(
        () => service.runBatch(
          items: [clip1, clip2],
          options: const ExportOptions(
            mergeVideos: false,
            createNewCopies: false,
          ),
          releaseFileLocks: () async {
            locksReleased = true;
          },
        ),
        throwsA(isA<VideoProcessingException>()),
      );

      expect(locksReleased, isTrue);
      // Clip 1 was atomically updated with valid MP4 header; Clip 2 stayed untouched with zero leftover .bak/.tmp!
      expect(
        File(clip1.sourcePath).readAsBytesSync().sublist(4, 8),
        equals([0x66, 0x74, 0x79, 0x70]),
      );
      expect(
        File(clip2.sourcePath).readAsBytesSync(),
        equals(origTwoInitialBytes),
      );
      expect(
        sourceDir.listSync().map((e) => p.basename(e.path)).toSet(),
        equals({'orig_one.mp4', 'orig_two.mp4'}),
      );
      expect(tempRoot.listSync(), isEmpty);
    },
  );

  test(
    'Individual + createNewCopies=false rejects duplicate sourcePath entries before modifying any file',
    () async {
      final backend = FakeVideoBackend();
      final service = BatchExportService(
        backend: backend,
        iosExportService: IosExportService(isIosOverride: false),
        tempRootProvider: () async => tempRoot,
      );

      final clipA = makeClip('shared_source.mp4', '1');
      final origBytes = File(clipA.sourcePath).readAsBytesSync();
      final clipA2 = clipA.copyWith(
        id: 'shared_source_cut2',
        trimStart: const Duration(seconds: 5),
        trimEnd: const Duration(seconds: 8),
        sequenceIndexText: '2',
      );

      await expectLater(
        () => service.runBatch(
          items: [clipA, clipA2],
          options: const ExportOptions(
            mergeVideos: false,
            createNewCopies: false,
          ),
        ),
        throwsA(isA<VideoProcessingException>()),
      );

      expect(backend.executedCommands, isEmpty);
      expect(File(clipA.sourcePath).readAsBytesSync(), equals(origBytes));
      expect(tempRoot.listSync(), isEmpty);
    },
  );
}
