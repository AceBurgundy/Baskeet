import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/batch_job_progress.dart';

class ExportProgressDialog extends StatefulWidget {
  final ValueListenable<BatchJobProgress?> progressListenable;
  final VoidCallback onCancel;

  const ExportProgressDialog({
    super.key,
    required this.progressListenable,
    required this.onCancel,
  });

  @override
  State<ExportProgressDialog> createState() => _ExportProgressDialogState();
}

class _ExportProgressDialogState extends State<ExportProgressDialog> {
  bool _isCancelling = false;

  void _handleCancelPressed() {
    if (_isCancelling) return;
    setState(() {
      _isCancelling = true;
    });
    widget.onCancel();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: Row(
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(width: 12),
            Text(
              _isCancelling ? 'Cancelling Export...' : 'Processing Videos...',
            ),
          ],
        ),
        content: SizedBox(
          width: 420,
          child: ValueListenableBuilder<BatchJobProgress?>(
            valueListenable: widget.progressListenable,
            builder: (context, progress, _) {
              final frac = progress?.fraction ?? 0.0;
              final pct = (frac * 100).round();
              final phaseText = _isCancelling
                  ? 'Stopping FFmpeg and cleaning up temporary files...'
                  : (progress?.phaseLabel ?? 'Starting FFmpeg pipeline...');
              final fileText = progress?.currentFilename ?? '';
              final clipInfo = progress != null && progress.totalClips > 0
                  ? 'Clip ${progress.currentClipIndex} of ${progress.totalClips}'
                  : '';

              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        clipInfo,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        '$pct%',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (!_isCancelling && frac > 0) ? frac : null,
                      minHeight: 8,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    phaseText,
                    style: const TextStyle(fontSize: 13),
                  ),
                  if (fileText.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      fileText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
        actions: [
          IconButton.filledTonal(
            key: const Key('cancel_export_button'),
            tooltip: _isCancelling ? 'Cancelling...' : 'Cancel Export',
            onPressed: _isCancelling ? null : _handleCancelPressed,
            icon: Icon(
              _isCancelling
                  ? Icons.hourglass_top_rounded
                  : Icons.cancel_outlined,
            ),
          ),
        ],
      ),
    );
  }
}
