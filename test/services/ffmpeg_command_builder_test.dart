import 'dart:io';

import 'package:baskeet/models/media_probe_info.dart';
import 'package:baskeet/services/ffmpeg_command_builder.dart';
import 'package:baskeet/services/process_ffmpeg_backend.dart';
import 'package:baskeet/services/video_processing_backend.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  const builder = FfmpegCommandBuilder();

  group('MediaProbeInfo.fromFfprobeJson', () {
    test('swaps width and height when 90 or -90 rotation metadata exists', () {
      final portraitJson = <String, dynamic>{
        'format': {'duration': '12.500'},
        'streams': [
          {
            'codec_type': 'video',
            'width': 1920,
            'height': 1080,
            'r_frame_rate': '30000/1001',
            'pix_fmt': 'p010le',
            'side_data_list': [
              {'rotation': -90},
            ],
          },
          {'codec_type': 'audio'},
        ],
      };

      final info = MediaProbeInfo.fromFfprobeJson(portraitJson);
      expect(info.width, equals(1080));
      expect(info.height, equals(1920));
      expect(info.hasAudio, isTrue);
      expect(info.isHdr10Bit, isTrue);
      expect(info.duration, equals(const Duration(milliseconds: 12500)));
    });

    test('skips attached_pic cover art stream and probes actual video stream', () {
      final coverArtFirstJson = <String, dynamic>{
        'format': {'duration': '9.000'},
        'streams': [
          {
            'codec_type': 'video',
            'codec_name': 'mjpeg',
            'width': 400,
            'height': 400,
            'disposition': {'attached_pic': 1},
          },
          {
            'codec_type': 'video',
            'codec_name': 'h264',
            'width': 1920,
            'height': 1080,
            'r_frame_rate': '30/1',
            'disposition': {'attached_pic': 0},
          },
          {'codec_type': 'audio'},
        ],
      };

      final info = MediaProbeInfo.fromFfprobeJson(coverArtFirstJson);
      expect(info.width, equals(1920));
      expect(info.height, equals(1080));
    });
  });

  group('FfmpegCommandBuilder', () {
    test(
      'places -ss and -t BEFORE -i, resets PTS, composites overlay with fade, and injects anullsrc when silent',
      () {
        const silentProbe = MediaProbeInfo(
          width: 1920,
          height: 1080,
          fps: 29.97,
          duration: Duration(seconds: 15),
          hasAudio: false,
        );

        final args = builder.buildClipRenderArgs(
          inputPath: r'D:\Videos\Worker Clip 01.mp4',
          outputPath: r'D:\Temp\seg_0000.mp4',
          trimStart: const Duration(milliseconds: 1500),
          trimEnd: const Duration(milliseconds: 9500),
          probe: silentProbe,
          targetWidth: 1920,
          targetHeight: 1080,
          targetFps: 30.0,
          overlayPngPath: r'D:\Temp\ov_0.png',
          overlayMarginX: 58,
          overlayMarginY: 38,
          overlayDurationSeconds: 3.5,
          applyTransitions: true,
          fadeIn: true,
          fadeOut: true,
        );

        final ssIdx = args.indexOf('-ss');
        final tIdx = args.indexOf('-t');
        final firstInputIdx = args.indexOf('-i');

        expect(ssIdx, greaterThanOrEqualTo(0));
        expect(tIdx, greaterThan(ssIdx));
        expect(firstInputIdx, greaterThan(tIdx));
        expect(args[ssIdx + 1], equals('1.5000'));
        expect(args[tIdx + 1], equals('8.0000'));

        // Expect silent anullsrc input.
        expect(
          args,
          contains('anullsrc=channel_layout=stereo:sample_rate=48000'),
        );

        final fcIdx = args.indexOf('-filter_complex');
        final fc = args[fcIdx + 1];

        expect(fc, contains('setpts=PTS-STARTPTS'));
        expect(fc, contains('gblur=sigma=27.00'));
        expect(
          fc,
          contains(
            '[v_base][ov]overlay=x=58:y=38:eof_action=pass:shortest=0,format=yuv420p[v_out]',
          ),
        );
        expect(fc, contains('[2:a]asetpts=PTS-STARTPTS'));
      },
    );

    test(
      'clamps transition duration d_trans safely on ultra-short 0.30s clips',
      () {
        const probe = MediaProbeInfo(
          width: 1280,
          height: 720,
          fps: 30.0,
          duration: Duration(seconds: 2),
          hasAudio: true,
        );

        final args = builder.buildClipRenderArgs(
          inputPath: r'C:\short.mp4',
          outputPath: r'C:\out.mp4',
          trimStart: const Duration(milliseconds: 500),
          trimEnd: const Duration(milliseconds: 800),
          probe: probe,
          targetWidth: 1280,
          targetHeight: 720,
          targetFps: 30.0,
          applyTransitions: true,
        );

        final fc = args[args.indexOf('-filter_complex') + 1];
        // 0.30s / 3 = 0.1000s transition head/tail instead of overflowing 0.40s.
        expect(fc, contains('d=0.1000'));
        expect(fc, contains('afade=t=in:st=0:d=0.1000'));
        expect(fc, contains('afade=t=out:st=0.2000:d=0.1000'));
      },
    );

    test('omits transitions in Individual mode while preserving even dims', () {
      const oddProbe = MediaProbeInfo(
        width: 1081,
        height: 1919,
        fps: 60.0,
        duration: Duration(seconds: 6),
        hasAudio: true,
      );

      final args = builder.buildClipRenderArgs(
        inputPath: r'C:\odd.mov',
        outputPath: r'C:\odd_out.mp4',
        trimStart: Duration.zero,
        trimEnd: const Duration(seconds: 4),
        probe: oddProbe,
        applyTransitions: false,
      );

      final fc = args[args.indexOf('-filter_complex') + 1];
      expect(fc, isNot(contains('gblur')));
      expect(fc, contains('scale=1080:1918'));
    });

    test('formats concat list escaping backslashes and single quotes', () {
      final content = builder.formatConcatList([
        r"D:\Temp\Boy's Folder\seg_0.mp4",
        r'D:\Temp\Normal Folder\seg_1.mp4',
      ]);

      expect(
        content,
        equals(
          "file 'D:/Temp/Boy'\\''s Folder/seg_0.mp4'\n"
          "file 'D:/Temp/Normal Folder/seg_1.mp4'\n",
        ),
      );

      final concatArgs = builder.buildConcatArgs(
        concatListPath: r'D:\Temp\concat.txt',
        outputPath: r'D:\Exports\merged.mp4',
      );
      expect(concatArgs, containsAllInOrder(['-f', 'concat', '-safe', '0', '-c', 'copy']));
    });
  });

  group('ProcessFfmpegBackend real process execution', () {
    test(
      'executes sequential ffmpeg commands without stderr stream deadlock, probes output, and surfaces non-zero exit codes',
      () async {
        final backend = ProcessFfmpegBackend();
        if (!await backend.isAvailable()) {
          return;
        }

        final tempDir = await Directory.systemTemp.createTemp(
          'baskeet_proc_backend_test_',
        );
        addTearDown(() async {
          if (tempDir.existsSync()) {
            await tempDir.delete(recursive: true);
          }
        });

        final out1 = p.join(tempDir.path, 'clip 1.mp4');
        final out2 = p.join(tempDir.path, 'clip 2.mp4');
        final progresses = <double>[];

        for (final out in [out1, out2]) {
          await backend.execute(
            <String>[
              '-y',
              '-hide_banner',
              '-loglevel',
              'error',
              '-stats',
              '-f',
              'lavfi',
              '-i',
              'testsrc2=size=320x240:rate=30:duration=0.6',
              '-f',
              'lavfi',
              '-i',
              'sine=frequency=440:sample_rate=48000:duration=0.6',
              '-c:v',
              'libx264',
              '-preset',
              'ultrafast',
              '-pix_fmt',
              'yuv420p',
              '-c:a',
              'aac',
              out,
            ],
            onProgress: progresses.add,
          );
        }

        final probed = await backend.probe(out1);
        expect(probed.width, equals(320));
        expect(probed.height, equals(240));
        expect(probed.hasAudio, isTrue);
        expect(probed.duration.inMilliseconds, closeTo(600, 150));

        await expectLater(
          () => backend.execute(<String>['-i', p.join(tempDir.path, 'missing_input.mp4'), out1]),
          throwsA(isA<VideoProcessingException>()),
        );
      },
    );
  });
}
