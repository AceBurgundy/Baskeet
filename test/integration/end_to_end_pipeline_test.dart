import 'dart:convert';
import 'dart:io';

import 'package:baskeet/models/batch_job_progress.dart';
import 'package:baskeet/models/export_options.dart';
import 'package:baskeet/models/video_item_model.dart';
import 'package:baskeet/services/batch_export_service.dart';
import 'package:baskeet/services/ios_export_service.dart';
import 'package:baskeet/services/overlay_renderer.dart';
import 'package:baskeet/services/process_ffmpeg_backend.dart';
import 'package:baskeet/services/video_processing_backend.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _DetailedProbe {
  final String? videoCodec;
  final String? audioCodec;
  final String? pixFmt;
  final int width;
  final int height;
  final double durationSec;

  const _DetailedProbe({
    required this.videoCodec,
    required this.audioCodec,
    required this.pixFmt,
    required this.width,
    required this.height,
    required this.durationSec,
  });
}

Future<_DetailedProbe> _ffprobeDetailed(String filePath) async {
  final res = await Process.run(
    'ffprobe',
    <String>[
      '-v',
      'error',
      '-print_format',
      'json',
      '-show_format',
      '-show_streams',
      filePath,
    ],
    stdoutEncoding: utf8,
    stderrEncoding: utf8,
    runInShell: false,
  );
  if (res.exitCode != 0) {
    fail('ffprobe failed for "$filePath": ${res.stderr}');
  }

  final map = jsonDecode(res.stdout as String) as Map<String, dynamic>;
  final streams = (map['streams'] as List<dynamic>? ?? const <dynamic>[])
      .whereType<Map<String, dynamic>>()
      .toList();
  final format = map['format'] as Map<String, dynamic>? ?? const {};

  String? vCodec;
  String? aCodec;
  String? pixFmt;
  var width = 0;
  var height = 0;

  for (final s in streams) {
    final type = s['codec_type']?.toString();
    if (type == 'video' && vCodec == null) {
      vCodec = s['codec_name']?.toString();
      pixFmt = s['pix_fmt']?.toString();
      width = (s['width'] as num?)?.toInt() ?? 0;
      height = (s['height'] as num?)?.toInt() ?? 0;
    } else if (type == 'audio' && aCodec == null) {
      aCodec = s['codec_name']?.toString();
    }
  }

  final durSec = double.tryParse(format['duration']?.toString() ?? '') ?? 0.0;
  return _DetailedProbe(
    videoCodec: vCodec,
    audioCodec: aCodec,
    pixFmt: pixFmt,
    width: width,
    height: height,
    durationSec: durSec,
  );
}

