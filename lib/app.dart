import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'services/overlay_renderer.dart';
import 'state/batch_editor_controller.dart';
import 'ui/screens/batch_editor_screen.dart';

class BaskeetApp extends StatelessWidget {
  final BatchEditorController? controller;
  final Widget? homeOverride;

  const BaskeetApp({
    super.key,
    this.controller,
    this.homeOverride,
  });

  static ThemeData buildTheme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF2E7D5B),
      brightness: Brightness.dark,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: OverlayRenderer.fontFamily,
      scaffoldBackgroundColor: const Color(0xFF111417),
      cardTheme: const CardThemeData(
        color: Color(0xFF1A1F24),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = MaterialApp(
      title: 'Baskeet - Batch Video Trimming and Labelling',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: homeOverride ?? const BatchEditorScreen(),
    );

    if (controller != null) {
      return ChangeNotifierProvider<BatchEditorController>.value(
        value: controller!,
        child: app,
      );
    }

    return ChangeNotifierProvider<BatchEditorController>(
      create: (_) => BatchEditorController(),
      child: app,
    );
  }
}
