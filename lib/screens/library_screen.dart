import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import 'reader_screen.dart';
import 'sync_settings_screen.dart';

enum _LibraryFilter { all, reading, favorites }

/// Home library screen showcasing local books, reading progress, annotations count,
/// search/filter controls, and quick access to optional cloud sync settings.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final TextEditingController _searchController = TextEditingController();
  _LibraryFilter _filter = _LibraryFilter.all;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    widget.appState.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.appState.removeListener(_onChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  String _formatSize(int bytes) {
    if (bytes <= 0) return '—';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} ك.ب';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} م.ب';
  }

  Future<void> _importBook() async {
    setState(() => _importing = true);
    try {
      final book = await widget.appState.importPdfFromDevice();
      if (!mounted) return;
      if (book != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تمت إضافة «${book.title}» إلى مكتبتك المحلية')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذّر استيراد الملف: $e')),
      );
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _renameDialog(BookRecord book) async {
    final controller = TextEditingController(text: book.title);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إعادة تسمية الكتاب'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'عنوان الكتاب'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (newName != null && newName.isNotEmpty) {
      await widget.appState.renameBook(book.id, newName);
    }
  }

  Future<void> _confirmDelete(BookRecord book) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الكتاب'),
        content: Text('هل تريد حذف «${book.title}» من المكتبة؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.appState.deleteBook(book.id);
    }
  }

  void _openReader(BookRecord book) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReaderScreen(appState: widget.appState, book: book),
      ),
    );
  }

  void _openSyncSettings() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SyncSettingsScreen(appState: widget.appState),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _searchController.text.trim().toLowerCase();
    final filteredBooks = widget.appState.books.where((book) {
      final matchesQuery = query.isEmpty ||
          book.title.toLowerCase().contains(query) ||
          book.author.toLowerCase().contains(query);
      if (!matchesQuery) return false;
      switch (_filter) {
        case _LibraryFilter.all:
          return true;
        case _LibraryFilter.favorites:
          return book.isFavorite;
        case _LibraryFilter.reading:
          return book.progress > 0 && book.progress < 1.0;
      }
    }).toList();

    final cloudEnabled = widget.appState.syncConfig.isCloudEnabled;

    return Scaffold(
      appBar: AppBar(
        title: const Text('book now'),
        actions: [
          IconButton(
            tooltip: 'إعدادات الحفظ والمزامنة السحابية',
            onPressed: _openSyncSettings,
            icon: Icon(
              cloudEnabled ? Icons.cloud_done_rounded : Icons.cloud_outlined,
              color: cloudEnabled ? theme.colorScheme.primary : null,
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _importing ? null : _importBook,
        icon: _importing
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              )
            : const Icon(Icons.add_rounded),
        label: const Text('إضافة كتاب PDF'),
      ),
      body: widget.appState.isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () async {
                if (cloudEnabled) {
                  final res = await widget.appState.syncWithCloud();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(res.message)));
                }
              },
              child: CustomScrollView(
                slivers: [
                  // Header stats & storage mode banner
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: _openSyncSettings,
                        child: Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                theme.colorScheme.primary,
                                Color.lerp(theme.colorScheme.primary, Colors.black, 0.22)!,
                              ],
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'مكتبتك الشخصية',
                                      style: theme.textTheme.titleMedium?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      '${widget.appState.books.length} كتاب  •  '
                                      '${widget.appState.totalAnnotationsAcrossLibrary} تظليل وملاحظة',
                                      style: theme.textTheme.bodyMedium?.copyWith(
                                        color: Colors.white.withValues(alpha: 0.9),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            cloudEnabled
                                                ? Icons.cloud_sync_rounded
                                                : Icons.smartphone_rounded,
                                            size: 14,
                                            color: Colors.white,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            cloudEnabled
                                                ? 'محلي + مزامنة سحابية مفعّلة'
                                                : 'حفظ محلي على الجهاز • السحابة متاحة',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Icon(
                                  Icons.auto_stories_rounded,
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Search & filter chips
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: Column(
                        children: [
                          TextField(
                            controller: _searchController,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              hintText: 'ابحث في مكتبتك...',
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffixIcon: query.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.close_rounded),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() {});
                                      },
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              ChoiceChip(
                                label: const Text('الكل'),
                                selected: _filter == _LibraryFilter.all,
                                onSelected: (_) =>
                                    setState(() => _filter = _LibraryFilter.all),
                              ),
                              const SizedBox(width: 8),
                              ChoiceChip(
                                label: const Text('قيد القراءة'),
                                selected: _filter == _LibraryFilter.reading,
                                onSelected: (_) =>
                                    setState(() => _filter = _LibraryFilter.reading),
                              ),
                              const SizedBox(width: 8),
                              ChoiceChip(
                                label: const Text('المفضلة'),
                                selected: _filter == _LibraryFilter.favorites,
                                onSelected: (_) =>
                                    setState(() => _filter = _LibraryFilter.favorites),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Books list or empty state
                  if (filteredBooks.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.menu_book_outlined,
                                size: 60,
                                color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.45),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                query.isEmpty
                                    ? 'مكتبتك فارغة حالياً'
                                    : 'لا توجد كتب مطابقة للبحث',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'أضف ملف PDF من جهازك لتبدأ القراءة والتلوين وكتابة الملاحظات.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              if (query.isEmpty) ...[
                                const SizedBox(height: 16),
                                OutlinedButton.icon(
                                  onPressed: widget.appState.addSampleBookManually,
                                  icon: const Icon(Icons.auto_stories_outlined),
                                  label: const Text('إضافة كتاب تجريبي'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                      sliver: SliverList.separated(
                        itemCount: filteredBooks.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final book = filteredBooks[index];
                          final ann = widget.appState.annotationsFor(book.id);
                          return _BookCard(
                            book: book,
                            annotationsCount: ann.totalActiveCount,
                            sizeLabel: _formatSize(book.fileSizeBytes),
                            onOpen: () => _openReader(book),
                            onToggleFavorite: () => widget.appState.toggleFavorite(book.id),
                            onRename: () => _renameDialog(book),
                            onExportNotes: () =>
                                widget.appState.exportNotesMarkdown(book.id),
                            onDelete: () => _confirmDelete(book),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _BookCard extends StatelessWidget {
  const _BookCard({
    required this.book,
    required this.annotationsCount,
    required this.sizeLabel,
    required this.onOpen,
    required this.onToggleFavorite,
    required this.onRename,
    required this.onExportNotes,
    required this.onDelete,
  });

  final BookRecord book;
  final int annotationsCount;
  final String sizeLabel;
  final VoidCallback onOpen;
  final VoidCallback onToggleFavorite;
  final VoidCallback onRename;
  final VoidCallback onExportNotes;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final coverColor = Color(book.coverColorValue);
    final pct = (book.progress * 100).round();

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              // Stylized physical book cover badge
              Container(
                width: 60,
                height: 84,
                decoration: BoxDecoration(
                  color: coverColor,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: coverColor.withValues(alpha: 0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    Positioned(
                      right: 6,
                      top: 0,
                      bottom: 0,
                      child: Container(
                        width: 2,
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                    ),
                    const Center(
                      child: Icon(
                        Icons.picture_as_pdf_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      book.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          book.totalPages > 0
                              ? 'صفحة ${book.currentPage} من ${book.totalPages}'
                              : 'جاهز للقراءة',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        if (annotationsCount > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFE066).withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '$annotationsCount ملاحظة/تظليل',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                        Text(
                          sizeLabel,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: book.progress,
                              minHeight: 6,
                              backgroundColor:
                                  theme.colorScheme.surfaceContainerHighest,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$pct%',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: book.isFavorite ? 'إزالة من المفضلة' : 'إضافة للمفضلة',
                    onPressed: onToggleFavorite,
                    icon: Icon(
                      book.isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      color: book.isFavorite ? const Color(0xFFC92A2A) : null,
                      size: 21,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert_rounded, size: 20),
                    onSelected: (value) {
                      switch (value) {
                        case 'rename':
                          onRename();
                          break;
                        case 'export':
                          onExportNotes();
                          break;
                        case 'delete':
                          onDelete();
                          break;
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'rename',
                        child: ListTile(
                          leading: Icon(Icons.edit_outlined),
                          title: Text('إعادة تسمية'),
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'export',
                        child: ListTile(
                          leading: Icon(Icons.ios_share_rounded),
                          title: Text('تصدير الملاحظات (Markdown)'),
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: ListTile(
                          leading: Icon(
                            Icons.delete_outline,
                            color: theme.colorScheme.error,
                          ),
                          title: Text(
                            'حذف',
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
