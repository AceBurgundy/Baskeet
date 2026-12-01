import 'dart:math' as math;

import 'package:path/path.dart' as p;

import '../models/media_probe_info.dart';

enum FfmpegVideoEncoder {
  /// Software x264 (`ffmpeg_kit_flutter_new_min_gpl` or desktop `ffmpeg`).
  libx264,

  /// Apple hardware H.264 encoder for LGPL App Store builds on iOS/macOS.
  videotoolbox,

  /// Windows Media Foundation H.264 encoder for LGPL builds on Windows.
  mediaFoundation,
}

/// Pure-Dart FFmpeg command builder with zero filesystem or process side effects.
///
/// Mirrors the verified filtergraph topology from `merge_work_videos.py` while
/// supporting precise sub-clip trimming (`-ss`/`-t` before `-i` + `setpts=PTS-STARTPTS`),
/// silent-clip `anullsrc` synthesis, borderless PNG overlay alpha fades, and
/// stream-copy concatenation.
class FfmpegCommandBuilder {
  const FfmpegCommandBuilder();

  static int toEvenDimension(int value) {
    final safe = math.max(2, value);
    return safe - (safe % 2);
  }

  static ({int width, int height}) computeTargetDimensions({
    required int sourceWidth,
    required int sourceHeight,
    int? maxHeight = 1080,
  }) {
    var w = sourceWidth;
    var h = sourceHeight;
    if (maxHeight != null && maxHeight > 0 && h > maxHeight) {
      final scale = maxHeight / h.toDouble();
      w = (w * scale).round();
      h = (h * scale).round();
    }
    w = math.max(2, w - (w % 2));
    h = math.max(2, h - (h % 2));
    return (width: w, height: h);
  }

