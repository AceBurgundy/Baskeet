import 'package:flutter/material.dart';

import '../../models/video_item_model.dart';
import '../../services/video_player_pool.dart';
import 'video_metadata_inputs.dart';
import 'video_preview_card.dart';

class VideoBatchRowCard extends StatelessWidget {
  final int rowNumber;
  final VideoItemModel item;
  final bool mergeVideos;
  final String? sequenceError;
  final String? trimError;
  final VideoPlayerPool playerPool;
  final ValueChanged<(Duration start, Duration end)> onTrimChanged;
  final ValueChanged<(Duration duration, int width, int height)>?
  onPlayerInitializedMetadata;
  final ValueChanged<String> onMainCategoryChanged;
  final ValueChanged<String> onStepChanged;
  final ValueChanged<String> onSequenceIndexChanged;
  final VoidCallback onRemove;

  const VideoBatchRowCard({
    super.key,
    required this.rowNumber,
    required this.item,
    required this.mergeVideos,
    this.sequenceError,
    this.trimError,
    required this.playerPool,
    required this.onTrimChanged,
    this.onPlayerInitializedMetadata,
    required this.onMainCategoryChanged,
    required this.onStepChanged,
    required this.onSequenceIndexChanged,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: (sequenceError != null || trimError != null)
              ? colorScheme.error
              : colorScheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Compact Row Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '#$rowNumber',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Tooltip(
                    message: item.sourcePath,
                    child: Text(
                      item.filename,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                if (item.isProbed) ...[
                  const SizedBox(width: 8),
                  Text(
                    '${item.width}x${item.height}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(width: 6),
                IconButton(
                  key: Key('remove_video_btn_${item.id}'),
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Remove from batch',
                  onPressed: onRemove,
                  icon: const Icon(Icons.close_rounded, size: 19),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // TOP ROW: Large Automatic Video Playback + Start/End & Timestamp Sliders
            VideoPreviewCard(
              item: item,
              playerPool: playerPool,
              onTrimChanged: onTrimChanged,
              onPlayerInitializedMetadata: onPlayerInitializedMetadata,
            ),

            if (trimError != null) ...[
              const SizedBox(height: 6),
              Text(
                trimError!,
                style: TextStyle(color: colorScheme.error, fontSize: 12),
              ),
            ],

            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1),
            ),

            // BOTTOM ROW: Main Job Category, Step & Merge-gated Sequence Index
            VideoMetadataInputs(
              item: item,
              mergeVideos: mergeVideos,
              sequenceError: sequenceError,
              onMainCategoryChanged: onMainCategoryChanged,
              onStepChanged: onStepChanged,
              onSequenceIndexChanged: onSequenceIndexChanged,
            ),
          ],
        ),
      ),
    );
  }
}
