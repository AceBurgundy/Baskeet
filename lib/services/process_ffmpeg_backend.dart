import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/media_probe_info.dart';
import 'ffmpeg_kit_backend.dart';
import 'video_processing_backend.dart';

/// Native `Process` FFmpeg/FFprobe backend for Windows desktop environments.
/// Invokes `ffmpeg` and `ffprobe` directly with argument arrays (zero shell
/// string interpolation, 100% safe with spaces and special characters).
class ProcessFfmpegBackend implements VideoProcessingBackend {
  static final RegExp _timePattern = RegExp(
    r'time=(\d{2}):(\d{2}):(\d{2}(?:\.\d+)?)',
  );

  final String ffmpegExecutable;
  final String ffprobeExecutable;

  Process? _activeProcess;
  bool _cancelRequested = false;

  ProcessFfmpegBackend({
    this.ffmpegExecutable = 'ffmpeg',
    this.ffprobeExecutable = 'ffprobe',
  });

  /// Selects `ProcessFfmpegBackend` on Windows when `ffmpeg` and `ffprobe` are
  /// available, or `FfmpegKitBackend` on iOS/mobile.
  static Future<VideoProcessingBackend> createDefault() async {
    if (Platform.isIOS) {
      return FfmpegKitBackend();
    }
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      final processBackend = ProcessFfmpegBackend();
      if (await processBackend.isAvailable()) {
        return processBackend;
      }
    }
    return FfmpegKitBackend();
  }

  Future<bool> isAvailable() async {
    try {
      final res = await Process.run(
        ffmpegExecutable,
        const ['-version'],
        runInShell: false,
      );
      final probeRes = await Process.run(
        ffprobeExecutable,
        const ['-version'],
        runInShell: false,
      );
      return res.exitCode == 0 && probeRes.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<MediaProbeInfo> probe(String path) async {
    final result = await Process.run(
      ffprobeExecutable,
      <String>[
        '-v',
        'error',
        '-print_format',
        'json',
        '-show_format',
        '-show_streams',
        path,
      ],
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
      runInShell: false,
    );

    if (result.exitCode != 0) {
      throw VideoProcessingException(
        'ffprobe failed with exit code ${result.exitCode} for "$path".',
        details: result.stderr?.toString(),
      );
    }

    final decoded = jsonDecode(result.stdout as String);
    if (decoded is! Map) {
      throw VideoProcessingException('Unexpected ffprobe JSON payload.');
    }
    return MediaProbeInfo.fromFfprobeJson(decoded);
  }

  @override
  Future<void> execute(
    List<String> args, {
    void Function(double timeSec)? onProgress,
  }) async {
    _cancelRequested = false;
    final fullArgs = <String>['-nostdin', ...args];

    final process = await Process.start(
      ffmpegExecutable,
      fullArgs,
      runInShell: false,
    );
    _activeProcess = process;

    if (_cancelRequested) {
      process.kill();
    }

    final stderrBuffer = StringBuffer();
    final stdoutDrain = process.stdout.drain<void>();
    final stderrDone = Completer<void>();
    final stderrSub = process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen(
          (chunk) {
            stderrBuffer.write(chunk);
            if (onProgress != null) {
              for (final match in _timePattern.allMatches(chunk)) {
                final h = int.tryParse(match.group(1) ?? '0') ?? 0;
                final m = int.tryParse(match.group(2) ?? '0') ?? 0;
                final s = double.tryParse(match.group(3) ?? '0') ?? 0.0;
                onProgress(h * 3600.0 + m * 60.0 + s);
              }
            }
          },
          onDone: () {
            if (!stderrDone.isCompleted) {
              stderrDone.complete();
            }
          },
          onError: (Object _, StackTrace _) {
            if (!stderrDone.isCompleted) {
              stderrDone.complete();
            }
          },
        );

    int exitCode;
    try {
      final results = await Future.wait<Object?>(<Future<Object?>>[
        process.exitCode,
        stdoutDrain,
        stderrDone.future,
      ]);
      exitCode = results[0] as int;
    } finally {
      await stderrSub.cancel();
      if (identical(_activeProcess, process)) {
        _activeProcess = null;
      }
    }

    if (_cancelRequested) {
      throw const VideoProcessingCancelledException();
    }
    if (exitCode != 0) {
      throw VideoProcessingException(
        'FFmpeg exited with code $exitCode.',
        details: stderrBuffer.toString(),
      );
    }
  }

  @override
  Future<void> cancel() async {
    _cancelRequested = true;
    final proc = _activeProcess;
    if (proc != null) {
      proc.kill();
    }
  }
}