  List<String> buildClipRenderArgs({
    required String inputPath,
    required String outputPath,
    required Duration trimStart,
    required Duration trimEnd,
    required MediaProbeInfo probe,
    int? targetWidth,
    int? targetHeight,
    double? targetFps,
    String? overlayPngPath,
    int overlayMarginX = 24,
    int overlayMarginY = 24,
    double? overlayDurationSeconds = 3.5,
    bool applyTransitions = false,
    bool fadeIn = true,
    bool fadeOut = true,
    double transitionSeconds = 0.40,
    FfmpegVideoEncoder encoder = FfmpegVideoEncoder.libx264,
  }) {
    final startSec = math.max(0.0, trimStart.inMicroseconds / 1000000.0);
    final rawDurSec = (trimEnd - trimStart).inMicroseconds / 1000000.0;
    final durSec = math.max(0.20, rawDurSec);

    final outW = toEvenDimension(targetWidth ?? probe.width);
    final outH = toEvenDimension(targetHeight ?? probe.height);

    final hasOverlay = overlayPngPath != null && overlayPngPath.trim().isNotEmpty;
    final effectiveLabelSec = overlayDurationSeconds == null
        ? durSec
        : (durSec <= 0.60
              ? durSec
              : math.min(
                  overlayDurationSeconds,
                  math.max(0.50, durSec - 0.10),
                ));

    final args = <String>[
      '-y',
      '-hide_banner',
      '-loglevel',
      'error',
      '-stats',
      '-ss',
      _fmt(startSec),
      '-t',
      _fmt(durSec),
      '-i',
      inputPath,
    ];

    if (hasOverlay) {
      args.addAll([
        '-loop',
        '1',
        '-t',
        _fmt(effectiveLabelSec),
        '-i',
        overlayPngPath,
      ]);
    }

    // Always inject an exact `durSec` stereo 48 kHz silence bed so clips with
    // no audio stream, audio ending earlier than video, or trim ranges past
    // audio EOF never crash the AAC encoder (`exit -22`) or truncate `[v_out]`.
    args.addAll([
      '-f',
      'lavfi',
      '-t',
      _fmt(durSec),
      '-i',
      'anullsrc=channel_layout=stereo:sample_rate=48000',
    ]);

    final silenceInputIdx = hasOverlay ? 2 : 1;
    final videoInputRef = '[0:v:${probe.videoStreamOrdinal}]';
    final useTransitions = applyTransitions && (fadeIn || fadeOut);
    final dTrans = math.min(transitionSeconds, math.max(0.05, durSec / 3.0));
    final tailStart = math.max(0.0, durSec - dTrans);
    final blurSigma = math.max(12.0, math.min(outW, outH) * 0.025);

    final vFilters = <String>[];

    // 1. Base VFR-safe PTS reset + spatial/pixel format normalization.
    final normParts = <String>['setpts=PTS-STARTPTS'];
    if (targetFps != null && targetFps > 0) {
      normParts.add('fps=${_fmt(targetFps)}');
    }
    if (targetWidth != null && targetHeight != null) {
      normParts.add(
        'scale=$outW:$outH:force_original_aspect_ratio=decrease',
      );
      normParts.add('pad=$outW:$outH:(ow-iw)/2:(oh-ih)/2:black');
      normParts.add('setsar=1');
    } else {
      normParts.add('scale=$outW:$outH');
      normParts.add('setsar=1');
    }
    normParts.add('format=yuv420p');

    if (useTransitions) {
      vFilters.add('$videoInputRef${normParts.join(',')},split=2[sharp][blur_src]');

      final enableTerms = <String>[
        if (fadeIn) 'lt(t,${_fmt(dTrans)})',
        if (fadeOut) 'gte(t,${_fmt(tailStart)})',
      ];
      final enableExpr = enableTerms.join('+');

      if (fadeIn && fadeOut) {
        vFilters.add(
          "[blur_src]gblur=sigma=${blurSigma.toStringAsFixed(2)}:enable='$enableExpr',split=2[b_head_in][b_tail_in]",
        );
        vFilters.add(
          '[b_head_in]trim=start=0:end=${_fmt(dTrans)},setpts=PTS-STARTPTS,format=yuva420p,fade=t=out:st=0:d=${_fmt(dTrans)}:alpha=1[b_head]',
        );
        vFilters.add(
          '[b_tail_in]trim=start=${_fmt(tailStart)}:end=${_fmt(durSec)},setpts=PTS-STARTPTS,format=yuva420p,fade=t=in:st=0:d=${_fmt(dTrans)}:alpha=1,setpts=PTS+${_fmt(tailStart)}/TB[b_tail]',
        );
        vFilters.add(
          "[sharp][b_head]overlay=eof_action=pass:enable='lt(t,${_fmt(dTrans)})'[s1]",
        );
        vFilters.add(
          "[s1][b_tail]overlay=eof_action=pass:enable='gte(t,${_fmt(tailStart)})'[s2]",
        );
        vFilters.add(
          '[s2]fade=t=in:st=0:d=${_fmt(dTrans)}:color=black,fade=t=out:st=${_fmt(tailStart)}:d=${_fmt(dTrans)}:color=black[v_base]',
        );
      } else if (fadeIn) {
        vFilters.add(
          "[blur_src]gblur=sigma=${blurSigma.toStringAsFixed(2)}:enable='$enableExpr'[b_head_in]",
        );
        vFilters.add(
          '[b_head_in]trim=start=0:end=${_fmt(dTrans)},setpts=PTS-STARTPTS,format=yuva420p,fade=t=out:st=0:d=${_fmt(dTrans)}:alpha=1[b_head]',
        );
        vFilters.add(
          "[sharp][b_head]overlay=eof_action=pass:enable='lt(t,${_fmt(dTrans)})'[s1]",
        );
        vFilters.add(
          '[s1]fade=t=in:st=0:d=${_fmt(dTrans)}:color=black[v_base]',
        );
      } else {
        vFilters.add(
          "[blur_src]gblur=sigma=${blurSigma.toStringAsFixed(2)}:enable='$enableExpr'[b_tail_in]",
        );
        vFilters.add(
          '[b_tail_in]trim=start=${_fmt(tailStart)}:end=${_fmt(durSec)},setpts=PTS-STARTPTS,format=yuva420p,fade=t=in:st=0:d=${_fmt(dTrans)}:alpha=1,setpts=PTS+${_fmt(tailStart)}/TB[b_tail]',
        );
        vFilters.add(
          "[sharp][b_tail]overlay=eof_action=pass:enable='gte(t,${_fmt(tailStart)})'[s2]",
        );
        vFilters.add(
          '[s2]fade=t=out:st=${_fmt(tailStart)}:d=${_fmt(dTrans)}:color=black[v_base]',
        );
      }
    } else {
      vFilters.add('$videoInputRef${normParts.join(',')}[v_base]');
    }

    // 2. Two-box top-left PNG overlay compositing.
    if (hasOverlay) {
      final ovFadeIn = math.min(0.35, effectiveLabelSec * 0.25);
      if (overlayDurationSeconds != null) {
        final ovFadeOut = math.min(0.50, effectiveLabelSec * 0.30);
        final ovFadeOutStart = math.max(
          ovFadeIn,
          effectiveLabelSec - ovFadeOut,
        );
        vFilters.add(
          '[1:v]format=rgba,fade=t=in:st=0:d=${_fmt(ovFadeIn)}:alpha=1,fade=t=out:st=${_fmt(ovFadeOutStart)}:d=${_fmt(ovFadeOut)}:alpha=1[ov]',
        );
      } else {
        vFilters.add(
          '[1:v]format=rgba,fade=t=in:st=0:d=${_fmt(ovFadeIn)}:alpha=1[ov]',
        );
      }
      vFilters.add(
        '[v_base][ov]overlay=x=$overlayMarginX:y=$overlayMarginY:eof_action=pass:shortest=0,format=yuv420p[v_out]',
      );
    } else {
      vFilters.add('[v_base]format=yuv420p[v_out]');
    }

    // 3. Audio normalization + silence-bed safety mix + matching fade-in/out.
    final String aFilter;
    if (probe.hasAudio) {
      final fadeParts = <String>[
        if (useTransitions && fadeIn) 'afade=t=in:st=0:d=${_fmt(dTrans)}',
        if (useTransitions && fadeOut)
          'afade=t=out:st=${_fmt(tailStart)}:d=${_fmt(dTrans)}',
      ];
      final fadeSuffix = fadeParts.isEmpty ? '' : ',${fadeParts.join(',')}';
      aFilter =
          '[$silenceInputIdx:a]asetpts=PTS-STARTPTS,aformat=sample_fmts=fltp:sample_rates=48000:channel_layouts=stereo[a_bed];'
          '[0:a:0]asetpts=PTS-STARTPTS,aresample=48000,aformat=sample_fmts=fltp:sample_rates=48000:channel_layouts=stereo[a_src];'
          '[a_bed][a_src]amix=inputs=2:duration=first:dropout_transition=0:normalize=0$fadeSuffix[a_out]';
    } else {
      aFilter =
          '[$silenceInputIdx:a]asetpts=PTS-STARTPTS,aformat=sample_fmts=fltp:sample_rates=48000:channel_layouts=stereo[a_out]';
    }

    final filterComplex = [...vFilters, aFilter].join(';');
    final outExt = p.extension(outputPath).toLowerCase();
    final supportsFastStart =
        outExt.isEmpty ||
        const <String>{'.mp4', '.mov', '.m4v', '.3gp'}.contains(outExt);

    args.addAll([
      '-filter_complex',
      filterComplex,
      '-map',
      '[v_out]',
      '-map',
      '[a_out]',
      ..._encoderArgs(encoder),
      if (targetFps != null && targetFps > 0) ...['-r', _fmt(targetFps)],
      '-c:a',
      'aac',
      '-b:a',
      '192k',
      '-ar',
      '48000',
      '-ac',
      '2',
      '-shortest',
      if (supportsFastStart) ...['-movflags', '+faststart'],
      outputPath,
    ]);

    return args;
  }

