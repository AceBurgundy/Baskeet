import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

class RenderedOverlay {
  final Uint8List pngBytes;
  final int width;
  final int height;
  final int marginX;
  final int marginY;

  const RenderedOverlay({
    required this.pngBytes,
    required this.width,
    required this.height,
    required this.marginX,
    required this.marginY,
  });
}

/// Renders the BoyGatas borderless two-box top-left label overlay as a 2x
/// supersampled RGBA PNG via `dart:ui` using bundled Google Sans fonts.
///
/// Visual parity with `merge_work_videos.py`:
/// - Box 1 (Main Job Category): `rgba(0, 0, 0, 185)`, bold `#FFFFFFFF`,
///   font size `max(22, round(h * 0.045))`, radius `14%` of box height (`min 6px`).
/// - Box 2 (Step): separate `rgba(0, 0, 0, 185)` box directly below with 1-gap
///   vertical spacing (`max(8, round(h * 0.008))`), medium `#F0E6E6E6`,
///   font size `max(15, round(h * 0.030))`, radius `14%` of box height (`min 5px`).
/// - Strictly borderless (no white border stroke).
/// - Wraps long strings cleanly within `frameWidth - 2*marginX - 2*padX`.
class OverlayRenderer {
  static const String fontFamily = 'GoogleSans';
  static const Color boxFillColor = Color.fromARGB(185, 0, 0, 0);
  static const Color mainTextColor = Color(0xFFFFFFFF);
  static const Color stepTextColor = Color(0xF0E6E6E6);

  static Future<void>? _fontLoadFuture;

  const OverlayRenderer();

  /// Ensures bundled `GoogleSans` static TTFs are registered in `dart:ui`
  /// (including inside headless `flutter test` runs).
  static Future<void> ensureFontsLoaded() {
    return _fontLoadFuture ??= _loadBundledGoogleSans();
  }

  static Future<void> _loadBundledGoogleSans() async {
    const assetPaths = <String>[
      'assets/fonts/GoogleSans-Regular.ttf',
      'assets/fonts/GoogleSans-Medium.ttf',
      'assets/fonts/GoogleSans-Bold.ttf',
    ];

    try {
      final loader = FontLoader(fontFamily);
      var addedAny = false;

      for (final assetPath in assetPaths) {
        ByteData? data;
        try {
          data = await rootBundle.load(assetPath);
        } catch (_) {
          final file = File(assetPath);
          if (file.existsSync()) {
            final bytes = await file.readAsBytes();
            data = ByteData.sublistView(bytes);
          }
        }
        if (data != null && data.lengthInBytes > 0) {
          final loadedData = data;
          loader.addFont(Future<ByteData>.value(loadedData));
          addedAny = true;
        }
      }

      if (addedAny) {
        await loader.load();
      }
    } catch (_) {
      // Fall back to system font metrics if font loader is unavailable.
    }
  }

