import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Thin adapter over `VideoPlayerController` so `VideoPlayerPool` and
/// `VideoPreviewCard` are 100% unit/widget testable without native textures.
abstract class ManagedVideoPlayer extends ChangeNotifier {
  bool get isInitialized;
  bool get isPlaying;
  Duration get position;
  Duration get duration;
  Size get size;
  double get volume;
  String? get errorDescription;

  Future<void> initialize();
  Future<void> play();
  Future<void> pause();
  Future<void> seekTo(Duration position);
  Future<void> setVolume(double volume);
  Widget buildSurface();
  Future<void> disposeAsync();
}

class NativeManagedVideoPlayer extends ManagedVideoPlayer {
  final VideoPlayerController _controller;
  bool _disposed = false;

  NativeManagedVideoPlayer(String filePath)
    : _controller = VideoPlayerController.file(
        File(filePath),
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      ) {
    _controller.addListener(_onControllerTick);
  }

  void _onControllerTick() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  bool get isInitialized => _controller.value.isInitialized;

  @override
  bool get isPlaying => _controller.value.isPlaying;

  @override
  Duration get position => _controller.value.position;

  @override
  Duration get duration => _controller.value.duration;

  @override
  Size get size => _controller.value.size;

  @override
  double get volume => _controller.value.volume;

  @override
  String? get errorDescription => _controller.value.errorDescription;

  @override
  Future<void> initialize() async {
    await _controller.initialize();
    await _controller.setLooping(true);
  }

  @override
  Future<void> play() => _controller.play();

  @override
  Future<void> pause() => _controller.pause();

  @override
  Future<void> seekTo(Duration position) => _controller.seekTo(position);

  @override
  Future<void> setVolume(double volume) => _controller.setVolume(volume);

  @override
  Widget buildSurface() {
    if (!_controller.value.isInitialized) {
      return const SizedBox.shrink();
    }
    return VideoPlayer(_controller);
  }

  bool _superDisposed = false;

  @override
  Future<void> disposeAsync() async {
    if (!_disposed) {
      _disposed = true;
      _controller.removeListener(_onControllerTick);
      try {
        await _controller.pause();
      } catch (_) {}
      try {
        await _controller.dispose();
      } catch (_) {}
    }
    if (!_superDisposed) {
      _superDisposed = true;
      super.dispose();
    }
  }

  @override
  void dispose() {
    if (!_disposed) {
      _disposed = true;
      _controller.removeListener(_onControllerTick);
      unawaited(_controller.dispose());
    }
    if (!_superDisposed) {
      _superDisposed = true;
      super.dispose();
    }
  }
}

typedef ManagedVideoPlayerFactory = ManagedVideoPlayer Function(String filePath);

class PooledPlayerHandle extends ChangeNotifier {
  final String itemId;
  final String filePath;
  final ManagedVideoPlayer player;

  bool _isEvicted = false;
  bool _isMuted = true;

  PooledPlayerHandle({
    required this.itemId,
    required this.filePath,
    required this.player,
  }) {
    player.addListener(_forwardUpdate);
  }

  bool get isEvicted => _isEvicted;
  bool get isMuted => _isMuted;
  bool get isInitialized => !_isEvicted && player.isInitialized;
  bool get isPlaying => !_isEvicted && player.isPlaying;
  Duration get position => _isEvicted ? Duration.zero : player.position;
  Duration get duration => _isEvicted ? Duration.zero : player.duration;
  Size get size => _isEvicted ? Size.zero : player.size;
  String? get errorDescription => _isEvicted ? null : player.errorDescription;

  void _forwardUpdate() {
    if (!_isEvicted) {
      notifyListeners();
    }
  }

  Future<void> togglePlayPause() async {
    if (_isEvicted || !player.isInitialized) return;
    if (player.isPlaying) {
      await player.pause();
    } else {
      await player.play();
    }
    notifyListeners();
  }

