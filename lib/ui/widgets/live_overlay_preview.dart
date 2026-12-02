import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../services/overlay_renderer.dart';

/// Live top-left Flutter mirror of `OverlayRenderer` layered over each video
/// preview viewport so edits to Main Job Category and Step are immediately
/// visible before saving.
class LiveOverlayPreview extends StatelessWidget {
  final String mainCategory;
  final String stepLabel;
  final double viewportWidth;
  final double viewportHeight;

  const LiveOverlayPreview({
    super.key,
    required this.mainCategory,
    required this.stepLabel,
    required this.viewportWidth,
    required this.viewportHeight,
  });

  @override
  Widget build(BuildContext context) {
    final cleanMain = mainCategory.trim();
    final cleanStep = stepLabel.trim();
    if (cleanMain.isEmpty && cleanStep.isEmpty) {
      return const SizedBox.shrink();
    }

    final safeH = math.max(140.0, viewportHeight);
    final safeW = math.max(180.0, viewportWidth);

    final marginX = math.max(10.0, safeW * 0.030);
    final marginY = math.max(10.0, safeH * 0.035);
    final maxBoxWidth = math.max(80.0, safeW - 2 * marginX);

    final mainFontSize = math.max(12.0, safeH * 0.045);
    final stepFontSize = math.max(10.0, safeH * 0.030);

    final padXMain = math.max(8.0, safeW * 0.018);
    final padYMain = math.max(5.0, safeH * 0.013);
    final padXStep = math.max(7.0, safeW * 0.014);
    final padYStep = math.max(4.0, safeH * 0.010);
    final boxGap = math.max(4.0, safeH * 0.008);

    final approxMainH = mainFontSize * 1.15 + 2 * padYMain;
    final approxStepH = stepFontSize * 1.15 + 2 * padYStep;
    final radiusMain = math.max(4.0, approxMainH * 0.14);
    final radiusStep = math.max(3.5, approxStepH * 0.14);

    return IgnorePointer(
      child: Padding(
        padding: EdgeInsets.only(
          left: marginX,
          top: marginY,
          right: marginX,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (cleanMain.isNotEmpty)
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxBoxWidth),
                child: DecoratedBox(
                  key: const Key('live_overlay_main_box'),
                  decoration: BoxDecoration(
                    color: OverlayRenderer.boxFillColor,
                    borderRadius: BorderRadius.circular(radiusMain),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: padXMain,
                      vertical: padYMain,
                    ),
                    child: Text(
                      cleanMain,
                      style: TextStyle(
                        fontFamily: OverlayRenderer.fontFamily,
                        fontSize: mainFontSize,
                        fontWeight: FontWeight.w700,
                        color: OverlayRenderer.mainTextColor,
                        height: 1.15,
                      ),
                    ),
                  ),
                ),
              ),
            if (cleanMain.isNotEmpty && cleanStep.isNotEmpty)
              SizedBox(height: boxGap),
            if (cleanStep.isNotEmpty)
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxBoxWidth),
                child: DecoratedBox(
                  key: const Key('live_overlay_step_box'),
                  decoration: BoxDecoration(
                    color: OverlayRenderer.boxFillColor,
                    borderRadius: BorderRadius.circular(radiusStep),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: padXStep,
                      vertical: padYStep,
                    ),
                    child: Text(
                      cleanStep,
                      style: TextStyle(
                        fontFamily: OverlayRenderer.fontFamily,
                        fontSize: stepFontSize,
                        fontWeight: FontWeight.w500,
                        color: OverlayRenderer.stepTextColor,
                        height: 1.15,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