Future<void> _synthesizeClip({
  required String outPath,
  required double durationSec,
  required bool withAudio,
  int width = 1280,
  int height = 720,
}) async {
  final args = <String>[
    '-y',
    '-hide_banner',
    '-loglevel',
    'error',
    '-f',
    'lavfi',
    '-i',
    'testsrc2=size=${width}x$height:rate=30:duration=$durationSec',
    if (withAudio) ...[
      '-f',
      'lavfi',
      '-i',
      'sine=frequency=440:sample_rate=48000:duration=$durationSec',
    ],
    '-c:v',
    'libx264',
    '-preset',
    'ultrafast',
    '-pix_fmt',
    'yuv420p',
    if (withAudio) ...[
      '-c:a',
      'aac',
      '-b:a',
      '128k',
    ] else
      '-an',
    outPath,
  ];
  final res = await Process.run('ffmpeg', args, runInShell: false);
  if (res.exitCode != 0) {
    fail('Failed to synthesize test clip "$outPath": ${res.stderr}');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const externalRealClip1 =
      r'D:\Pictures\Boy Gatas\Keven\Feeding Livestock - Black White Jersey - Pouring Feed into Bucket.mp4';
  const externalRealClip2 =
      r'D:\Pictures\Boy Gatas\None\Farm Chores - Black White Jersey - Chatting in Barn Area.mp4';

  late Directory rootTemp;
  late String seed4kClip1Path;
  late String seed4kClip2Path;
  late String seed720Clip2Path;
  int? ext1InitialLength;
  DateTime? ext1InitialMtime;
  int? ext2InitialLength;
  DateTime? ext2InitialMtime;

  setUpAll(() async {
    final backend = ProcessFfmpegBackend();
    final available = await backend.isAvailable();
    expect(
      available,
      isTrue,
      reason: 'Real ffmpeg and ffprobe must be available on PATH for E2E tests',
    );

    rootTemp = await Directory.systemTemp.createTemp(
      'baskeet e2e spaced workspace ',
    );
    final seedsDir = Directory(p.join(rootTemp.path, 'seed clips'))
      ..createSync(recursive: true);

    seed4kClip1Path = p.join(seedsDir.path, 'real_seed_one.mp4');
    seed4kClip2Path = p.join(seedsDir.path, 'real_seed_two.mp4');
    seed720Clip2Path = p.join(seedsDir.path, 'real_seed_two_720p.mp4');

    final extFile1 = File(externalRealClip1);
    final extFile2 = File(externalRealClip2);
    if (extFile1.existsSync() && extFile2.existsSync()) {
      ext1InitialLength = extFile1.lengthSync();
      ext1InitialMtime = extFile1.lastModifiedSync();
      ext2InitialLength = extFile2.lengthSync();
      ext2InitialMtime = extFile2.lastModifiedSync();

      // Copy unmodified real Boy Gatas camera MP4s into isolated temp workspace.
      await extFile1.copy(seed4kClip1Path);
      await extFile2.copy(seed4kClip2Path);

      // Prepare one 720p copy of real clip 2 to exercise mixed-resolution / fast H.264 inputs alongside 4K HEVC.
      final downscaleRes = await Process.run(
        'ffmpeg',
        <String>[
          '-y',
          '-hide_banner',
          '-loglevel',
          'error',
          '-i',
          seed4kClip2Path,
          '-vf',
          'scale=1280:720',
          '-c:v',
          'libx264',
          '-preset',
          'ultrafast',
          '-pix_fmt',
          'yuv420p',
          '-c:a',
          'copy',
          seed720Clip2Path,
        ],
        runInShell: false,
      );
      if (downscaleRes.exitCode != 0) {
        await File(seed4kClip2Path).copy(seed720Clip2Path);
      }
    } else {
      await _synthesizeClip(
        outPath: seed4kClip1Path,
        durationSec: 6.0,
        withAudio: true,
      );
      await _synthesizeClip(
        outPath: seed4kClip2Path,
        durationSec: 5.2,
        withAudio: true,
      );
      await File(seed4kClip2Path).copy(seed720Clip2Path);
    }
  });

  tearDownAll(() async {
    // Verify original external files in D:\Pictures\Boy Gatas were NEVER modified.
    if (ext1InitialLength != null && ext1InitialMtime != null) {
      final f1 = File(externalRealClip1);
      expect(f1.existsSync(), isTrue);
      expect(f1.lengthSync(), equals(ext1InitialLength));
      expect(f1.lastModifiedSync(), equals(ext1InitialMtime));
    }
    if (ext2InitialLength != null && ext2InitialMtime != null) {
      final f2 = File(externalRealClip2);
      expect(f2.existsSync(), isTrue);
      expect(f2.lengthSync(), equals(ext2InitialLength));
      expect(f2.lastModifiedSync(), equals(ext2InitialMtime));
    }

    if (rootTemp.existsSync()) {
      await rootTemp.delete(recursive: true);
    }
  });

  test(
    '1. Merge Mode: reversed sequence indices (2, 1), distinct trim slices [1s..4s] & [0.5s..3.5s], two-box Google Sans labels, H.264+AAC ~6.0s output, zero leftover temp files',
    () async {
      final caseDir = Directory(p.join(rootTemp.path, 'case 1 merge'))
        ..createSync();
      final sourcesDir = Directory(p.join(caseDir.path, 'input sources'))
        ..createSync();
      final outDir = Directory(p.join(caseDir.path, 'remembered output'))
        ..createSync();
      final tempJobsDir = Directory(p.join(caseDir.path, 'temp jobs'))
        ..createSync();

      final clipAPath = p.join(sourcesDir.path, 'pouring_feed.mp4');
      final clipBPath = p.join(sourcesDir.path, 'chatting_barn.mp4');
      await File(seed4kClip1Path).copy(clipAPath);
      await File(seed4kClip2Path).copy(clipBPath);

      final backend = ProcessFfmpegBackend();
      final probeA = await backend.probe(clipAPath);
      final probeB = await backend.probe(clipBPath);

      final items = <VideoItemModel>[
        VideoItemModel(
          id: 'clip_a',
          sourcePath: clipAPath,
          filename: 'pouring_feed.mp4',
          duration: probeA.duration,
          trimStart: const Duration(milliseconds: 1000),
          trimEnd: const Duration(milliseconds: 4000), // 3.0s
          mainCategory: 'Feeding Livestock',
          stepLabel: 'Pouring Feed into Bucket',
          sequenceIndexText: '2',
          width: probeA.width,
          height: probeA.height,
          fps: probeA.fps,
          hasAudio: probeA.hasAudio,
          isProbed: true,
        ),
        VideoItemModel(
          id: 'clip_b',
          sourcePath: clipBPath,
          filename: 'chatting_barn.mp4',
          duration: probeB.duration,
          trimStart: const Duration(milliseconds: 500),
          trimEnd: const Duration(milliseconds: 3500), // 3.0s
          mainCategory: 'Farm Chores',
          stepLabel: 'Inspecting Barn Walkway',
          sequenceIndexText: '1',
          width: probeB.width,
          height: probeB.height,
          fps: probeB.fps,
          hasAudio: probeB.hasAudio,
          isProbed: true,
        ),
      ];

      final service = BatchExportService(
        backend: backend,
        overlayRenderer: const OverlayRenderer(),
        iosExportService: IosExportService(isIosOverride: false),
        tempRootProvider: () async => tempJobsDir,
      );

      final phases = <BatchExportPhase>[];
      final result = await service.runBatch(
        items: items,
        options: const ExportOptions(mergeVideos: true),
        outputDirectory: outDir.path,
        onProgress: (prog) => phases.add(prog.phase),
      );

      expect(result.wasMerged, isTrue);
      expect(result.modifiedOriginals, isFalse);
      expect(result.outputDirectory, equals(outDir.path));
      expect(result.outputFiles.length, equals(1));
      expect(phases.last, equals(BatchExportPhase.completed));

      final mergedFile = File(result.outputFiles.first);
      expect(mergedFile.existsSync(), isTrue);
      expect(p.basename(mergedFile.path), startsWith('baskeet_merged_'));
      expect(mergedFile.lengthSync(), greaterThan(10000));

      final detailed = await _ffprobeDetailed(mergedFile.path);
      expect(detailed.videoCodec, equals('h264'));
      expect(detailed.audioCodec, equals('aac'));
      expect(detailed.pixFmt, equals('yuv420p'));
      expect(detailed.durationSec, closeTo(6.0, 0.5));

      // Zero leftover temporary files in tempJobsDir or outDir.
      expect(tempJobsDir.listSync(), isEmpty);
      expect(
        outDir.listSync().map((e) => p.basename(e.path)).toList(),
        equals(<String>[p.basename(mergedFile.path)]),
      );
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    '2. Individual + Create New Copies: writes 2 trimmed & labelled MP4s into remembered folder while keeping source files byte-identical',
    () async {
      final caseDir = Directory(p.join(rootTemp.path, 'case 2 copies'))
        ..createSync();
      final sourcesDir = Directory(p.join(caseDir.path, 'input sources'))
        ..createSync();
      final outDir = Directory(p.join(caseDir.path, 'remembered output'))
        ..createSync();
      final tempJobsDir = Directory(p.join(caseDir.path, 'temp jobs'))
        ..createSync();

      final src1 = p.join(sourcesDir.path, 'feed_bucket.mp4');
      final src2 = p.join(sourcesDir.path, 'barn_chat.mp4');
      await File(seed4kClip1Path).copy(src1);
      await File(seed720Clip2Path).copy(src2);

      final origBytes1 = await File(src1).readAsBytes();
      final origBytes2 = await File(src2).readAsBytes();

      final backend = ProcessFfmpegBackend();
      final probe1 = await backend.probe(src1);
      final probe2 = await backend.probe(src2);

      final items = <VideoItemModel>[
        VideoItemModel(
          id: 'copy_1',
          sourcePath: src1,
          filename: 'feed_bucket.mp4',
          duration: probe1.duration,
          trimStart: const Duration(milliseconds: 1000),
          trimEnd: const Duration(milliseconds: 3500), // 2.5s
          mainCategory: 'Feeding',
          stepLabel: 'Pouring Feed',
          sequenceIndexText: '1',
          width: probe1.width,
          height: probe1.height,
          fps: probe1.fps,
          hasAudio: probe1.hasAudio,
          isProbed: true,
        ),
        VideoItemModel(
          id: 'copy_2',
          sourcePath: src2,
          filename: 'barn_chat.mp4',
          duration: probe2.duration,
          trimStart: const Duration(milliseconds: 500),
          trimEnd: const Duration(milliseconds: 2500), // 2.0s
          mainCategory: 'Farm Job',
          stepLabel: '', // Single-box Main Category only
          sequenceIndexText: '2',
          width: probe2.width,
          height: probe2.height,
          fps: probe2.fps,
          hasAudio: probe2.hasAudio,
          isProbed: true,
        ),
      ];

      final service = BatchExportService(
        backend: backend,
        overlayRenderer: const OverlayRenderer(),
        iosExportService: IosExportService(isIosOverride: false),
        tempRootProvider: () async => tempJobsDir,
      );

      final result = await service.runBatch(
        items: items,
        options: const ExportOptions(mergeVideos: false, createNewCopies: true),
        outputDirectory: outDir.path,
      );

      expect(result.wasMerged, isFalse);
      expect(result.modifiedOriginals, isFalse);
      expect(result.outputFiles.length, equals(2));
      expect(
        result.outputFiles.map(p.basename).toList(),
        equals(<String>[
          'feed_bucket_trimmed_labeled.mp4',
          'barn_chat_trimmed_labeled.mp4',
        ]),
      );

      final probeOut1 = await _ffprobeDetailed(result.outputFiles[0]);
      final probeOut2 = await _ffprobeDetailed(result.outputFiles[1]);
      expect(probeOut1.videoCodec, equals('h264'));
      expect(probeOut1.audioCodec, equals('aac'));
      expect(probeOut1.durationSec, closeTo(2.5, 0.4));

      expect(probeOut2.videoCodec, equals('h264'));
      expect(probeOut2.audioCodec, equals('aac'));
      expect(probeOut2.durationSec, closeTo(2.0, 0.4));

      // Source files must remain 100% byte-identical!
      expect(await File(src1).readAsBytes(), equals(origBytes1));
      expect(await File(src2).readAsBytes(), equals(origBytes2));

      // Zero leftover temporary files.
      expect(tempJobsDir.listSync(), isEmpty);
      expect(
        outDir.listSync().map((e) => p.basename(e.path)).toSet(),
        equals({
          'feed_bucket_trimmed_labeled.mp4',
          'barn_chat_trimmed_labeled.mp4',
        }),
      );
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    '3. Individual + Modify Originals: releases file locks, atomically replaces originals in place with trimmed durations, and leaves zero .bak or .tmp files',
    () async {
      final caseDir = Directory(p.join(rootTemp.path, 'case 3 inplace'))
        ..createSync();
      final inplaceDir = Directory(p.join(caseDir.path, 'editable originals'))
        ..createSync();
      final tempJobsDir = Directory(p.join(caseDir.path, 'temp jobs'))
        ..createSync();

      final orig1 = p.join(inplaceDir.path, 'editable_one.mp4');
      final orig2 = p.join(inplaceDir.path, 'editable_two.mp4');
      await File(seed4kClip1Path).copy(orig1);
      await File(seed720Clip2Path).copy(orig2);

      final backend = ProcessFfmpegBackend();
      final before1 = await backend.probe(orig1);
      final before2 = await backend.probe(orig2);
      expect(before1.duration.inMilliseconds, greaterThan(4500));
      expect(before2.duration.inMilliseconds, greaterThan(4500));

      final items = <VideoItemModel>[
        VideoItemModel(
          id: 'inplace_1',
          sourcePath: orig1,
          filename: 'editable_one.mp4',
          duration: before1.duration,
          trimStart: const Duration(milliseconds: 1000),
          trimEnd: const Duration(milliseconds: 3200), // 2.2s
          mainCategory: 'Milking Practice',
          stepLabel: 'In-Place Update 1',
          sequenceIndexText: '1',
          width: before1.width,
          height: before1.height,
          fps: before1.fps,
          hasAudio: before1.hasAudio,
          isProbed: true,
        ),
        VideoItemModel(
          id: 'inplace_2',
          sourcePath: orig2,
          filename: 'editable_two.mp4',
          duration: before2.duration,
          trimStart: const Duration(milliseconds: 500),
          trimEnd: const Duration(milliseconds: 2300), // 1.8s
          mainCategory: 'Forage',
          stepLabel: 'In-Place Update 2',
          sequenceIndexText: '2',
          width: before2.width,
          height: before2.height,
          fps: before2.fps,
          hasAudio: before2.hasAudio,
          isProbed: true,
        ),
      ];

      var releasedLocks = false;
      final service = BatchExportService(
        backend: backend,
        overlayRenderer: const OverlayRenderer(),
        iosExportService: IosExportService(isIosOverride: false),
        tempRootProvider: () async => tempJobsDir,
      );

      final result = await service.runBatch(
        items: items,
        options: const ExportOptions(
          mergeVideos: false,
          createNewCopies: false,
        ),
        releaseFileLocks: () async {
          releasedLocks = true;
        },
      );

      expect(releasedLocks, isTrue);
      expect(result.wasMerged, isFalse);
      expect(result.modifiedOriginals, isTrue);
      expect(result.outputDirectory, isNull);
      expect(result.outputFiles, equals(<String>[orig1, orig2]));

      final after1 = await _ffprobeDetailed(orig1);
      final after2 = await _ffprobeDetailed(orig2);
      expect(after1.videoCodec, equals('h264'));
      expect(after1.audioCodec, equals('aac'));
      expect(after1.durationSec, closeTo(2.2, 0.4));

      expect(after2.videoCodec, equals('h264'));
      expect(after2.audioCodec, equals('aac'));
      expect(after2.durationSec, closeTo(1.8, 0.4));

      // Zero .baskeet_bak or hidden .tmp files left behind!
      expect(
        inplaceDir.listSync().map((e) => p.basename(e.path)).toSet(),
        equals({'editable_one.mp4', 'editable_two.mp4'}),
      );
      expect(tempJobsDir.listSync(), isEmpty);
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    "4. Edge Case: silent clip (no audio stream) + filenames with spaces & single quotes merge cleanly with synthesized stereo AAC",
    () async {
      final caseDir = Directory(p.join(rootTemp.path, "case 4 'quotes' & silent"))
        ..createSync();
      final outDir = Directory(p.join(caseDir.path, 'merged out'))..createSync();
      final tempJobsDir = Directory(p.join(caseDir.path, 'temp jobs'))
        ..createSync();

      final silentPath = p.join(caseDir.path, "silent worker's clip 1.mp4");
      final voicedPath = p.join(caseDir.path, "voiced worker's clip 2.mp4");
      await _synthesizeClip(
        outPath: silentPath,
        durationSec: 2.6,
        withAudio: false,
        width: 854,
        height: 480,
      );
      await _synthesizeClip(
        outPath: voicedPath,
        durationSec: 2.6,
        withAudio: true,
        width: 854,
        height: 480,
      );

      final backend = ProcessFfmpegBackend();
      final pSilent = await backend.probe(silentPath);
      final pVoiced = await backend.probe(voicedPath);
      expect(pSilent.hasAudio, isFalse);
      expect(pVoiced.hasAudio, isTrue);

      final service = BatchExportService(
        backend: backend,
        overlayRenderer: const OverlayRenderer(),
        iosExportService: IosExportService(isIosOverride: false),
        tempRootProvider: () async => tempJobsDir,
      );

      final result = await service.runBatch(
        items: <VideoItemModel>[
          VideoItemModel(
            id: 's1',
            sourcePath: silentPath,
            filename: p.basename(silentPath),
            duration: pSilent.duration,
            trimStart: const Duration(milliseconds: 200),
            trimEnd: const Duration(milliseconds: 1700), // 1.5s
            mainCategory: 'Silage Making',
            stepLabel: "Compacting Worker's Sack",
            sequenceIndexText: '1',
            width: pSilent.width,
            height: pSilent.height,
            fps: pSilent.fps,
            hasAudio: pSilent.hasAudio,
            isProbed: true,
          ),
          VideoItemModel(
            id: 'v2',
            sourcePath: voicedPath,
            filename: p.basename(voicedPath),
            duration: pVoiced.duration,
            trimStart: const Duration(milliseconds: 300),
            trimEnd: const Duration(milliseconds: 1800), // 1.5s
            mainCategory: '',
            stepLabel: 'Sealing Drum Tightly', // Step-only single box
            sequenceIndexText: '2',
            width: pVoiced.width,
            height: pVoiced.height,
            fps: pVoiced.fps,
            hasAudio: pVoiced.hasAudio,
            isProbed: true,
          ),
        ],
        options: const ExportOptions(mergeVideos: true),
        outputDirectory: outDir.path,
      );

      final mergedProbe = await _ffprobeDetailed(result.outputFiles.first);
      expect(mergedProbe.videoCodec, equals('h264'));
      expect(mergedProbe.audioCodec, equals('aac'));
      expect(mergedProbe.durationSec, closeTo(3.0, 0.4));
      expect(tempJobsDir.listSync(), isEmpty);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    '5. Edge Case: clip whose audio stream ends earlier than video (zero-packet & partial-packet trim windows) + mid-render cancel cleanup',
    () async {
      final caseDir = Directory(p.join(rootTemp.path, 'case 5 short audio & cancel'))
        ..createSync();
      final outDir = Directory(p.join(caseDir.path, 'out'))..createSync();
      final tempJobsDir = Directory(p.join(caseDir.path, 'temp jobs'))
        ..createSync();

      // Synthesize a 5.0s video whose audio stream ends early at 1.5s.
      final shortAudioClip = p.join(caseDir.path, 'screen_rec_short_audio.mp4');
      final synthRes = await Process.run(
        'ffmpeg',
        <String>[
          '-y',
          '-hide_banner',
          '-loglevel',
          'error',
          '-f',
          'lavfi',
          '-i',
          'testsrc2=size=640x360:rate=30:duration=5.0',
          '-f',
          'lavfi',
          '-i',
          'sine=frequency=440:sample_rate=48000:duration=1.5',
          '-c:v',
          'libx264',
          '-preset',
          'ultrafast',
          '-pix_fmt',
          'yuv420p',
          '-c:a',
          'aac',
          shortAudioClip,
        ],
        runInShell: false,
      );
      expect(synthRes.exitCode, equals(0));

      final backend = ProcessFfmpegBackend();
      final probe = await backend.probe(shortAudioClip);
      expect(probe.hasAudio, isTrue);

      final service = BatchExportService(
        backend: backend,
        overlayRenderer: const OverlayRenderer(),
        iosExportService: IosExportService(isIosOverride: false),
        tempRootProvider: () async => tempJobsDir,
      );

      // Export two cuts:
      // Cut A: [2.5s .. 4.5s] (2.0s window where [0:a] has ZERO packets -> must NOT fail with exit -22!)
      // Cut B: [0.5s .. 4.5s] (4.0s window where [0:a] ends after 1.0s -> must NOT truncate video to 1.0s!)
      final copyRes = await service.runBatch(
        items: <VideoItemModel>[
          VideoItemModel(
            id: 'zero_a',
            sourcePath: shortAudioClip,
            filename: 'screen_rec_short_audio.mp4',
            duration: probe.duration,
            trimStart: const Duration(milliseconds: 2500),
            trimEnd: const Duration(milliseconds: 4500), // 2.0s
            mainCategory: 'Screen Recording',
            stepLabel: 'Muted Tail Section',
            sequenceIndexText: '1',
            width: probe.width,
            height: probe.height,
            fps: probe.fps,
            hasAudio: probe.hasAudio,
            isProbed: true,
          ),
          VideoItemModel(
            id: 'partial_a',
            sourcePath: shortAudioClip,
            filename: 'screen_rec_short_audio.mp4',
            duration: probe.duration,
            trimStart: const Duration(milliseconds: 500),
            trimEnd: const Duration(milliseconds: 4500), // 4.0s
            mainCategory: 'Screen Recording',
            stepLabel: 'Partial Audio Section',
            sequenceIndexText: '2',
            width: probe.width,
            height: probe.height,
            fps: probe.fps,
            hasAudio: probe.hasAudio,
            isProbed: true,
          ),
        ],
        options: const ExportOptions(mergeVideos: false, createNewCopies: true),
        outputDirectory: outDir.path,
      );

      final probeZero = await _ffprobeDetailed(copyRes.outputFiles[0]);
      final probePartial = await _ffprobeDetailed(copyRes.outputFiles[1]);
      expect(probeZero.videoCodec, equals('h264'));
      expect(probeZero.audioCodec, equals('aac'));
      expect(probeZero.durationSec, closeTo(2.0, 0.35));

      expect(probePartial.videoCodec, equals('h264'));
      expect(probePartial.audioCodec, equals('aac'));
      expect(
        probePartial.durationSec,
        closeTo(4.0, 0.35),
        reason: 'Video must stay 4.0s instead of truncating when audio ends at 1.0s',
      );
      expect(tempJobsDir.listSync(), isEmpty);

      // Now verify mid-render user cancellation kills live ffmpeg.exe immediately and cleans up temp files!
      final cancelOutDir = Directory(p.join(caseDir.path, 'cancel_out'))
        ..createSync();
      final probe4k = await backend.probe(seed4kClip1Path);
      var triggeredCancel = false;

      await expectLater(
        () => service.runBatch(
          items: <VideoItemModel>[
            VideoItemModel(
              id: 'heavy_4k',
              sourcePath: seed4kClip1Path,
              filename: 'heavy_4k.mp4',
              duration: probe4k.duration,
              trimStart: Duration.zero,
              trimEnd: probe4k.duration,
              mainCategory: 'Cancel Test',
              stepLabel: 'Mid-Render Kill',
              sequenceIndexText: '1',
              width: probe4k.width,
              height: probe4k.height,
              fps: probe4k.fps,
              hasAudio: probe4k.hasAudio,
              isProbed: true,
            ),
          ],
          options: const ExportOptions(mergeVideos: false, createNewCopies: true),
          outputDirectory: cancelOutDir.path,
          onProgress: (prog) {
            if (!triggeredCancel && prog.phase == BatchExportPhase.renderingClip) {
              triggeredCancel = true;
              service.cancel();
            }
          },
        ),
        throwsA(isA<VideoProcessingCancelledException>()),
      );

      expect(triggeredCancel, isTrue);
      expect(tempJobsDir.listSync(), isEmpty);
      expect(cancelOutDir.listSync(), isEmpty);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
