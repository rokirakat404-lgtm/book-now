import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';

/// Bottom sheet displaying all highlights, sticky notes, and bookmarks across the book.
class AnnotationsSheet extends StatefulWidget {
  const AnnotationsSheet({
    super.key,
    required this.bookTitle,
    required this.annotations,
    required this.onJumpToPage,
    required this.onEditHighlight,
    required this.onDeleteHighlight,
    required this.onEditNote,
    required this.onDeleteNote,
    required this.onDeleteBookmark,
    required this.onExportMarkdown,
  });

  final String bookTitle;
  final BookAnnotations annotations;
  final ValueChanged<int> onJumpToPage;
  final ValueChanged<HighlightAnnotation> onEditHighlight;
  final ValueChanged<HighlightAnnotation> onDeleteHighlight;
  final ValueChanged<StickyNote> onEditNote;
  final ValueChanged<StickyNote> onDeleteNote;
  final ValueChanged<BookmarkItem> onDeleteBookmark;
  final VoidCallback onExportMarkdown;

  @override
  State<AnnotationsSheet> createState() => _AnnotationsSheetState();
}

class _AnnotationsSheetState extends State<AnnotationsSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  int? _selectedColorFilter;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final highlights = widget.annotations.activeHighlights
        .where((h) => _selectedColorFilter == null || h.colorValue == _selectedColorFilter)
        .toList()
      ..sort((a, b) => a.pageNumber.compareTo(b.pageNumber));
    final notes = widget.annotations.activeNotes
      ..sort((a, b) => a.pageNumber.compareTo(b.pageNumber));
    final bookmarks = widget.annotations.activeBookmarks
      ..sort((a, b) => a.pageNumber.compareTo(b.pageNumber));

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.4,
      maxChildSize: 0.94,
      builder: (context, scrollController) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'تظليلاتي وملاحظاتي',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        widget.bookTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: widget.annotations.totalActiveCount == 0
                      ? null
                      : () {
                          Navigator.pop(context);
                          widget.onExportMarkdown();
                        },
                  icon: const Icon(Icons.ios_share_rounded, size: 18),
                  label: const Text('تصدير'),
                ),
              ],
            ),
          ),
          TabBar(
            controller: _tabController,
            tabs: [
              Tab(text: 'التظليلات (${widget.annotations.activeHighlights.length})'),
              Tab(text: 'الملاحظات (${notes.length})'),
              Tab(text: 'العلامات (${bookmarks.length})'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // Highlights tab
                Column(
                  children: [
                    if (widget.annotations.activeHighlights.isNotEmpty)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        child: Row(
                          children: [
                            FilterChip(
                              label: const Text('الكل'),
                              selected: _selectedColorFilter == null,
                              onSelected: (_) => setState(() => _selectedColorFilter = null),
                            ),
                            const SizedBox(width: 8),
                            ...HighlightPalette.all.map((color) {
                              final selected = _selectedColorFilter == color;
                              return Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: FilterChip(
                                  avatar: CircleAvatar(
                                    backgroundColor: Color(color),
                                    radius: 8,
                                  ),
                                  label: Text(HighlightPalette.labelFor(color)),
                                  selected: selected,
                                  onSelected: (_) => setState(
                                    () => _selectedColorFilter = selected ? null : color,
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    Expanded(
                      child: highlights.isEmpty
                          ? const _EmptyState(
                              icon: Icons.highlight_rounded,
                              message: 'لا توجد تظليلات بعد.\nحدّد نصاً في الصفحة أو استخدم أداة التلوين.',
                            )
                          : ListView.separated(
                              controller: scrollController,
                              padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                              itemCount: highlights.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final h = highlights[index];
                                return InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () {
                                    Navigator.pop(context);
                                    widget.onJumpToPage(h.pageNumber);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.surface,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border(
                                        right: BorderSide(
                                          color: Color(h.colorValue),
                                          width: 5,
                                        ),
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.04),
                                          blurRadius: 6,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Color(h.colorValue).withValues(alpha: 0.35),
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                'صفحة ${h.pageNumber}',
                                                style: theme.textTheme.labelSmall?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              HighlightPalette.labelFor(h.colorValue),
                                              style: theme.textTheme.labelSmall,
                                            ),
                                            const Spacer(),
                                            IconButton(
                                              icon: const Icon(Icons.edit_outlined, size: 18),
                                              visualDensity: VisualDensity.compact,
                                              onPressed: () {
                                                Navigator.pop(context);
                                                widget.onEditHighlight(h);
                                              },
                                            ),
                                            IconButton(
                                              icon: Icon(
                                                Icons.delete_outline,
                                                size: 18,
                                                color: theme.colorScheme.error,
                                              ),
                                              visualDensity: VisualDensity.compact,
                                              onPressed: () {
                                                widget.onDeleteHighlight(h);
                                                setState(() {});
                                              },
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          h.textSnippet.trim().isNotEmpty
                                              ? h.textSnippet.trim()
                                              : 'تظليل منطقة من الصفحة',
                                          style: theme.textTheme.bodyMedium?.copyWith(
                                            height: 1.45,
                                            fontStyle: h.textSnippet.trim().isEmpty
                                                ? FontStyle.italic
                                                : null,
                                          ),
                                        ),
                                        if (h.note.trim().isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          Container(
                                            width: double.infinity,
                                            padding: const EdgeInsets.all(8),
                                            decoration: BoxDecoration(
                                              color: theme.colorScheme.surfaceContainerHighest
                                                  .withValues(alpha: 0.5),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              'ملاحظة: ${h.note.trim()}',
                                              style: theme.textTheme.bodySmall,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),

                // Sticky notes tab
                notes.isEmpty
                    ? const _EmptyState(
                        icon: Icons.sticky_note_2_outlined,
                        message: 'لا توجد ملاحظات لاصقة بعد.\nاختر أداة الملاحظة واضغط في أي مكان بالصفحة.',
                      )
                    : ListView.separated(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                        itemCount: notes.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final n = notes[index];
                          return ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(color: theme.dividerColor.withValues(alpha: 0.2)),
                            ),
                            tileColor: Color(n.colorValue).withValues(alpha: 0.22),
                            leading: CircleAvatar(
                              backgroundColor: Color(n.colorValue),
                              child: Text(
                                '${n.pageNumber}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                            title: Text(n.content, style: const TextStyle(height: 1.4)),
                            subtitle: Text('صفحة ${n.pageNumber}'),
                            onTap: () {
                              Navigator.pop(context);
                              widget.onJumpToPage(n.pageNumber);
                            },
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.edit_outlined, size: 18),
                                  onPressed: () {
                                    Navigator.pop(context);
                                    widget.onEditNote(n);
                                  },
                                ),
                                IconButton(
                                  icon: Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                    color: theme.colorScheme.error,
                                  ),
                                  onPressed: () {
                                    widget.onDeleteNote(n);
                                    setState(() {});
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),

                // Bookmarks tab
                bookmarks.isEmpty
                    ? const _EmptyState(
                        icon: Icons.bookmark_border_rounded,
                        message: 'لا توجد علامات مرجعية بعد.\nاضغط على أيقونة العلامة في أعلى القارئ لحفظ الصفحة.',
                      )
                    : ListView.separated(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                        itemCount: bookmarks.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final b = bookmarks[index];
                          return ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(color: theme.dividerColor.withValues(alpha: 0.2)),
                            ),
                            leading: Icon(Icons.bookmark_rounded, color: theme.colorScheme.primary),
                            title: Text(b.label.isEmpty ? 'صفحة ${b.pageNumber}' : b.label),
                            subtitle: Text('الانتقال إلى الصفحة ${b.pageNumber}'),
                            onTap: () {
                              Navigator.pop(context);
                              widget.onJumpToPage(b.pageNumber);
                            },
                            trailing: IconButton(
                              icon: Icon(Icons.delete_outline, color: theme.colorScheme.error),
                              onPressed: () {
                                widget.onDeleteBookmark(b);
                                setState(() {});
                              },
                            ),
                          );
                        },
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5)),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