  Future<void> toggleMute() async {
    if (_isEvicted || !player.isInitialized) return;
    _isMuted = !_isMuted;
    await player.setVolume(_isMuted ? 0.0 : 1.0);
    notifyListeners();
  }

  Future<void> seekTo(Duration target) async {
    if (_isEvicted || !player.isInitialized) return;
    await player.seekTo(target);
    notifyListeners();
  }

  Widget buildVideoSurface() {
    if (_isEvicted || !player.isInitialized) {
      return const SizedBox.shrink();
    }
    return player.buildSurface();
  }

  Future<void> _evictAndDispose() async {
    if (_isEvicted) return;
    _isEvicted = true;
    player.removeListener(_forwardUpdate);
    notifyListeners();
    await player.disposeAsync();
    super.dispose();
  }
}

/// Bounded LRU pool capping concurrent active native video decoders (`3` on
/// Windows, `2` on iOS) so batches of 20-50+ videos never exhaust GPU textures
/// or RAM, and allowing deterministic release of file locks before in-place overwrites.
class VideoPlayerPool extends ChangeNotifier {
  final int maxActive;
  final ManagedVideoPlayerFactory _playerFactory;
  final LinkedHashMap<String, PooledPlayerHandle> _active =
      LinkedHashMap<String, PooledPlayerHandle>();

  Future<void> _serialQueue = Future<void>.value();

  VideoPlayerPool({
    int? maxActive,
    ManagedVideoPlayerFactory? playerFactory,
  }) : maxActive = maxActive ?? (Platform.isIOS ? 2 : 3),
       _playerFactory = playerFactory ?? ((path) => NativeManagedVideoPlayer(path));

  int get activeCount => _active.length;

  PooledPlayerHandle? handleFor(String itemId) => _active[itemId];

  bool isActive(String itemId) =>
      _active.containsKey(itemId) && !_active[itemId]!.isEvicted;

  Future<PooledPlayerHandle> acquire(
    String itemId,
    String filePath, {
    Duration initialPosition = Duration.zero,
    bool autoPlay = true,
  }) {
    final completer = Completer<PooledPlayerHandle>();
    _serialQueue = _serialQueue.then((_) async {
      try {
        final existing = _active.remove(itemId);
        if (existing != null &&
            !existing.isEvicted &&
            existing.filePath == filePath) {
          _active[itemId] = existing;
          completer.complete(existing);
          return;
        }
        if (existing != null) {
          await existing._evictAndDispose();
        }

        while (_active.length >= maxActive) {
          final oldestKey = _active.keys.first;
          final oldest = _active.remove(oldestKey);
          if (oldest != null) {
            await oldest._evictAndDispose();
          }
        }

        final player = _playerFactory(filePath);
        final handle = PooledPlayerHandle(
          itemId: itemId,
          filePath: filePath,
          player: player,
        );
        _active[itemId] = handle;

        try {
          await player.initialize();
          await player.setVolume(0.0);
          if (initialPosition > Duration.zero) {
            await player.seekTo(initialPosition);
          }
          if (autoPlay) {
            await player.play();
          }
        } catch (_) {
          // Keep handle registered so UI can display errorDescription gracefully.
        }

        notifyListeners();
        completer.complete(handle);
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<void> release(String itemId) {
    final completer = Completer<void>();
    _serialQueue = _serialQueue.then((_) async {
      final removed = _active.remove(itemId);
      if (removed != null) {
        await removed._evictAndDispose();
        notifyListeners();
      }
      completer.complete();
    });
    return completer.future;
  }

  Future<void> disposeAll() {
    final completer = Completer<void>();
    _serialQueue = _serialQueue.then((_) async {
      final handles = _active.values.toList();
      _active.clear();
      for (final h in handles) {
        await h._evictAndDispose();
      }
      notifyListeners();
      completer.complete();
    });
    return completer.future;
  }

  @override
  void dispose() {
    final handles = _active.values.toList();
    _active.clear();
    for (final h in handles) {
      unawaited(h._evictAndDispose());
    }
    super.dispose();
  }
}
