import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/video_item_model.dart';

String formatVideoTimestamp(Duration duration) {
  final safeMs = math.max(0, duration.inMilliseconds);
  final hours = safeMs ~/ 3600000;
  final minutes = (safeMs % 3600000) ~/ 60000;
  final seconds = (safeMs % 60000) ~/ 1000;
  final tenths = (safeMs % 1000) ~/ 100;

  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  if (hours > 0) {
    final hh = hours.toString().padLeft(2, '0');
    return '$hh:$mm:$ss.$tenths';
  }
  return '$mm:$ss.$tenths';
}

/// Dual-slider navigation block inside the Top Row of each video card:
/// 1. Start & End Trim `RangeSlider` flanked on the left and right by the
///    timestamps selected by the left and right slider thumbs.
/// 2. Live Playhead Timestamp `Slider` with a drag guard (`_isScrubbing`) so
///    live playback position updates never fight user dragging.
class TrimAndPlayheadSliders extends StatefulWidget {
  final String itemId;
  final Duration duration;
  final Duration trimStart;
  final Duration trimEnd;
  final Duration currentPosition;
  final bool isPlaying;
  final bool isMuted;
  final ValueChanged<(Duration start, Duration end)> onTrimChanged;
  final ValueChanged<Duration> onSeekRequested;
  final VoidCallback? onTogglePlayPause;
  final VoidCallback? onToggleMute;
  final ValueChanged<bool>? onScrubStateChanged;

  const TrimAndPlayheadSliders({
    super.key,
    required this.itemId,
    required this.duration,
    required this.trimStart,
    required this.trimEnd,
    required this.currentPosition,
    required this.isPlaying,
    required this.isMuted,
    required this.onTrimChanged,
    required this.onSeekRequested,
    this.onTogglePlayPause,
    this.onToggleMute,
    this.onScrubStateChanged,
  });

  @override
  State<TrimAndPlayheadSliders> createState() => _TrimAndPlayheadSlidersState();
}

class _TrimAndPlayheadSlidersState extends State<TrimAndPlayheadSliders> {
  bool _isScrubbingPlayhead = false;
  double _scrubPlayheadMs = 0.0;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final maxMs = math.max(
      kMinTrimSpan.inMilliseconds.toDouble(),
      widget.duration.inMilliseconds.toDouble(),
    );
    final minGapMs = math.min(maxMs, kMinTrimSpan.inMilliseconds.toDouble());

    final clampedStartMs = widget.trimStart.inMilliseconds
        .toDouble()
        .clamp(0.0, math.max(0.0, maxMs - minGapMs))
        .toDouble();
    final clampedEndMs = widget.trimEnd.inMilliseconds
        .toDouble()
        .clamp(clampedStartMs + minGapMs, maxMs)
        .toDouble();

    final effectivePlayheadMs = _isScrubbingPlayhead
        ? _scrubPlayheadMs.clamp(0.0, maxMs).toDouble()
        : widget.currentPosition.inMilliseconds
              .toDouble()
              .clamp(0.0, maxMs)
              .toDouble();

    final displayedPlayhead = Duration(
      milliseconds: effectivePlayheadMs.round(),
    );
    final cutDuration = Duration(
      milliseconds: math.max(0, (clampedEndMs - clampedStartMs).round()),
    );

    const monoStyle = TextStyle(
      fontFeatures: [FontFeature.tabularFigures()],
      fontSize: 12.5,
      fontWeight: FontWeight.w600,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Row A: Start & End Trim Slider with Left and Right Thumb Timestamps
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                formatVideoTimestamp(
                  Duration(milliseconds: clampedStartMs.round()),
                ),
                key: Key('trim_start_label_${widget.itemId}'),
                style: monoStyle.copyWith(color: colorScheme.primary),
              ),
            ),
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 5.0,
                  rangeThumbShape: const RoundRangeSliderThumbShape(
                    enabledThumbRadius: 8.5,
                  ),
                ),
                child: RangeSlider(
                  key: Key('trim_range_slider_${widget.itemId}'),
                  min: 0.0,
                  max: maxMs,
                  values: RangeValues(clampedStartMs, clampedEndMs),
                  onChangeStart: (_) =>
                      widget.onScrubStateChanged?.call(true),
                  onChanged: (values) {
                    var newStart = values.start;
                    var newEnd = values.end;
                    final movedStart =
                        (newStart - clampedStartMs).abs() >=
                        (newEnd - clampedEndMs).abs();

                    if (newEnd - newStart < minGapMs) {
                      if (movedStart) {
                        newStart = math.max(0.0, newEnd - minGapMs);
                        newEnd = math.min(maxMs, newStart + minGapMs);
                      } else {
                        newEnd = math.min(maxMs, newStart + minGapMs);
                        newStart = math.max(0.0, newEnd - minGapMs);
                      }
                    }

                    final startDur = Duration(milliseconds: newStart.round());
                    final endDur = Duration(milliseconds: newEnd.round());
                    widget.onTrimChanged((startDur, endDur));
                    widget.onSeekRequested(movedStart ? startDur : endDur);
                  },
                  onChangeEnd: (_) =>
                      widget.onScrubStateChanged?.call(false),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                formatVideoTimestamp(
                  Duration(milliseconds: clampedEndMs.round()),
                ),
                key: Key('trim_end_label_${widget.itemId}'),
                style: monoStyle.copyWith(color: colorScheme.primary),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        // Row B: Playhead Timestamp Slider with Play/Pause, Mute & Cut Duration
        Row(
          children: [
            IconButton(
              key: Key('play_pause_btn_${widget.itemId}'),
              visualDensity: VisualDensity.compact,
              tooltip: widget.isPlaying ? 'Pause preview' : 'Play preview',
              onPressed: widget.onTogglePlayPause,
              icon: Icon(
                widget.isPlaying
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
                size: 20,
              ),
            ),
            IconButton(
              key: Key('mute_btn_${widget.itemId}'),
              visualDensity: VisualDensity.compact,
              tooltip: widget.isMuted ? 'Unmute audio' : 'Mute audio',
              onPressed: widget.onToggleMute,
              icon: Icon(
                widget.isMuted
                    ? Icons.volume_off_rounded
                    : Icons.volume_up_rounded,
                size: 19,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              formatVideoTimestamp(displayedPlayhead),
              key: Key('playhead_label_${widget.itemId}'),
              style: monoStyle.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 3.5,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 7.0,
                  ),
                ),
                child: Slider(
                  key: Key('playhead_slider_${widget.itemId}'),
                  min: 0.0,
                  max: maxMs,
                  value: effectivePlayheadMs,
                  onChangeStart: (val) {
                    setState(() {
                      _isScrubbingPlayhead = true;
                      _scrubPlayheadMs = val;
                    });
                    widget.onScrubStateChanged?.call(true);
                  },
                  onChanged: (val) {
                    setState(() {
                      _isScrubbingPlayhead = true;
                      _scrubPlayheadMs = val;
                    });
                    widget.onSeekRequested(
                      Duration(milliseconds: val.round()),
                    );
                  },
                  onChangeEnd: (val) {
                    final target = Duration(milliseconds: val.round());
                    setState(() {
                      _isScrubbingPlayhead = false;
                      _scrubPlayheadMs = val;
                    });
                    widget.onSeekRequested(target);
                    widget.onScrubStateChanged?.call(false);
                  },
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: colorScheme.secondaryContainer.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'Cut: ${formatVideoTimestamp(cutDuration)}',
                key: Key('cut_duration_label_${widget.itemId}'),
                style: monoStyle.copyWith(
                  fontSize: 11.5,
                  color: colorScheme.onSecondaryContainer,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
