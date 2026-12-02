import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:baskeet/services/overlay_renderer.dart';
import 'package:flutter_test/flutter_test.dart';

Future<_DecodedRgba> _decodePng(Uint8List pngBytes) async {
  final codec = await ui.instantiateImageCodec(pngBytes);
  final frame = await codec.getNextFrame();
  final img = frame.image;
  final raw = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
  final result = _DecodedRgba(
    width: img.width,
    height: img.height,
    bytes: raw!.buffer.asUint8List(),
  );
  img.dispose();
  codec.dispose();
  return result;
}

class _DecodedRgba {
  final int width;
  final int height;
  final Uint8List bytes;

  const _DecodedRgba({
    required this.width,
    required this.height,
    required this.bytes,
  });

  int alphaAt(int x, int y) => bytes[(y * width + x) * 4 + 3];
  int redAt(int x, int y) => bytes[(y * width + x) * 4];
  int greenAt(int x, int y) => bytes[(y * width + x) * 4 + 1];
  int blueAt(int x, int y) => bytes[(y * width + x) * 4 + 2];

  bool isRowFullyTransparent(int y) {
    for (var x = 0; x < width; x++) {
      if (alphaAt(x, y) != 0) return false;
    }
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const renderer = OverlayRenderer();

  test('returns null when both Main Category and Step are empty or whitespace', () async {
    final result = await renderer.render(
      frameWidth: 1920,
      frameHeight: 1080,
      mainTitle: '   ',
      stepTitle: '',
    );
    expect(result, isNull);
  });

  test(
    'renders valid PNGs for Main+Step, Main-only, and Step-only with exact transparent 1-gap spacing and no white border',
    () async {
      final mainOnly = await renderer.render(
        frameWidth: 1920,
        frameHeight: 1080,
        mainTitle: 'Forage',
        stepTitle: '',
      );
      final stepOnly = await renderer.render(
        frameWidth: 1920,
        frameHeight: 1080,
        mainTitle: '',
        stepTitle: 'Chopping Napier',
      );
      final both = await renderer.render(
        frameWidth: 1920,
        frameHeight: 1080,
        mainTitle: 'Forage',
        stepTitle: 'Chopping Napier',
      );

      expect(mainOnly, isNotNull);
      expect(stepOnly, isNotNull);
      expect(both, isNotNull);

      // Verify PNG magic signature 89 50 4E 47.
      for (final ov in [mainOnly!, stepOnly!, both!]) {
        expect(ov.pngBytes.sublist(0, 4), equals([0x89, 0x50, 0x4E, 0x47]));
      }

      expect(both.height, greaterThan(mainOnly.height + stepOnly.height));

      final decoded = await _decodePng(both.pngBytes);

      // Verify distinct Box 1 (non-transparent rows), transparent gap row(s), and Box 2 (non-transparent rows).
      var sawTopBox = false;
      var sawTransparentGapAfterTop = false;
      var sawBottomBoxAfterGap = false;

      for (var y = 0; y < decoded.height; y++) {
        final transparent = decoded.isRowFullyTransparent(y);
        if (!transparent && !sawTopBox) {
          sawTopBox = true;
        } else if (transparent && sawTopBox && !sawBottomBoxAfterGap) {
          sawTransparentGapAfterTop = true;
        } else if (!transparent && sawTransparentGapAfterTop) {
          sawBottomBoxAfterGap = true;
        }
      }

      expect(sawTopBox, isTrue, reason: 'Expected top Main Category box');
      expect(
        sawTransparentGapAfterTop,
        isTrue,
        reason: 'Expected transparent 1-gap rows between Box 1 and Box 2',
      );
      expect(
        sawBottomBoxAfterGap,
        isTrue,
        reason: 'Expected separate Step box below the gap',
      );

      // Verify borderless outer edge: top row (y=0) and left column (x=0) must have ZERO white border pixels.
      for (var x = 0; x < decoded.width; x++) {
        final isBrightWhite =
            decoded.alphaAt(x, 0) > 0 &&
            decoded.redAt(x, 0) > 200 &&
            decoded.greenAt(x, 0) > 200 &&
            decoded.blueAt(x, 0) > 200;
        expect(
          isBrightWhite,
          isFalse,
          reason: 'Found unexpected white border pixel at ($x, 0)',
        );
      }
      for (var y = 0; y < decoded.height; y++) {
        final isBrightWhite =
            decoded.alphaAt(0, y) > 0 &&
            decoded.redAt(0, y) > 200 &&
            decoded.greenAt(0, y) > 200 &&
            decoded.blueAt(0, y) > 200;
        expect(
          isBrightWhite,
          isFalse,
          reason: 'Found unexpected white border pixel at (0, $y)',
        );
      }
    },
  );

  test('wraps very long labels cleanly inside 1080x1920 portrait frames', () async {
    final portrait = await renderer.render(
      frameWidth: 1080,
      frameHeight: 1920,
      mainTitle:
          'Milking Practice & Comprehensive Automated Parlor Equipment Sanitization Workflow',
      stepTitle:
          'Inspecting, Washing, Rinsing, and Sanitizing All Portable Milking Clusters Before Morning Shift',
    );

    expect(portrait, isNotNull);
    final maxAllowedWidth = 1080 - 2 * portrait!.marginX;
    expect(
      portrait.width,
      lessThanOrEqualTo(maxAllowedWidth),
      reason:
          'Overlay width (${portrait.width}) exceeded portrait safe width ($maxAllowedWidth)',
    );
  });

  test('loads real proportional GoogleSans glyphs rather than monospaced Ahem fallback blocks', () async {
    final narrow = await renderer.render(
      frameWidth: 1920,
      frameHeight: 1080,
      mainTitle: 'iiiiiiiiii',
      stepTitle: '',
    );
    final wide = await renderer.render(
      frameWidth: 1920,
      frameHeight: 1080,
      mainTitle: 'WWWWWWWWWW',
      stepTitle: '',
    );

    expect(narrow, isNotNull);
    expect(wide, isNotNull);
    // In Flutter's Ahem fallback font, 'i' and 'W' are both 1em squares so widths are identical.
    // In proportional GoogleSans Bold, 10 'W' glyphs are much wider than 10 'i' glyphs.
    expect(
      wide!.width,
      greaterThan((narrow!.width * 1.35).round()),
      reason:
          'Expected proportional GoogleSans metrics (narrow=${narrow.width}, wide=${wide.width})',
    );
  });
}
