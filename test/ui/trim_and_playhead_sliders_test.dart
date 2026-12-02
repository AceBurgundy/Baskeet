import 'package:baskeet/models/video_item_model.dart';
import 'package:baskeet/services/video_player_pool.dart';
import 'package:baskeet/ui/widgets/live_overlay_preview.dart';
import 'package:baskeet/ui/widgets/trim_and_playhead_sliders.dart';
import 'package:baskeet/ui/widgets/video_preview_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeManagedVideoPlayer extends ManagedVideoPlayer {
  bool _initialized = false;
  bool _playing = false;
  Duration _position = Duration.zero;
  @override
  final Duration duration;
  double _volume = 1.0;
  bool disposed = false;

  FakeManagedVideoPlayer({this.duration = const Duration(seconds: 10)});

  @override
  bool get isInitialized => _initialized;

  @override
  bool get isPlaying => _playing;

  @override
  Duration get position => _position;

  @override
  Size get size => const Size(1920, 1080);

  @override
  double get volume => _volume;

  @override
  String? get errorDescription => null;

  @override
  Future<void> initialize() async {
    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> play() async {
    _playing = true;
    notifyListeners();
  }

  @override
  Future<void> pause() async {
    _playing = false;
    notifyListeners();
  }

  @override
  Future<void> seekTo(Duration position) async {
    _position = position;
    notifyListeners();
  }

  @override
  Future<void> setVolume(double volume) async {
    _volume = volume;
    notifyListeners();
  }

  @override
  Widget buildSurface() => const ColoredBox(color: Colors.blueGrey);

  @override
  Future<void> disposeAsync() async {
    if (disposed) return;
    disposed = true;
    super.dispose();
  }
}

