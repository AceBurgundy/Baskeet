import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/video_item_model.dart';

/// Bottom Row of each `VideoBatchRowCard`:
/// 1. Main Job Category Input (Data for top box)
/// 2. Step Input (Data for smaller box)
/// 3. Index in the video (Determines sequence in merged video — enabled ONLY when Merge Videos is checked)
class VideoMetadataInputs extends StatefulWidget {
  static const List<String> presetCategories = <String>[
    'Forage',
    'Chopping',
    'Silage Making',
    'Feeding',
    'Farm Job',
    'Milking Practice',
    'Grass Feeding',
  ];

  final VideoItemModel item;
  final bool mergeVideos;
  final String? sequenceError;
  final ValueChanged<String> onMainCategoryChanged;
  final ValueChanged<String> onStepChanged;
  final ValueChanged<String> onSequenceIndexChanged;

  const VideoMetadataInputs({
    super.key,
    required this.item,
    required this.mergeVideos,
    this.sequenceError,
    required this.onMainCategoryChanged,
    required this.onStepChanged,
    required this.onSequenceIndexChanged,
  });

  @override
  State<VideoMetadataInputs> createState() => _VideoMetadataInputsState();
}

class _VideoMetadataInputsState extends State<VideoMetadataInputs> {
  late final TextEditingController _categoryController;
  late final TextEditingController _stepController;
  late final TextEditingController _indexController;

  @override
  void initState() {
    super.initState();
    _categoryController = TextEditingController(text: widget.item.mainCategory);
    _stepController = TextEditingController(text: widget.item.stepLabel);
    _indexController = TextEditingController(
      text: widget.item.sequenceIndexText,
    );
  }

  @override
  void didUpdateWidget(covariant VideoMetadataInputs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.item.mainCategory != _categoryController.text) {
      _categoryController.value = TextEditingValue(
        text: widget.item.mainCategory,
        selection: TextSelection.collapsed(
          offset: widget.item.mainCategory.length,
        ),
      );
    }
    if (widget.item.stepLabel != _stepController.text) {
      _stepController.value = TextEditingValue(
        text: widget.item.stepLabel,
        selection: TextSelection.collapsed(
          offset: widget.item.stepLabel.length,
        ),
      );
    }
    if (widget.item.sequenceIndexText != _indexController.text) {
      _indexController.value = TextEditingValue(
        text: widget.item.sequenceIndexText,
        selection: TextSelection.collapsed(
          offset: widget.item.sequenceIndexText.length,
        ),
      );
    }
  }

  @override
  void dispose() {
    _categoryController.dispose();
    _stepController.dispose();
    _indexController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categoryField = TextField(
      key: Key('main_category_input_${widget.item.id}'),
      controller: _categoryController,
      onChanged: widget.onMainCategoryChanged,
      decoration: InputDecoration(
        labelText: 'Main Job Category (Top Box)',
        hintText: 'e.g. Forage, Milking Practice',
        isDense: true,
        border: const OutlineInputBorder(),
        suffixIcon: PopupMenuButton<String>(
          tooltip: 'Quick select category',
          icon: const Icon(Icons.arrow_drop_down_rounded),
          onSelected: (selected) {
            _categoryController.text = selected;
            widget.onMainCategoryChanged(selected);
          },
          itemBuilder: (context) => VideoMetadataInputs.presetCategories
              .map(
                (cat) => PopupMenuItem<String>(
                  value: cat,
                  child: Text(cat),
                ),
              )
              .toList(),
        ),
      ),
    );

    final stepField = TextField(
      key: Key('step_input_${widget.item.id}'),
      controller: _stepController,
      onChanged: widget.onStepChanged,
      decoration: const InputDecoration(
        labelText: 'Step (Smaller Box)',
        hintText: 'e.g. Chopping Napier, Sanitizing Equipment',
        isDense: true,
        border: OutlineInputBorder(),
      ),
    );

    final indexField = TextField(
      key: Key('sequence_index_input_${widget.item.id}'),
      controller: _indexController,
      enabled: widget.mergeVideos,
      keyboardType: TextInputType.number,
      inputFormatters: <TextInputFormatter>[
        FilteringTextInputFormatter.digitsOnly,
      ],
      onChanged: widget.onSequenceIndexChanged,
      decoration: InputDecoration(
        labelText: 'Index in Video',
        hintText: widget.mergeVideos ? '1, 2, 3...' : 'Merge off',
        errorText: widget.mergeVideos ? widget.sequenceError : null,
        isDense: true,
        border: const OutlineInputBorder(),
        prefixIcon: const Icon(Icons.format_list_numbered_rounded, size: 18),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 680) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 4, child: categoryField),
              const SizedBox(width: 12),
              Expanded(flex: 4, child: stepField),
              const SizedBox(width: 12),
              SizedBox(width: 175, child: indexField),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            categoryField,
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: stepField),
                const SizedBox(width: 10),
                SizedBox(width: 145, child: indexField),
              ],
            ),
          ],
        );
      },
    );
  }
}
