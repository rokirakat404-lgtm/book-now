import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfrx/pdfrx.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/annotation_overlay.dart';
import '../widgets/annotations_sheet.dart';
import '../widgets/note_editor_dialog.dart';

/// Full-featured PDF reader with:
/// - Smooth scrolling & zoom via pdfrx
/// - Real PDF text selection highlighting in 6 colors (+ copy & note attachment)
/// - Free-form area highlighting (great for scanned books & diagrams)
/// - Freehand pen drawing with color, stroke width, undo, and eraser
/// - Sticky notes pinned to exact normalized page coordinates
/// - In-book text search, page jump slider, bookmarks, Light/Sepia/Dark reading modes
class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    super.key,
    required this.appState,
    required this.book,
  });

  final AppState appState;
  final BookRecord book;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  final PdfViewerController _viewerController = PdfViewerController();
  late final PdfTextSearcher _textSearcher;
  final TextEditingController _searchController = TextEditingController();

  ReaderTool _activeTool = ReaderTool.read;
  int _selectedHighlightColor = HighlightPalette.yellow;
  int _selectedInkColor = InkPalette.crimson;
  double _strokeWidthFraction = 0.004;

  int _currentPage = 1;
  int _totalPages = 1;
  bool _isSearchOpen = false;
  bool _viewerReady = false;
  bool _showPageChrome = true;

  PdfTextSelection? _activeTextSelection;
  final List<String> _sessionStrokeUndoStack = [];
  Timer? _progressSaveTimer;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.book.currentPage;
    _totalPages = widget.book.totalPages > 0 ? widget.book.totalPages : 1;
    _textSearcher = PdfTextSearcher(_viewerController)
      ..addListener(() {
        if (mounted) setState(() {});
      });
    widget.appState.addListener(_onAppStateChanged);
  }

  @override
  void dispose() {
    _progressSaveTimer?.cancel();
    widget.appState.removeListener(_onAppStateChanged);
    _textSearcher.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onAppStateChanged() {
    if (mounted) setState(() {});
  }

  void _scheduleProgressSave(int pageNumber, [int? totalPages]) {
    _progressSaveTimer?.cancel();
    _progressSaveTimer = Timer(const Duration(milliseconds: 350), () {
      widget.appState.updateBookProgress(
        bookId: widget.book.id,
        currentPage: pageNumber,
        totalPages: totalPages,
      );
    });
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _highlightSelectedText(
    int colorValue, {
    bool askForNote = false,
  }) async {
    final selection = _activeTextSelection;
    if (selection == null || !selection.hasSelectedText) return;

    try {
      final text = (await selection.getSelectedText()).trim();
      final ranges = await selection.getSelectedTextRanges();
      if (ranges.isEmpty) {
        _showMessage('تعذّر تحديد موقع النص. جرّب أداة التظليل الحر.');
        return;
      }

      String note = '';
      int finalColor = colorValue;
      if (askForNote && mounted) {
        final result = await showNoteEditorSheet(
          context,
          title: 'تظليل مع ملاحظة',
          quotedText: text,
          initialColor: colorValue,
          hintText: 'اكتب تعليقك أو فكرتك حول هذا المقتطف...',
        );
        if (result == null) return;
        note = result.text;
        finalColor = result.colorValue;
      }

      // Group ranges per page so multi-page selections remain accurately anchored.
      final byPage = <int, List<NormalizedRect>>{};
      for (final range in ranges) {
        final page = _viewerController.document.pages[range.pageNumber - 1];
        final pageW = page.width <= 0 ? 1.0 : page.width;
        final pageH = page.height <= 0 ? 1.0 : page.height;
        final pageRects = byPage.putIfAbsent(range.pageNumber, () => []);
        for (final fragment in range.enumerateFragmentBoundingRects()) {
          final r = fragment.bounds;
          // Convert PDF bottom-left Y-up coords to normalized top-left Y-down coords.
          final norm = NormalizedRect(
            left: (r.left / pageW).clamp(0.0, 1.0),
            right: (r.right / pageW).clamp(0.0, 1.0),
            top: ((pageH - r.top) / pageH).clamp(0.0, 1.0),
            bottom: ((pageH - r.bottom) / pageH).clamp(0.0, 1.0),
          );
          if (norm.width > 0.002 && norm.height > 0.002) {
            pageRects.add(norm);
          }
        }
      }

      for (final entry in byPage.entries) {
        if (entry.value.isEmpty) continue;
        await widget.appState.addHighlight(
          bookId: widget.book.id,
          pageNumber: entry.key,
          rects: entry.value,
          colorValue: finalColor,
          textSnippet: text,
          note: note,
        );
      }

      if (selection is PdfTextSelectionDelegate) {
        await selection.clearTextSelection();
      }
      setState(() {
        _activeTextSelection = null;
        _selectedHighlightColor = finalColor;
      });
      _showMessage('تم حفظ التظليل محلياً ✓');
    } catch (e) {
      _showMessage('تعذّر حفظ التظليل: $e');
    }
  }

  Future<void> _copySelectedText() async {
    final selection = _activeTextSelection;
    if (selection == null || !selection.hasSelectedText) return;
    final text = await selection.getSelectedText();
    await Clipboard.setData(ClipboardData(text: text));
    _showMessage('تم نسخ النص المحدد');
  }

  Future<void> _editHighlight(HighlightAnnotation highlight) async {
    final result = await showNoteEditorSheet(
      context,
      title: 'تعديل التظليل والملاحظة',
      quotedText: highlight.textSnippet.isNotEmpty ? highlight.textSnippet : null,
      initialText: highlight.note,
      initialColor: highlight.colorValue,
      allowDelete: true,
      hintText: 'أضف ملاحظتك المرتبطة بهذا التظليل...',
    );
    if (result == null) return;
    if (result.deleted) {
      await widget.appState.deleteHighlight(widget.book.id, highlight.id);
      _showMessage('تم حذف التظليل');
    } else {
      await widget.appState.updateHighlight(
        bookId: widget.book.id,
        highlightId: highlight.id,
        colorValue: result.colorValue,
        note: result.text,
      );
      _showMessage('تم تحديث التظليل');
    }
  }

  Future<void> _createNoteAt(int pageNumber, NormalizedPoint point) async {
    final result = await showNoteEditorSheet(
      context,
      title: 'ملاحظة جديدة — صفحة $pageNumber',
      initialColor: _selectedHighlightColor,
      hintText: 'اكتب ملاحظتك لتثبيتها على الصفحة...',
    );
    if (result == null || result.text.trim().isEmpty) return;
    await widget.appState.addStickyNote(
      bookId: widget.book.id,
      pageNumber: pageNumber,
      position: point,
      content: result.text,
      colorValue: result.colorValue,
    );
    _showMessage('تمت إضافة الملاحظة');
  }

  Future<void> _editNote(StickyNote note) async {
    final result = await showNoteEditorSheet(
      context,
      title: 'تعديل الملاحظة — صفحة ${note.pageNumber}',
      initialText: note.content,
      initialColor: note.colorValue,
      allowDelete: true,
    );
    if (result == null) return;
    if (result.deleted) {
      await widget.appState.deleteStickyNote(widget.book.id, note.id);
      _showMessage('تم حذف الملاحظة');
    } else if (result.text.trim().isNotEmpty) {
      await widget.appState.updateStickyNote(
        bookId: widget.book.id,
        noteId: note.id,
        content: result.text,
        colorValue: result.colorValue,
      );
      _showMessage('تم تحديث الملاحظة');
    }
  }

  void _openAnnotationsSheet() {
    final annotations = widget.appState.annotationsFor(widget.book.id);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => AnnotationsSheet(
        bookTitle: widget.book.title,
        annotations: annotations,
        onJumpToPage: (page) {
          if (_viewerReady) {
            _viewerController.goToPage(pageNumber: page);
          }
        },
        onEditHighlight: _editHighlight,
        onDeleteHighlight: (h) => widget.appState.deleteHighlight(widget.book.id, h.id),
        onEditNote: _editNote,
        onDeleteNote: (n) => widget.appState.deleteStickyNote(widget.book.id, n.id),
        onDeleteBookmark: (b) =>
            widget.appState.toggleBookmark(widget.book.id, b.pageNumber),
        onExportMarkdown: () => widget.appState.exportNotesMarkdown(widget.book.id),
      ),
    );
  }

  void _cycleSurfaceMode() {
    final modes = ReaderSurfaceMode.values;
    final nextIndex = (modes.indexOf(widget.appState.surfaceMode) + 1) % modes.length;
    final nextMode = modes[nextIndex];
    widget.appState.setSurfaceMode(nextMode);
    _showMessage('وضع القراءة: ${AppTheme.surfaceLabel(nextMode)}');
  }

  Future<void> _undoLastStroke() async {
    if (_sessionStrokeUndoStack.isEmpty) return;
    final id = _sessionStrokeUndoStack.removeLast();
    await widget.appState.deleteInkStroke(widget.book.id, id);
    _showMessage('تم التراجع عن آخر خط');
  }

  Future<void> _jumpDialog() async {
    final ctrl = TextEditingController(text: '$_currentPage');
    final target = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('الانتقال إلى صفحة'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'رقم الصفحة (1 - $_totalPages)',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              final parsed = int.tryParse(ctrl.text.trim());
              if (parsed != null) {
                Navigator.pop(ctx, parsed.clamp(1, _totalPages));
              }
            },
            child: const Text('انتقال'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (target != null && _viewerReady) {
      await _viewerController.goToPage(pageNumber: target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaceMode = widget.appState.surfaceMode;
    final annotations = widget.appState.annotationsFor(widget.book.id);
    final isBookmarked = widget.appState.isPageBookmarked(widget.book.id, _currentPage);
    final fileExists = File(widget.book.localPath).existsSync();
    final hasSelection = _activeTextSelection?.hasSelectedText ?? false;
    final isDrawingOrCapturing = _activeTool != ReaderTool.read;

    return Scaffold(
      appBar: _showPageChrome
          ? AppBar(
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.book.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    'صفحة $_currentPage من $_totalPages',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: 'البحث داخل الكتاب',
                  onPressed: () => setState(() {
                    _isSearchOpen = !_isSearchOpen;
                    if (!_isSearchOpen) {
                      _searchController.clear();
                      _textSearcher.resetTextSearch();
                    }
                  }),
                  icon: Icon(_isSearchOpen ? Icons.search_off_rounded : Icons.search_rounded),
                ),
                IconButton(
                  tooltip: isBookmarked ? 'إزالة العلامة المرجعية' : 'حفظ علامة مرجعية',
                  onPressed: () async {
                    final added = await widget.appState.toggleBookmark(
                      widget.book.id,
                      _currentPage,
                    );
                    _showMessage(
                      added
                          ? 'تم حفظ العلامة المرجعية في صفحة $_currentPage'
                          : 'تمت إزالة العلامة المرجعية',
                    );
                  },
                  icon: Icon(
                    isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                    color: isBookmarked ? theme.colorScheme.primary : null,
                  ),
                ),
                IconButton(
                  tooltip: 'تغيير وضع القراءة (${AppTheme.surfaceLabel(surfaceMode)})',
                  onPressed: _cycleSurfaceMode,
                  icon: Icon(
                    surfaceMode == ReaderSurfaceMode.dark
                        ? Icons.dark_mode_rounded
                        : surfaceMode == ReaderSurfaceMode.sepia
                            ? Icons.auto_stories_rounded
                            : Icons.light_mode_rounded,
                  ),
                ),
                IconButton(
                  tooltip: 'قائمة التظليلات والملاحظات',
                  onPressed: _openAnnotationsSheet,
                  icon: Badge(
                    isLabelVisible: annotations.totalActiveCount > 0,
                    label: Text('${annotations.totalActiveCount}'),
                    child: const Icon(Icons.bookmarks_outlined),
                  ),
                ),
              ],
            )
          : null,
      body: !fileExists
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.broken_image_outlined,
                        size: 56, color: theme.colorScheme.error),
                    const SizedBox(height: 12),
                    const Text(
                      'ملف PDF غير موجود على هذا الجهاز بعد.\nإذا قمت بالمزامنة من جهاز آخر، استورد نسخة PDF لفتحها.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('العودة إلى المكتبة'),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                if (_isSearchOpen && _showPageChrome) _buildSearchBar(theme),
                Expanded(
                  child: Stack(
                    children: [
                      // Core PDF rendering engine (pdfrx) with normalized overlay layer per page.
                      PdfViewer.file(
                        widget.book.localPath,
                        controller: _viewerController,
                        initialPageNumber: _currentPage,
                        params: PdfViewerParams(
                          backgroundColor: AppTheme.readerBackdrop(surfaceMode),
                          pageImageColorFilter: AppTheme.pageColorFilter(surfaceMode),
                          panEnabled: !isDrawingOrCapturing,
                          scaleEnabled: true,
                          textSelectionParams: PdfTextSelectionParams(
                            enabled: _activeTool == ReaderTool.read,
                            showContextMenuAutomatically: false,
                            onTextSelectionChange: (selection) {
                              setState(() => _activeTextSelection = selection);
                            },
                          ),
                          onViewerReady: (document, controller) {
                            setState(() {
                              _viewerReady = true;
                              _totalPages = document.pages.length;
                            });
                            _scheduleProgressSave(_currentPage, document.pages.length);
                          },
                          onPageChanged: (pageNumber) {
                            if (pageNumber == null || pageNumber == _currentPage) return;
                            setState(() => _currentPage = pageNumber);
                            _scheduleProgressSave(pageNumber, _totalPages);
                          },
                          pagePaintCallbacks: [
                            _textSearcher.pageTextMatchPaintCallback,
                          ],
                          pageOverlaysBuilder: (context, pageRect, page) {
                            final pageHighlights = annotations.activeHighlights
                                .where((h) => h.pageNumber == page.pageNumber)
                                .toList();
                            final pageStrokes = annotations.activeStrokes
                                .where((s) => s.pageNumber == page.pageNumber)
                                .toList();
                            final pageNotes = annotations.activeNotes
                                .where((n) => n.pageNumber == page.pageNumber)
                                .toList();

                            return [
                              Positioned.fill(
                                child: PageAnnotationOverlay(
                                  pageNumber: page.pageNumber,
                                  pageSize: pageRect.size,
                                  activeTool: _activeTool,
                                  selectedHighlightColor: _selectedHighlightColor,
                                  selectedInkColor: _selectedInkColor,
                                  strokeWidthFraction: _strokeWidthFraction,
                                  highlights: pageHighlights,
                                  strokes: pageStrokes,
                                  notes: pageNotes,
                                  onAreaHighlightCreated: (rect) async {
                                    await widget.appState.addHighlight(
                                      bookId: widget.book.id,
                                      pageNumber: page.pageNumber,
                                      rects: [rect],
                                      colorValue: _selectedHighlightColor,
                                      isAreaHighlight: true,
                                    );
                                    _showMessage('تم تلوين المنطقة المحددة ✓');
                                  },
                                  onInkStrokeCreated: (points) async {
                                    final stroke = await widget.appState.addInkStroke(
                                      bookId: widget.book.id,
                                      pageNumber: page.pageNumber,
                                      points: points,
                                      colorValue: _selectedInkColor,
                                      strokeWidthFraction: _strokeWidthFraction,
                                    );
                                    _sessionStrokeUndoStack.add(stroke.id);
                                  },
                                  onEraseStroke: (strokeId) {
                                    widget.appState.deleteInkStroke(
                                      widget.book.id,
                                      strokeId,
                                    );
                                  },
                                  onAddNoteAt: (point) => _createNoteAt(page.pageNumber, point),
                                  onTapHighlight: _editHighlight,
                                  onTapNote: _editNote,
                                ),
                              ),
                            ];
                          },
                        ),
                      ),

                      // Floating quick-highlight bar whenever text is selected in Read mode.
                      if (hasSelection && _activeTool == ReaderTool.read)
                        Positioned(
                          left: 14,
                          right: 14,
                          bottom: 16,
                          child: _buildTextSelectionHighlightBar(theme),
                        ),

                      // Floating customization bar when an annotation tool is active.
                      if (!hasSelection && _activeTool != ReaderTool.read)
                        Positioned(
                          left: 12,
                          right: 12,
                          bottom: 14,
                          child: Center(
                            child: AnnotationOptionsBar(
                              isPenTool: _activeTool == ReaderTool.pen,
                              isHighlighterTool: _activeTool == ReaderTool.areaHighlight,
                              isNoteTool: _activeTool == ReaderTool.note,
                              isEraserTool: _activeTool == ReaderTool.eraser,
                              selectedColor: _activeTool == ReaderTool.pen
                                  ? _selectedInkColor
                                  : _selectedHighlightColor,
                              strokeWidth: _strokeWidthFraction,
                              canUndo: _sessionStrokeUndoStack.isNotEmpty,
                              onColorChanged: (color) => setState(() {
                                if (_activeTool == ReaderTool.pen) {
                                  _selectedInkColor = color;
                                } else {
                                  _selectedHighlightColor = color;
                                }
                              }),
                              onStrokeWidthChanged: (w) =>
                                  setState(() => _strokeWidthFraction = w),
                              onUndo: _undoLastStroke,
                              onClearPage: () async {
                                await widget.appState.clearPageStrokes(
                                  widget.book.id,
                                  _currentPage,
                                );
                                _showMessage('تم مسح رسومات صفحة $_currentPage');
                              },
                            ),
                          ),
                        ),

                      // Compact chrome toggle button in top-left corner when fullscreen.
                      if (!_showPageChrome)
                        Positioned(
                          top: MediaQuery.of(context).padding.top + 8,
                          left: 12,
                          child: FloatingActionButton.small(
                            heroTag: 'show_chrome',
                            onPressed: () => setState(() => _showPageChrome = true),
                            child: const Icon(Icons.unfold_more_rounded),
                          ),
                        ),
                    ],
                  ),
                ),

                // Bottom tool rail & page progress slider.
                if (_showPageChrome) _buildBottomToolbar(theme),
              ],
            ),
    );
  }

  Widget _buildSearchBar(ThemeData theme) {
    final matchesCount = _textSearcher.matches.length;
    final currentIdx = _textSearcher.currentIndex;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          bottom: BorderSide(color: theme.dividerColor.withValues(alpha: 0.25)),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onSubmitted: (value) {
                if (value.trim().isNotEmpty) {
                  _textSearcher.startTextSearch(value.trim());
                }
              },
              decoration: InputDecoration(
                isDense: true,
                hintText: 'ابحث عن كلمة داخل الكتاب...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixText: matchesCount > 0
                    ? '${(currentIdx ?? 0) + 1}/$matchesCount'
                    : null,
              ),
            ),
          ),
          IconButton(
            tooltip: 'السابق',
            onPressed: matchesCount > 0 ? _textSearcher.goToPrevMatch : null,
            icon: const Icon(Icons.keyboard_arrow_up_rounded),
          ),
          IconButton(
            tooltip: 'التالي',
            onPressed: matchesCount > 0 ? _textSearcher.goToNextMatch : null,
            icon: const Icon(Icons.keyboard_arrow_down_rounded),
          ),
        ],
      ),
    );
  }

  Widget _buildTextSelectionHighlightBar(ThemeData theme) {
    return Material(
      elevation: 6,
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            const Text(
              'تلوين:',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            ...HighlightPalette.all.map((color) {
              return InkWell(
                onTap: () => _highlightSelectedText(color),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: Color(color),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.black26),
                  ),
                ),
              );
            }),
            IconButton.filledTonal(
              tooltip: 'تظليل مع ملاحظة',
              onPressed: () => _highlightSelectedText(
                _selectedHighlightColor,
                askForNote: true,
              ),
              icon: const Icon(Icons.note_add_outlined, size: 20),
              visualDensity: VisualDensity.compact,
            ),
            IconButton.filledTonal(
              tooltip: 'نسخ النص',
              onPressed: _copySelectedText,
              icon: const Icon(Icons.copy_rounded, size: 19),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomToolbar(ThemeData theme) {
    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border(
            top: BorderSide(color: theme.dividerColor.withValues(alpha: 0.25)),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_totalPages > 1)
              Row(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: _jumpDialog,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      child: Text(
                        '$_currentPage / $_totalPages',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      value: _currentPage.clamp(1, _totalPages).toDouble(),
                      min: 1,
                      max: _totalPages.toDouble(),
                      divisions: _totalPages > 1 ? _totalPages - 1 : null,
                      onChanged: (value) {
                        final target = value.round();
                        setState(() => _currentPage = target);
                      },
                      onChangeEnd: (value) {
                        if (_viewerReady) {
                          _viewerController.goToPage(pageNumber: value.round());
                        }
                      },
                    ),
                  ),
                  IconButton(
                    tooltip: 'إخفاء الأشرطة (ملء الشاشة)',
                    onPressed: () => setState(() => _showPageChrome = false),
                    icon: const Icon(Icons.fullscreen_rounded, size: 20),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _ToolButton(
                  icon: Icons.menu_book_rounded,
                  label: 'قراءة',
                  selected: _activeTool == ReaderTool.read,
                  onTap: () => setState(() => _activeTool = ReaderTool.read),
                ),
                _ToolButton(
                  icon: Icons.border_color_rounded,
                  label: 'تلوين حر',
                  selected: _activeTool == ReaderTool.areaHighlight,
                  accentColor: Color(_selectedHighlightColor),
                  onTap: () => setState(() => _activeTool = ReaderTool.areaHighlight),
                ),
                _ToolButton(
                  icon: Icons.edit_rounded,
                  label: 'قلم',
                  selected: _activeTool == ReaderTool.pen,
                  accentColor: Color(_selectedInkColor),
                  onTap: () => setState(() => _activeTool = ReaderTool.pen),
                ),
                _ToolButton(
                  icon: Icons.auto_fix_high_rounded,
                  label: 'ممحاة',
                  selected: _activeTool == ReaderTool.eraser,
                  onTap: () => setState(() => _activeTool = ReaderTool.eraser),
                ),
                _ToolButton(
                  icon: Icons.sticky_note_2_rounded,
                  label: 'ملاحظة',
                  selected: _activeTool == ReaderTool.note,
                  onTap: () => setState(() => _activeTool = ReaderTool.note),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.accentColor,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeBg = theme.colorScheme.primaryContainer;
    final fg = selected ? theme.colorScheme.onPrimaryContainer : theme.colorScheme.onSurfaceVariant;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? activeBg : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, size: 22, color: fg),
                if (accentColor != null)
                  Positioned(
                    right: -4,
                    bottom: -2,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: accentColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