void main() {
  group('VideoPlayerPool LRU eviction & release', () {
    test('evicts least-recently-used player when exceeding maxActive', () async {
      final created = <String, FakeManagedVideoPlayer>{};
      final pool = VideoPlayerPool(
        maxActive: 2,
        playerFactory: (path) {
          final p = FakeManagedVideoPlayer();
          created[path] = p;
          return p;
        },
      );

      final h1 = await pool.acquire('1', 'v1.mp4');
      final h2 = await pool.acquire('2', 'v2.mp4');
      expect(pool.activeCount, equals(2));
      expect(h1.isEvicted, isFalse);
      expect(h2.isEvicted, isFalse);

      // Acquiring a 3rd evicts '1'.
      final h3 = await pool.acquire('3', 'v3.mp4');
      expect(pool.activeCount, equals(2));
      expect(h1.isEvicted, isTrue);
      expect(created['v1.mp4']!.disposed, isTrue);
      expect(h2.isEvicted, isFalse);
      expect(h3.isEvicted, isFalse);

      await pool.disposeAll();
      expect(pool.activeCount, equals(0));
      expect(created['v2.mp4']!.disposed, isTrue);
      expect(created['v3.mp4']!.disposed, isTrue);
    });
  });

  group('TrimAndPlayheadSliders & LiveOverlayPreview widgets', () {
    testWidgets(
      'displays left/right trim timestamps, enforces >= 0.2s span, and guards playhead scrubbing against external updates',
      (tester) async {
        var trimStart = const Duration(seconds: 1);
        var trimEnd = const Duration(seconds: 8);
        var externalPos = const Duration(seconds: 2);
        final seeks = <Duration>[];

        late StateSetter outerSetState;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) {
                  outerSetState = setState;
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: TrimAndPlayheadSliders(
                      itemId: 'row1',
                      duration: const Duration(seconds: 10),
                      trimStart: trimStart,
                      trimEnd: trimEnd,
                      currentPosition: externalPos,
                      isPlaying: true,
                      isMuted: true,
                      onTrimChanged: (range) {
                        setState(() {
                          trimStart = range.$1;
                          trimEnd = range.$2;
                        });
                      },
                      onSeekRequested: seeks.add,
                    ),
                  );
                },
              ),
            ),
          ),
        );

        expect(
          (tester.widget(find.byKey(const Key('trim_start_label_row1')))
                  as Text)
              .data,
          equals('00:01.0'),
        );
        expect(
          (tester.widget(find.byKey(const Key('trim_end_label_row1'))) as Text)
              .data,
          equals('00:08.0'),
        );
        expect(
          (tester.widget(find.byKey(const Key('cut_duration_label_row1')))
                  as Text)
              .data,
          equals('Cut: 00:07.0'),
        );

        // Drag playhead slider mid-way and verify external position tick does NOT override active user drag.
        final playheadFinder = find.byKey(const Key('playhead_slider_row1'));
        final playheadCenter = tester.getCenter(playheadFinder);
        final gesture = await tester.startGesture(playheadCenter);
        await tester.pump();
        await gesture.moveBy(const Offset(80, 0));
        await tester.pump();

        final draggedLabel =
            (tester.widget(find.byKey(const Key('playhead_label_row1')))
                    as Text)
                .data;

        // Simulate external video playback stream ticking back to 00:01.2 while user holds finger/mouse down.
        outerSetState(() {
          externalPos = const Duration(milliseconds: 1200);
        });
        await tester.pump();

        final labelDuringExternalTick =
            (tester.widget(find.byKey(const Key('playhead_label_row1')))
                    as Text)
                .data;
        expect(
          labelDuringExternalTick,
          equals(draggedLabel),
          reason: 'Drag guard must ignore external stream ticks while scrubbing',
        );

        await gesture.up();
        await tester.pump();
        expect(seeks, isNotEmpty);

        // Collapse RangeSlider check via callback invocation.
        final rangeSlider = tester.widget<RangeSlider>(
          find.byKey(const Key('trim_range_slider_row1')),
        );
        rangeSlider.onChanged!(const RangeValues(5000, 5050));
        await tester.pump();

        expect(
          (trimEnd - trimStart) >= kMinTrimSpan,
          isTrue,
          reason: 'RangeSlider must enforce >= 200ms minimum span',
        );
      },
    );

    testWidgets('LiveOverlayPreview renders 0, 1, or 2 borderless boxes', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: LiveOverlayPreview(
              mainCategory: '',
              stepLabel: '',
              viewportWidth: 640,
              viewportHeight: 360,
            ),
          ),
        ),
      );
      expect(find.byKey(const Key('live_overlay_main_box')), findsNothing);
      expect(find.byKey(const Key('live_overlay_step_box')), findsNothing);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: LiveOverlayPreview(
              mainCategory: 'Milking Practice',
              stepLabel: 'Sanitizing Equipment',
              viewportWidth: 640,
              viewportHeight: 360,
            ),
          ),
        ),
      );
      expect(find.byKey(const Key('live_overlay_main_box')), findsOneWidget);
      expect(find.byKey(const Key('live_overlay_step_box')), findsOneWidget);

      final mainDecorated = tester.widget<DecoratedBox>(
        find.byKey(const Key('live_overlay_main_box')),
      );
      final boxDeco = mainDecorated.decoration as BoxDecoration;
      expect(boxDeco.border, isNull);
    });

    testWidgets(
      'VideoPreviewCard keeps paused playhead at inspected position outside [trimStart, trimEnd] instead of snapping back',
      (tester) async {
        late FakeManagedVideoPlayer fakePlayer;
        final pool = VideoPlayerPool(
          maxActive: 2,
          playerFactory: (_) {
            fakePlayer = FakeManagedVideoPlayer(
              duration: const Duration(seconds: 10),
            );
            return fakePlayer;
          },
        );
        addTearDown(pool.dispose);

        const item = VideoItemModel(
          id: 'paused_inspect',
          sourcePath: r'C:\clips\inspect.mp4',
          filename: 'inspect.mp4',
          duration: Duration(seconds: 10),
          trimStart: Duration(seconds: 1),
          trimEnd: Duration(seconds: 5),
          isProbed: true,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: VideoPreviewCard(
                item: item,
                playerPool: pool,
                onTrimChanged: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Pause playback and seek to 7.5s (beyond trimEnd=5.0s) to inspect a frame.
        await tester.tap(find.byKey(const Key('play_pause_btn_paused_inspect')));
        await tester.pump();
        expect(fakePlayer.isPlaying, isFalse);

        await fakePlayer.seekTo(const Duration(milliseconds: 7500));
        await tester.pump();

        expect(
          fakePlayer.position,
          equals(const Duration(milliseconds: 7500)),
          reason:
              'Paused VideoPreviewCard must not yank playhead back to trimStart when inspecting frames',
        );
      },
    );
  });
}