  Future<RenderedOverlay?> render({
    required int frameWidth,
    required int frameHeight,
    required String mainTitle,
    required String stepTitle,
  }) async {
    final cleanMain = mainTitle.trim();
    final cleanStep = stepTitle.trim();
    if (cleanMain.isEmpty && cleanStep.isEmpty) {
      return null;
    }

    await ensureFontsLoaded();

    final safeW = math.max(120, frameWidth);
    final safeH = math.max(120, frameHeight);
    const ss = 2;

    final marginX = math.max(24, (safeW * 0.030).round());
    final marginY = math.max(24, (safeH * 0.035).round());

    final maxAllowedOverlayW1x = math.max(48, safeW - 2 * marginX);
    final maxAllowedOverlayW2x = maxAllowedOverlayW1x * ss;

    final hasMain = cleanMain.isNotEmpty;
    final hasStep = cleanStep.isNotEmpty;

    TextPainter? tpMain;
    int mainBoxW2x = 0;
    int mainBoxH2x = 0;
    int padXMain2x = 0;
    int padYMain2x = 0;
    double radiusMain2x = 0;

    if (hasMain) {
      final mainFontSize1x = math.max(22, (safeH * 0.045).round());
      final padXMain1x = math.min(
        math.max(18, (safeW * 0.018).round()),
        math.max(8, (maxAllowedOverlayW1x ~/ 4)),
      );
      final padYMain1x = math.max(10, (safeH * 0.013).round());
      padXMain2x = padXMain1x * ss;
      padYMain2x = padYMain1x * ss;

      final maxTextW2x = math.max(
        16.0,
        (maxAllowedOverlayW2x - 2 * padXMain2x).toDouble(),
      );

      tpMain = TextPainter(
        text: TextSpan(
          text: cleanMain,
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: (mainFontSize1x * ss).toDouble(),
            fontWeight: FontWeight.w700,
            color: mainTextColor,
            height: 1.15,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: maxTextW2x);

      final measuredW = math.min(tpMain.width.ceil(), maxTextW2x.floor());
      mainBoxW2x = _roundUpEven(
        math.min(maxAllowedOverlayW2x, measuredW + 2 * padXMain2x),
      );
      mainBoxH2x = _roundUpEven(tpMain.height.ceil() + 2 * padYMain2x);
      radiusMain2x = math.max(
        (6 * ss).toDouble(),
        (mainBoxH2x * 0.14).roundToDouble(),
      );
    }

    TextPainter? tpStep;
    int stepBoxW2x = 0;
    int stepBoxH2x = 0;
    int padXStep2x = 0;
    int padYStep2x = 0;
    double radiusStep2x = 0;

    if (hasStep) {
      final stepFontSize1x = math.max(15, (safeH * 0.030).round());
      final padXStep1x = math.min(
        math.max(14, (safeW * 0.014).round()),
        math.max(6, (maxAllowedOverlayW1x ~/ 4)),
      );
      final padYStep1x = math.max(8, (safeH * 0.010).round());
      padXStep2x = padXStep1x * ss;
      padYStep2x = padYStep1x * ss;

      final maxTextW2x = math.max(
        16.0,
        (maxAllowedOverlayW2x - 2 * padXStep2x).toDouble(),
      );

      tpStep = TextPainter(
        text: TextSpan(
          text: cleanStep,
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: (stepFontSize1x * ss).toDouble(),
            fontWeight: FontWeight.w500,
            color: stepTextColor,
            height: 1.15,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: maxTextW2x);

      final measuredW = math.min(tpStep.width.ceil(), maxTextW2x.floor());
      stepBoxW2x = _roundUpEven(
        math.min(maxAllowedOverlayW2x, measuredW + 2 * padXStep2x),
      );
      stepBoxH2x = _roundUpEven(tpStep.height.ceil() + 2 * padYStep2x);
      radiusStep2x = math.max(
        (5 * ss).toDouble(),
        (stepBoxH2x * 0.14).roundToDouble(),
      );
    }

    final boxGap1x = math.max(8, (safeH * 0.008).round());
    final boxGap2x = boxGap1x * ss;

    final canvasW2x = math.max(mainBoxW2x, stepBoxW2x);
    final canvasH2x = (hasMain && hasStep)
        ? (mainBoxH2x + boxGap2x + stepBoxH2x)
        : (hasMain ? mainBoxH2x : stepBoxH2x);

    final fillPaint = Paint()
      ..color = boxFillColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final recorder2x = ui.PictureRecorder();
    final canvas2x = Canvas(recorder2x);

    double nextTop2x = 0;
    if (hasMain && tpMain != null) {
      final mainRRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, mainBoxW2x.toDouble(), mainBoxH2x.toDouble()),
        Radius.circular(radiusMain2x),
      );
      canvas2x.drawRRect(mainRRect, fillPaint);
      final textY = (mainBoxH2x - tpMain.height) / 2.0;
      tpMain.paint(canvas2x, Offset(padXMain2x.toDouble(), textY));
      nextTop2x = (mainBoxH2x + boxGap2x).toDouble();
    }

    if (hasStep && tpStep != null) {
      final stepRRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          0,
          nextTop2x,
          stepBoxW2x.toDouble(),
          stepBoxH2x.toDouble(),
        ),
        Radius.circular(radiusStep2x),
      );
      canvas2x.drawRRect(stepRRect, fillPaint);
      final textY = nextTop2x + (stepBoxH2x - tpStep.height) / 2.0;
      tpStep.paint(canvas2x, Offset(padXStep2x.toDouble(), textY));
    }

    final picture2x = recorder2x.endRecording();
    final hiImage = await picture2x.toImage(canvasW2x, canvasH2x);
    picture2x.dispose();

    final finalW = math.max(1, canvasW2x ~/ ss);
    final finalH = math.max(1, canvasH2x ~/ ss);

    final recorder1x = ui.PictureRecorder();
    final canvas1x = Canvas(recorder1x);
    canvas1x.drawImageRect(
      hiImage,
      Rect.fromLTWH(0, 0, canvasW2x.toDouble(), canvasH2x.toDouble()),
      Rect.fromLTWH(0, 0, finalW.toDouble(), finalH.toDouble()),
      Paint()
        ..filterQuality = FilterQuality.high
        ..isAntiAlias = true,
    );
    final picture1x = recorder1x.endRecording();
    final outImage = await picture1x.toImage(finalW, finalH);
    picture1x.dispose();
    hiImage.dispose();

    final byteData = await outImage.toByteData(format: ui.ImageByteFormat.png);
    outImage.dispose();

    if (byteData == null) {
      throw StateError('Failed to encode overlay image to PNG.');
    }

    return RenderedOverlay(
      pngBytes: byteData.buffer.asUint8List(),
      width: finalW,
      height: finalH,
      marginX: marginX,
      marginY: marginY,
    );
  }

  static int _roundUpEven(int value) {
    return value.isEven ? value : value + 1;
  }
}
