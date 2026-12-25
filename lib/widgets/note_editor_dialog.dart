import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class NoteEditorResult {
  const NoteEditorResult({
    required this.text,
    required this.colorValue,
    this.deleted = false,
  });

  final String text;
  final int colorValue;
  final bool deleted;
}

/// Clean modal sheet for creating or editing sticky notes and highlight comments.
Future<NoteEditorResult?> showNoteEditorSheet(
  BuildContext context, {
  required String title,
  String initialText = '',
  String? quotedText,
  int initialColor = HighlightPalette.yellow,
  bool allowDelete = false,
  String hintText = 'اكتب ملاحظتك أو فكرتك هنا...',
}) {
  return showModalBottomSheet<NoteEditorResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _NoteEditorSheetBody(
      title: title,
      initialText: initialText,
      quotedText: quotedText,
      initialColor: initialColor,
      allowDelete: allowDelete,
      hintText: hintText,
    ),
  );
}

class _NoteEditorSheetBody extends StatefulWidget {
  const _NoteEditorSheetBody({
    required this.title,
    required this.initialText,
    required this.initialColor,
    required this.allowDelete,
    required this.hintText,
    this.quotedText,
  });

  final String title;
  final String initialText;
  final String? quotedText;
  final int initialColor;
  final bool allowDelete;
  final String hintText;

  @override
  State<_NoteEditorSheetBody> createState() => _NoteEditorSheetBodyState();
}

class _NoteEditorSheetBodyState extends State<_NoteEditorSheetBody> {
  late final TextEditingController _controller;
  late int _selectedColor;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
    _selectedColor = widget.initialColor;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottomInset + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.title,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (widget.allowDelete)
                IconButton(
                  tooltip: 'حذف',
                  onPressed: () => Navigator.pop(
                    context,
                    NoteEditorResult(
                      text: _controller.text,
                      colorValue: _selectedColor,
                      deleted: true,
                    ),
                  ),
                  icon: Icon(Icons.delete_outline, color: theme.colorScheme.error),
                ),
            ],
          ),
          if (widget.quotedText != null && widget.quotedText!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Color(_selectedColor).withValues(alpha: 0.28),
                borderRadius: BorderRadius.circular(12),
                border: Border(
                  right: BorderSide(color: Color(_selectedColor), width: 4),
                ),
              ),
              child: Text(
                widget.quotedText!.trim(),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: HighlightPalette.all.map((colorVal) {
              final selected = colorVal == _selectedColor;
              return GestureDetector(
                onTap: () => setState(() => _selectedColor = colorVal),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Color(colorVal),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? theme.colorScheme.primary : Colors.black26,
                      width: selected ? 2.6 : 1,
                    ),
                    boxShadow: selected
                        ? [
                            BoxShadow(
                              color: Color(colorVal).withValues(alpha: 0.6),
                              blurRadius: 8,
                            ),
                          ]
                        : null,
                  ),
                  child: selected
                      ? const Icon(Icons.check, size: 18, color: Colors.black87)
                      : null,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            minLines: 3,
            maxLines: 6,
            autofocus: widget.initialText.isEmpty,
            decoration: InputDecoration(
              hintText: widget.hintText,
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('إلغاء'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: () => Navigator.pop(
                    context,
                    NoteEditorResult(
                      text: _controller.text.trim(),
                      colorValue: _selectedColor,
                    ),
                  ),
                  icon: const Icon(Icons.check_rounded, size: 20),
                  label: const Text('حفظ'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
