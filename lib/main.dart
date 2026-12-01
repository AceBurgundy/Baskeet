import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:fvp/fvp.dart' as fvp;
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'services/overlay_renderer.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Register hardware-accelerated MDK video decoder on desktop platforms
  // while keeping native AVFoundation on iOS.
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    fvp.registerWith(
      options: <String, Object>{
        'platforms': <String>['windows', 'linux', 'macos'],
      },
    );
  }

  unawaited(OverlayRenderer.ensureFontsLoaded());

  if (Platform.isWindows) {
    await windowManager.ensureInitialized();
    const windowOptions = WindowOptions(
      size: Size(1360, 860),
      minimumSize: Size(920, 640),
      center: true,
      title: 'Baskeet - Batch Video Trimming and Labelling',
    );
    await windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();
    });
  }

  runApp(const BaskeetApp());
}
