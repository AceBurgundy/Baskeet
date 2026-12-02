import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../models/video_item_model.dart';
import '../../services/video_player_pool.dart';
import 'live_overlay_preview.dart';
import 'trim_and_playhead_sliders.dart';

/// Top Row of each `VideoBatchRowCard`:
/// - Large automatic video playback managed by the bounded `VideoPlayerPool`
/// - Continuous loop clamping inside `[trimStart, trimEnd]`
/// - Live two-box top-left `LiveOverlayPreview`
/// - `TrimAndPlayheadSliders` directly below the viewport
class VideoPreviewCard extends StatefulWidget {
  final VideoItemModel item;
  final VideoPlayerPool playerPool;
  final ValueChanged<(Duration start, Duration end)> onTrimChanged;
  final ValueChanged<(Duration duration, int width, int height)>?
  onPlayerInitializedMetadata;

  const VideoPreviewCard({
    super.key,
    required this.item,
    required this.playerPool,
    required this.onTrimChanged,
    this.onPlayerInitializedMetadata,
  });

  @override
  State<VideoPreviewCard> createState() => _VideoPreviewCardState();
}

class _VideoPreviewCardState extends State<VideoPreviewCard> {
  PooledPlayerHandle? _handle;
  bool _isAcquiring = false;
  bool _isScrubbing = false;
  bool _isSeekingLoop = false;
  bool _reportedMetadata = false;

  @override
  void initState() {
    super.initState();
    widget.playerPool.addListener(_onPoolChanged);
    _acquirePlayer(autoPlay: true);
  }