  List<String> buildConcatArgs({
    required String concatListPath,
    required String outputPath,
  }) {
    return <String>[
      '-y',
      '-hide_banner',
      '-loglevel',
      'error',
      '-f',
      'concat',
      '-safe',
      '0',
      '-i',
      concatListPath,
      '-c',
      'copy',
      '-movflags',
      '+faststart',
      outputPath,
    ];
  }

  String formatConcatList(List<String> segmentPaths) {
    final buffer = StringBuffer();
    for (final rawPath in segmentPaths) {
      final normalized = rawPath.replaceAll('\\', '/').replaceAll("'", r"'\''");
      buffer.writeln("file '$normalized'");
    }
    return buffer.toString();
  }

  static List<String> _encoderArgs(FfmpegVideoEncoder encoder) {
    switch (encoder) {
      case FfmpegVideoEncoder.libx264:
        return const <String>[
          '-c:v',
          'libx264',
          '-preset',
          'fast',
          '-crf',
          '18',
          '-pix_fmt',
          'yuv420p',
        ];
      case FfmpegVideoEncoder.videotoolbox:
        return const <String>[
          '-c:v',
          'h264_videotoolbox',
          '-b:v',
          '8M',
          '-pix_fmt',
          'yuv420p',
        ];
      case FfmpegVideoEncoder.mediaFoundation:
        return const <String>[
          '-c:v',
          'h264_mf',
          '-b:v',
          '8M',
          '-pix_fmt',
          'yuv420p',
        ];
    }
  }

  static String _fmt(double value) => value.toStringAsFixed(4);
}
