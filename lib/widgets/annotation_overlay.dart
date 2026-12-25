import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';

/// Compact floating customization bar for the active annotation tool.
class AnnotationOptionsBar extends StatelessWidget {
  const AnnotationOptionsBar({
    super.key,
    required this.isPenTool,
    required this.isHighlighterTool,
    required this.isNoteTool,
    required this.isEraserTool,
    required this.selectedColor,
    required this.strokeWidth,
    required this.canUndo,
    required this.onColorChanged,
    required this.onStrokeWidthChanged,
    required this.onUndo,
    required this.onClearPage,
  });

  final bool isPenTool;
  final bool isHighlighterTool;
  final bool isNoteTool;
  final bool isEraserTool;
  final int selectedColor;
  final double strokeWidth;
  final bool canUndo;
  final ValueChanged<int> onColorChanged;
  final ValueChanged<double> onStrokeWidthChanged;
  final VoidCallback onUndo;
  final VoidCallback onClearPage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = isPenTool ? InkPalette.all : HighlightPalette.all;

    return Material(
      elevation: 4,
      color: theme.colorScheme.surface.withValues(alpha: 0.96),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: theme.dividerColor.withValues(alpha: 0.25)),
        ),
        child: isEraserTool
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_fix_high_rounded,
                      size: 18, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  const Text('اضغط أو اسحب فوق الخطوط لمسحها'),
                  const SizedBox(width: 10),
                  TextButton.icon(
                    onPressed: onClearPage,
                    icon: const Icon(Icons.layers_clear_rounded, size: 18),
                    label: const Text('مسح رسومات الصفحة'),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ...colors.map((c) {
                        final selected = c == selectedColor;
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: GestureDetector(
                            onTap: () => onColorChanged(c),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 140),
                              width: selected ? 30 : 25,
                              height: selected ? 30 : 25,
                              decoration: BoxDecoration(
                                color: Color(c),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: selected
                                      ? theme.colorScheme.primary
                                      : Colors.black26,
                                  width: selected ? 2.4 : 1,
                                ),
                              ),
                              child: selected
                                  ? Icon(
                                      Icons.check,
                                      size: 15,
                                      color: c == InkPalette.charcoal ||
                                              c == InkPalette.crimson ||
                                              c == InkPalette.royalBlue ||
                                              c == InkPalette.forest ||
                                              c == InkPalette.amber
                                          ? Colors.white
                                          : Colors.black87,
                                    )
                                  : null,
                            ),
                          ),
                        );
                      }),
                      if (isPenTool) ...[
                        const SizedBox(width: 6),
                        SizedBox(
                          height: 22,
                          child: VerticalDivider(
                            color: theme.dividerColor.withValues(alpha: 0.4),
                          ),
                        ),
                        IconButton(
                          tooltip: 'تراجع',
                          onPressed: canUndo ? onUndo : null,
                          icon: const Icon(Icons.undo_rounded, size: 20),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ],
                  ),
                  if (isPenTool) ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('السُمك', style: TextStyle(fontSize: 12)),
                        SizedBox(
                          width: 150,
                          child: Slider(
                            value: strokeWidth,
                            min: 0.002,
                            max: 0.014,
                            divisions: 6,
                            onChanged: onStrokeWidthChanged,
                          ),
                        ),
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          child: Container(
                            width: (strokeWidth * 1400).clamp(4, 18),
                            height: (strokeWidth * 1400).clamp(4, 18),
                            decoration: BoxDecoration(
                              color: Color(selectedColor),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ] else if (isHighlighterTool) ...[
                    const SizedBox(height: 2),
                    Text(
                      'اسحب فوق أي سطر أو فقرة لتلوينها مباشرة',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ] else if (isNoteTool) ...[
                    const SizedBox(height: 2),
                    Text(
                      'اضغط في أي مكان بالصفحة لإضافة ملاحظة نصية',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

/// Active interaction mode inside the PDF reader.
enum ReaderTool {
  read,
  areaHighlight,
  pen,
  eraser,
  note,
}

/// Renders all saved highlights, ink strokes, and sticky notes over one PDF page
/// and captures touch gestures when an annotation tool is active.
class PageAnnotationOverlay extends StatefulWidget {
  const PageAnnotationOverlay({
    super.key,
    required this.pageNumber,
    required this.pageSize,
    required this.activeTool,
    required this.selectedHighlightColor,
    required this.selectedInkColor,
    required this.strokeWidthFraction,
    required this.highlights,
    required this.strokes,
    required this.notes,
    required this.onAreaHighlightCreated,
    required this.onInkStrokeCreated,
    required this.onEraseStroke,
    required this.onAddNoteAt,
    required this.onTapHighlight,
    required this.onTapNote,
  });

  final int pageNumber;
  final Size pageSize;
  final ReaderTool activeTool;
  final int selectedHighlightColor;
  final int selectedInkColor;
  final double strokeWidthFraction;
  final List<HighlightAnnotation> highlights;
  final List<InkStroke> strokes;
  final List<StickyNote> notes;

  final ValueChanged<NormalizedRect> onAreaHighlightCreated;
  final ValueChanged<List<NormalizedPoint>> onInkStrokeCreated;
  final ValueChanged<String> onEraseStroke;
  final ValueChanged<NormalizedPoint> onAddNoteAt;
  final ValueChanged<HighlightAnnotation> onTapHighlight;
  final ValueChanged<StickyNote> onTapNote;

  @override
  State<PageAnnotationOverlay> createState() => _PageAnnotationOverlayState();
}

class _PageAnnotationOverlayState extends State<PageAnnotationOverlay> {
  List<Offset> _draftPoints = [];
  Offset? _dragStart;
  Offset? _dragCurrent;

  NormalizedPoint _toNormalized(Offset local) {
    final w = widget.pageSize.width <= 0 ? 1.0 : widget.pageSize.width;
    final h = widget.pageSize.height <= 0 ? 1.0 : widget.pageSize.height;
    return NormalizedPoint(
      (local.dx / w).clamp(0.0, 1.0),
      (local.dy / h).clamp(0.0, 1.0),
    );
  }

  void _eraseNear(Offset local) {
    final w = widget.pageSize.width;
    final h = widget.pageSize.height;
    const hitRadius = 18.0;
    for (final stroke in widget.strokes.reversed) {
      for (final p in stroke.points) {
        final offset = Offset(p.x * w, p.y * h);
        if ((offset - local).distance <= hitRadius) {
          widget.onEraseStroke(stroke.id);
          return;
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final interactiveOverlay = widget.activeTool != ReaderTool.read;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // 1. Passive visual layer for saved highlights + ink + active draft.
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _PageAnnotationsPainter(
                highlights: widget.highlights,
                strokes: widget.strokes,
                draftPoints: _draftPoints,
                draftColor: Color(widget.selectedInkColor),
                draftWidthFraction: widget.strokeWidthFraction,
                draftRect: (_dragStart != null && _dragCurrent != null)
                    ? Rect.fromPoints(_dragStart!, _dragCurrent!)
                    : null,
                draftHighlightColor: Color(widget.selectedHighlightColor),
              ),
            ),
          ),
        ),

        // 2. Interactive gesture capture layer when drawing, area-highlighting, erasing, or placing notes.
        if (interactiveOverlay)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: widget.activeTool == ReaderTool.note
                  ? (details) => widget.onAddNoteAt(_toNormalized(details.localPosition))
                  : widget.activeTool == ReaderTool.eraser
                      ? (details) => _eraseNear(details.localPosition)
                      : null,
              onPanStart: (details) {
                final pos = details.localPosition;
                if (widget.activeTool == ReaderTool.pen) {
                  setState(() => _draftPoints = [pos]);
                } else if (widget.activeTool == ReaderTool.areaHighlight) {
                  setState(() {
                    _dragStart = pos;
                    _dragCurrent = pos;
                  });
                } else if (widget.activeTool == ReaderTool.eraser) {
                  _eraseNear(pos);
                }
              },
              onPanUpdate: (details) {
                final pos = details.localPosition;
                if (widget.activeTool == ReaderTool.pen) {
                  setState(() => _draftPoints = [..._draftPoints, pos]);
                } else if (widget.activeTool == ReaderTool.areaHighlight) {
                  setState(() => _dragCurrent = pos);
                } else if (widget.activeTool == ReaderTool.eraser) {
                  _eraseNear(pos);
                }
              },
              onPanEnd: (_) {
                if (widget.activeTool == ReaderTool.pen && _draftPoints.length >= 2) {
                  final normalized = _draftPoints.map(_toNormalized).toList();
                  widget.onInkStrokeCreated(normalized);
                } else if (widget.activeTool == ReaderTool.areaHighlight &&
                    _dragStart != null &&
                    _dragCurrent != null) {
                  final rect = NormalizedRect.fromPoints(
                    _dragStart!,
                    _dragCurrent!,
                    widget.pageSize,
                  );
                  if (rect.width > 0.015 && rect.height > 0.008) {
                    widget.onAreaHighlightCreated(rect);
                  }
                }
                setState(() {
                  _draftPoints = [];
                  _dragStart = null;
                  _dragCurrent = null;
                });
              },
            ),
          ),

        // 3. Tappable hit targets for existing highlights (in read mode).
        if (widget.activeTool == ReaderTool.read)
          for (final h in widget.highlights)
            for (final r in h.rects)
              Positioned(
                left: r.left * widget.pageSize.width,
                top: r.top * widget.pageSize.height,
                width: (r.width * widget.pageSize.width).clamp(12.0, widget.pageSize.width),
                height: (r.height * widget.pageSize.height).clamp(12.0, widget.pageSize.height),
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => widget.onTapHighlight(h),
                ),
              ),

        // 4. Pinned sticky note badges (always clickable).
        for (final note in widget.notes)
          Positioned(
            left: (note.position.x * widget.pageSize.width - 14)
                .clamp(0.0, (widget.pageSize.width - 28).clamp(0.0, double.infinity)),
            top: (note.position.y * widget.pageSize.height - 14)
                .clamp(0.0, (widget.pageSize.height - 28).clamp(0.0, double.infinity)),
            child: GestureDetector(
              onTap: () => widget.onTapNote(note),
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: Color(note.colorValue),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.black54, width: 1.2),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.sticky_note_2_rounded,
                  size: 16,
                  color: Colors.black87,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _PageAnnotationsPainter extends CustomPainter {
  _PageAnnotationsPainter({
    required this.highlights,
    required this.strokes,
    required this.draftPoints,
    required this.draftColor,
    required this.draftWidthFraction,
    required this.draftRect,
    required this.draftHighlightColor,
  });

  final List<HighlightAnnotation> highlights;
  final List<InkStroke> strokes;
  final List<Offset> draftPoints;
  final Color draftColor;
  final double draftWidthFraction;
  final Rect? draftRect;
  final Color draftHighlightColor;

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Saved highlights (drawn with translucent multiply-like warmth).
    for (final h in highlights) {
      final paint = Paint()
        ..color = Color(h.colorValue).withValues(alpha: 0.42)
        ..style = PaintingStyle.fill;
      final hasNote = h.note.trim().isNotEmpty;
      for (final r in h.rects) {
        final rect = r.toPageRect(size);
        final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(3));
        canvas.drawRRect(rrect, paint);
        if (hasNote) {
          final underlinePaint = Paint()
            ..color = Color(h.colorValue).withValues(alpha: 0.95)
            ..strokeWidth = 2.0;
          canvas.drawLine(
            Offset(rect.left, rect.bottom),
            Offset(rect.right, rect.bottom),
            underlinePaint,
          );
        }
      }
    }

    // 2. Active area-highlight drag preview.
    if (draftRect != null) {
      final fill = Paint()
        ..color = draftHighlightColor.withValues(alpha: 0.35)
        ..style = PaintingStyle.fill;
      final border = Paint()
        ..color = draftHighlightColor.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      final rr = RRect.fromRectAndRadius(draftRect!, const Radius.circular(4));
      canvas.drawRRect(rr, fill);
      canvas.drawRRect(rr, border);
    }

    // 3. Saved freehand strokes.
    for (final stroke in strokes) {
      if (stroke.points.length < 2) continue;
      final paint = Paint()
        ..color = stroke.isHighlighterInk
            ? Color(stroke.colorValue).withValues(alpha: 0.35)
            : Color(stroke.colorValue)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke
        ..strokeWidth = (stroke.strokeWidthFraction * size.width).clamp(1.2, 24.0);

      final path = _buildSmoothPath(
        stroke.points.map((p) => p.toOffset(size)).toList(),
      );
      canvas.drawPath(path, paint);
    }

    // 4. Draft ink stroke currently being drawn.
    if (draftPoints.length >= 2) {
      final paint = Paint()
        ..color = draftColor
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke
        ..strokeWidth = (draftWidthFraction * size.width).clamp(1.2, 24.0);
      canvas.drawPath(_buildSmoothPath(draftPoints), paint);
    }
  }

  Path _buildSmoothPath(List<Offset> pts) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    if (pts.length == 2) {
      path.lineTo(pts.last.dx, pts.last.dy);
      return path;
    }
    for (var i = 1; i < pts.length - 1; i++) {
      final p0 = pts[i];
      final p1 = pts[i + 1];
      final mid = Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2);
      path.quadraticBezierTo(p0.dx, p0.dy, mid.dx, mid.dy);
    }
    path.lineTo(pts.last.dx, pts.last.dy);
    return path;
  }

  @override
  bool shouldRepaint(covariant _PageAnnotationsPainter old) {
    return old.highlights != highlights ||
        old.strokes != strokes ||
        old.draftPoints != draftPoints ||
        old.draftRect != draftRect ||
        old.draftColor != draftColor ||
        old.draftHighlightColor != draftHighlightColor;
  }
}