  @override
  void didUpdateWidget(covariant VideoPreviewCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playerPool != widget.playerPool) {
      oldWidget.playerPool.removeListener(_onPoolChanged);
      widget.playerPool.addListener(_onPoolChanged);
    }
    if (oldWidget.item.id != widget.item.id ||
        oldWidget.item.sourcePath != widget.item.sourcePath ||
        oldWidget.item.contentRevision != widget.item.contentRevision) {
      _detachHandle();
      _reportedMetadata = false;
      _acquirePlayer(autoPlay: true);
    }
  }

  @override
  void dispose() {
    widget.playerPool.removeListener(_onPoolChanged);
    _detachHandle();
    super.dispose();
  }

  void _onPoolChanged() {
    if (!mounted) return;
    final currentInPool = widget.playerPool.handleFor(widget.item.id);
    if (currentInPool != _handle) {
      _detachHandle();
      if (currentInPool != null && !currentInPool.isEvicted) {
        _attachHandle(currentInPool);
      }
      setState(() {});
    }
  }

  void _attachHandle(PooledPlayerHandle handle) {
    _handle = handle;
    handle.addListener(_onHandleTick);
    _checkMetadataAndLoop();
  }

  void _detachHandle() {
    _handle?.removeListener(_onHandleTick);
    _handle = null;
  }

  Future<void> _acquirePlayer({required bool autoPlay}) async {
    if (_isAcquiring || !mounted) return;
    setState(() {
      _isAcquiring = true;
    });
    try {
      final handle = await widget.playerPool.acquire(
        widget.item.id,
        widget.item.sourcePath,
        initialPosition: widget.item.trimStart,
        autoPlay: autoPlay,
      );
      if (!mounted) return;
      _detachHandle();
      if (!handle.isEvicted) {
        _attachHandle(handle);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isAcquiring = false;
        });
      }
    }
  }

  void _onHandleTick() {
    if (!mounted) return;
    _checkMetadataAndLoop();
    setState(() {});
  }

  void _checkMetadataAndLoop() {
    final handle = _handle;
    if (handle == null || !handle.isInitialized) return;

    if (!_reportedMetadata &&
        !widget.item.isProbed &&
        handle.duration > Duration.zero) {
      _reportedMetadata = true;
      final w = handle.size.width > 0
          ? handle.size.width.round()
          : widget.item.width;
      final h = handle.size.height > 0
          ? handle.size.height.round()
          : widget.item.height;
      final d = handle.duration;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.onPlayerInitializedMetadata?.call((d, w, h));
        }
      });
    }

    if (handle.isPlaying && !_isScrubbing && !_isSeekingLoop) {
      final pos = handle.position;
      if (pos >= widget.item.trimEnd || pos < widget.item.trimStart) {
        _isSeekingLoop = true;
        handle.seekTo(widget.item.trimStart).whenComplete(() {
          _isSeekingLoop = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final handle = _handle;
    final isReady = handle != null && handle.isInitialized && !handle.isEvicted;
    final viewportHeight = Platform.isIOS ? 220.0 : 280.0;

    final aspectRatio = (isReady &&
            handle.size.width > 0 &&
            handle.size.height > 0)
        ? (handle.size.width / handle.size.height)
        : (widget.item.width > 0 && widget.item.height > 0
              ? widget.item.width / widget.item.height
              : 16.0 / 9.0);

    final currentPos = isReady ? handle.position : widget.item.trimStart;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Container(
            height: viewportHeight,
            color: Colors.black,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    if (isReady)
                      Center(
                        child: AspectRatio(
                          aspectRatio: aspectRatio.clamp(0.3, 3.5),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              handle.buildVideoSurface(),
                              Align(
                                alignment: Alignment.topLeft,
                                child: LayoutBuilder(
                                  builder: (ctx, videoBox) {
                                    return LiveOverlayPreview(
                                      mainCategory: widget.item.mainCategory,
                                      stepLabel: widget.item.stepLabel,
                                      viewportWidth: videoBox.maxWidth,
                                      viewportHeight: videoBox.maxHeight,
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      _buildInactiveOrLoadingState(context, handle),
                    if (!isReady && widget.item.hasOverlayText)
                      Align(
                        alignment: Alignment.topLeft,
                        child: LiveOverlayPreview(
                          mainCategory: widget.item.mainCategory,
                          stepLabel: widget.item.stepLabel,
                          viewportWidth: constraints.maxWidth,
                          viewportHeight: constraints.maxHeight,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 8),
        TrimAndPlayheadSliders(
          itemId: widget.item.id,
          duration: widget.item.duration,
          trimStart: widget.item.trimStart,
          trimEnd: widget.item.trimEnd,
          currentPosition: currentPos,
          isPlaying: isReady && handle.isPlaying,
          isMuted: isReady ? handle.isMuted : true,
          onScrubStateChanged: (scrubbing) {
            _isScrubbing = scrubbing;
          },
          onTrimChanged: widget.onTrimChanged,
          onSeekRequested: (target) {
            if (isReady) {
              unawaited(handle.seekTo(target));
            } else {
              unawaited(_acquirePlayer(autoPlay: false));
            }
          },
          onTogglePlayPause: () {
            if (isReady) {
              unawaited(() async {
                if (!handle.isPlaying &&
                    (handle.position >= widget.item.trimEnd ||
                        handle.position < widget.item.trimStart)) {
                  await handle.seekTo(widget.item.trimStart);
                }
                await handle.togglePlayPause();
              }());
            } else {
              unawaited(_acquirePlayer(autoPlay: true));
            }
          },
          onToggleMute: isReady
              ? () => unawaited(handle.toggleMute())
              : null,
        ),
      ],
    );
  }

  Widget _buildInactiveOrLoadingState(
    BuildContext context,
    PooledPlayerHandle? handle,
  ) {
    final errorMsg = handle?.errorDescription;
    if (_isAcquiring) {
      return const Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      );
    }

    if (errorMsg != null && errorMsg.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: Colors.redAccent,
                size: 32,
              ),
              const SizedBox(height: 8),
              Text(
                'Preview unavailable: $errorMsg',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
            ],
          ),
        ),
      );
    }

    return InkWell(
      key: Key('activate_preview_${widget.item.id}'),
      onTap: () => _acquirePlayer(autoPlay: true),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.play_arrow_rounded,
                color: Colors.white,
                size: 34,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.item.filename,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Preview paused to save memory — Click to resume playback',
              style: TextStyle(color: Colors.white54, fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }
}
