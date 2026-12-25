import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import '../services/cloud_sync_service.dart';
import '../services/export_service.dart';
import '../services/local_storage_service.dart';
import '../services/sample_pdf_service.dart';

/// Central application state managing local-first books, annotations, reader settings,
/// and optional cloud synchronization.
class AppState extends ChangeNotifier {
  AppState({
    LocalStorageService? storage,
  }) : _storage = storage ?? LocalStorageService() {
    _syncCoordinator = CloudSyncCoordinator(
      storage: _storage,
      provider: LocalOnlySyncProvider(),
    );
  }

  static const _syncConfigKey = 'mudawwin_cloud_sync_config_v1';
  static const _surfaceModeKey = 'mudawwin_surface_mode_v1';
  static const _seededKey = 'mudawwin_seeded_sample_v1';

  final LocalStorageService _storage;
  final Uuid _uuid = const Uuid();
  late final CloudSyncCoordinator _syncCoordinator;

  List<BookRecord> _books = [];
  final Map<String, BookAnnotations> _annotationsCache = {};
  ReaderSurfaceMode _surfaceMode = ReaderSurfaceMode.light;
  CloudSyncConfig _syncConfig = const CloudSyncConfig();

  bool _isLoading = true;
  bool _isSyncing = false;
  String? _lastSyncMessage;
  bool? _lastSyncSuccess;
  int _pendingLocalChanges = 0;

  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;
  String? get lastSyncMessage => _lastSyncMessage;
  bool? get lastSyncSuccess => _lastSyncSuccess;
  int get pendingLocalChanges => _pendingLocalChanges;
  ReaderSurfaceMode get surfaceMode => _surfaceMode;
  CloudSyncConfig get syncConfig => _syncConfig;

  List<BookRecord> get books {
    final active = _books.where((b) => !b.deleted).toList();
    active.sort((a, b) => b.lastOpenedAt.compareTo(a.lastOpenedAt));
    return active;
  }

  int get totalAnnotationsAcrossLibrary {
    var total = 0;
    for (final book in books) {
      total += _annotationsCache[book.id]?.totalActiveCount ?? 0;
    }
    return total;
  }

  BookAnnotations annotationsFor(String bookId) {
    return _annotationsCache[bookId] ?? BookAnnotations.empty(bookId);
  }

  static const List<int> _coverPalette = [
    0xFF1F4E46,
    0xFF7A3E48,
    0xFF2B4C7E,
    0xFF9C5B2B,
    0xFF4A5D3B,
    0xFF5B446A,
  ];

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();

    final savedMode = prefs.getString(_surfaceModeKey);
    if (savedMode != null) {
      _surfaceMode = ReaderSurfaceMode.values.firstWhere(
        (m) => m.name == savedMode,
        orElse: () => ReaderSurfaceMode.light,
      );
    }

    final savedSync = prefs.getString(_syncConfigKey);
    if (savedSync != null && savedSync.isNotEmpty) {
      try {
        _syncConfig = CloudSyncConfig.fromJson(
          Map<String, dynamic>.from(jsonDecode(savedSync) as Map),
        );
      } catch (_) {
        _syncConfig = const CloudSyncConfig();
      }
    }
    _syncCoordinator.updateProvider(CloudSyncCoordinator.providerFromConfig(_syncConfig));

    await _reloadFromDisk();

    // Seed a crisp sample PDF on first launch so the user can test highlighting immediately.
    final alreadySeeded = prefs.getBool(_seededKey) ?? false;
    if (!alreadySeeded && books.isEmpty) {
      await _addSampleBook();
      await prefs.setBool(_seededKey, true);
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> _reloadFromDisk() async {
    _books = await _storage.loadBooks();
    _annotationsCache.clear();
    for (final b in _books) {
      _annotationsCache[b.id] = await _storage.loadAnnotations(b.id);
    }
  }

  Future<BookRecord?> _addSampleBook() async {
    try {
      final bytes = await SamplePdfService.generateWelcomePdf();
      final id = _uuid.v4();
      final file = await _storage.savePdfBytes(bookId: id, bytes: bytes);
      final now = DateTime.now().toUtc();
      final book = BookRecord(
        id: id,
        title: 'دليل القراءة والتظليل (كتاب تجريبي)',
        author: 'book now',
        fileName: 'mudawwin_welcome_guide.pdf',
        localPath: file.path,
        totalPages: 3,
        currentPage: 1,
        fileSizeBytes: bytes.length,
        coverColorValue: _coverPalette[0],
        addedAt: now,
        lastOpenedAt: now,
        updatedAt: now,
      );
      _books.add(book);
      _annotationsCache[id] = BookAnnotations.empty(id);
      await _storage.saveBooks(_books);
      await _storage.saveAnnotations(_annotationsCache[id]!);
      notifyListeners();
      return book;
    } catch (_) {
      return null;
    }
  }

  Future<BookRecord?> addSampleBookManually() => _addSampleBook();

  Future<void> setSurfaceMode(ReaderSurfaceMode mode) async {
    if (_surfaceMode == mode) return;
    _surfaceMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_surfaceModeKey, mode.name);
    notifyListeners();
  }

  /// Imports a PDF chosen from device storage into local managed storage.
  Future<BookRecord?> importPdfFromDevice() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      dialogTitle: 'اختر كتاب PDF',
    );
    if (files.isEmpty) return null;

    final picked = files.first;
    final sourcePath = picked.path;
    if (sourcePath == null || sourcePath.isEmpty) return null;

    final id = _uuid.v4();
    final copied = await _storage.importPdfFile(bookId: id, sourcePath: sourcePath);
    final stat = await copied.stat();
    final now = DateTime.now().toUtc();
    final baseName = p.basenameWithoutExtension(picked.name);

    final record = BookRecord(
      id: id,
      title: baseName.isEmpty ? 'كتاب جديد' : baseName.replaceAll('_', ' '),
      fileName: picked.name,
      localPath: copied.path,
      totalPages: 0,
      currentPage: 1,
      fileSizeBytes: stat.size,
      coverColorValue: _coverPalette[_books.length % _coverPalette.length],
      addedAt: now,
      lastOpenedAt: now,
      updatedAt: now,
    );

    _books.add(record);
    _annotationsCache[id] = BookAnnotations.empty(id);
    await _storage.saveBooks(_books);
    await _storage.saveAnnotations(_annotationsCache[id]!);
    _markPendingChange();
    notifyListeners();
    return record;
  }

  Future<void> updateBookProgress({
    required String bookId,
    required int currentPage,
    int? totalPages,
  }) async {
    final idx = _books.indexWhere((b) => b.id == bookId);
    if (idx == -1) return;
    final existing = _books[idx];
    final nextTotal = (totalPages != null && totalPages > 0) ? totalPages : existing.totalPages;
    final now = DateTime.now().toUtc();
    _books[idx] = existing.copyWith(
      currentPage: currentPage.clamp(1, nextTotal > 0 ? nextTotal : currentPage),
      totalPages: nextTotal,
      lastOpenedAt: now,
      updatedAt: now,
    );
    await _storage.saveBooks(_books);
    notifyListeners();
  }

  Future<void> renameBook(String bookId, String newTitle) async {
    final idx = _books.indexWhere((b) => b.id == bookId);
    if (idx == -1 || newTitle.trim().isEmpty) return;
    _books[idx] = _books[idx].copyWith(
      title: newTitle.trim(),
      updatedAt: DateTime.now().toUtc(),
    );
    await _storage.saveBooks(_books);
    _markPendingChange();
    notifyListeners();
  }

  Future<void> toggleFavorite(String bookId) async {
    final idx = _books.indexWhere((b) => b.id == bookId);
    if (idx == -1) return;
    _books[idx] = _books[idx].copyWith(
      isFavorite: !_books[idx].isFavorite,
      updatedAt: DateTime.now().toUtc(),
    );
    await _storage.saveBooks(_books);
    _markPendingChange();
    notifyListeners();
  }

  Future<void> deleteBook(String bookId) async {
    final idx = _books.indexWhere((b) => b.id == bookId);
    if (idx == -1) return;
    final book = _books[idx];
    await _storage.deletePdfFile(book.localPath);
    // Use tombstone so deletion also propagates cleanly during cloud sync.
    _books[idx] = book.copyWith(
      deleted: true,
      localPath: '',
      updatedAt: DateTime.now().toUtc(),
    );
    await _storage.saveBooks(_books);
    _markPendingChange();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Annotations CRUD (highlights, ink strokes, sticky notes, bookmarks)
  // ---------------------------------------------------------------------------

  Future<void> _saveAnnotations(BookAnnotations updated) async {
    _annotationsCache[updated.bookId] = updated;
    await _storage.saveAnnotations(updated);
    _markPendingChange();
    notifyListeners();
  }

  Future<HighlightAnnotation> addHighlight({
    required String bookId,
    required int pageNumber,
    required List<NormalizedRect> rects,
    required int colorValue,
    String textSnippet = '',
    String note = '',
    bool isAreaHighlight = false,
  }) async {
    final now = DateTime.now().toUtc();
    final item = HighlightAnnotation(
      id: _uuid.v4(),
      bookId: bookId,
      pageNumber: pageNumber,
      rects: rects,
      colorValue: colorValue,
      textSnippet: textSnippet,
      note: note,
      isAreaHighlight: isAreaHighlight,
      updatedAt: now,
    );
    final current = annotationsFor(bookId);
    await _saveAnnotations(
      current.copyWith(
        highlights: [...current.highlights, item],
        updatedAt: now,
      ),
    );
    return item;
  }

  Future<void> updateHighlight({
    required String bookId,
    required String highlightId,
    int? colorValue,
    String? note,
  }) async {
    final now = DateTime.now().toUtc();
    final current = annotationsFor(bookId);
    final list = current.highlights.map((h) {
      if (h.id != highlightId) return h;
      return h.copyWith(colorValue: colorValue, note: note, updatedAt: now);
    }).toList();
    await _saveAnnotations(current.copyWith(highlights: list, updatedAt: now));
  }

  Future<void> deleteHighlight(String bookId, String highlightId) async {
    final now = DateTime.now().toUtc();
    final current = annotationsFor(bookId);
    final list = current.highlights.map((h) {
      if (h.id != highlightId) return h;
      return h.copyWith(deleted: true, updatedAt: now);
    }).toList();
    await _saveAnnotations(current.copyWith(highlights: list, updatedAt: now));
  }

  Future<InkStroke> addInkStroke({
    required String bookId,
    required int pageNumber,
    required List<NormalizedPoint> points,
    required int colorValue,
    required double strokeWidthFraction,
    bool isHighlighterInk = false,
  }) async {
    final now = DateTime.now().toUtc();
    final stroke = InkStroke(
      id: _uuid.v4(),
      bookId: bookId,
      pageNumber: pageNumber,
      points: points,
      colorValue: colorValue,
      strokeWidthFraction: strokeWidthFraction,
      isHighlighterInk: isHighlighterInk,
      updatedAt: now,
    );
    final current = annotationsFor(bookId);
    await _saveAnnotations(
      current.copyWith(
        strokes: [...current.strokes, stroke],
        updatedAt: now,
      ),
    );
    return stroke;
  }

  Future<void> deleteInkStroke(String bookId, String strokeId) async {
    final now = DateTime.now().toUtc();
    final current = annotationsFor(bookId);
    final list = current.strokes.map((s) {
      if (s.id != strokeId) return s;
      return s.copyWith(deleted: true, updatedAt: now);
    }).toList();
    await _saveAnnotations(current.copyWith(strokes: list, updatedAt: now));
  }

  Future<void> restoreInkStroke(String bookId, String strokeId) async {
    final now = DateTime.now().toUtc();
    final current = annotationsFor(bookId);
    final list = current.strokes.map((s) {
      if (s.id != strokeId) return s;
      return s.copyWith(deleted: false, updatedAt: now);
    }).toList();
    await _saveAnnotations(current.copyWith(strokes: list, updatedAt: now));
  }

  Future<void> clearPageStrokes(String bookId, int pageNumber) async {
    final now = DateTime.now().toUtc();
    final current = annotationsFor(bookId);
    final list = current.strokes.map((s) {
      if (s.pageNumber != pageNumber || s.deleted) return s;
      return s.copyWith(deleted: true, updatedAt: now);
    }).toList();
    await _saveAnnotations(current.copyWith(strokes: list, updatedAt: now));
  }

  Future<StickyNote> addStickyNote({
    required String bookId,
    required int pageNumber,
    required NormalizedPoint position,
    required String content,
    required int colorValue,
  }) async {
    final now = DateTime.now().toUtc();
    final note = StickyNote(
      id: _uuid.v4(),
      bookId: bookId,
      pageNumber: pageNumber,
      position: position,
      content: content.trim(),
      colorValue: colorValue,
      updatedAt: now,
    );
    final current = annotationsFor(bookId);
    await _saveAnnotations(
      current.copyWith(
        notes: [...current.notes, note],
        updatedAt: now,
      ),
    );
    return note;
  }

  Future<void> updateStickyNote({
    required String bookId,
    required String noteId,
    required String content,
    int? colorValue,
  }) async {
    final now = DateTime.now().toUtc();
    final current = annotationsFor(bookId);
    final list = current.notes.map((n) {
      if (n.id != noteId) return n;
      return n.copyWith(content: content.trim(), colorValue: colorValue, updatedAt: now);
    }).toList();
    await _saveAnnotations(current.copyWith(notes: list, updatedAt: now));
  }

  Future<void> deleteStickyNote(String bookId, String noteId) async {
    final now = DateTime.now().toUtc();
    final current = annotationsFor(bookId);
    final list = current.notes.map((n) {
      if (n.id != noteId) return n;
      return n.copyWith(deleted: true, updatedAt: now);
    }).toList();
    await _saveAnnotations(current.copyWith(notes: list, updatedAt: now));
  }

  bool isPageBookmarked(String bookId, int pageNumber) {
    return annotationsFor(bookId)
        .activeBookmarks
        .any((b) => b.pageNumber == pageNumber);
  }

  Future<bool> toggleBookmark(String bookId, int pageNumber, {String label = ''}) async {
    final now = DateTime.now().toUtc();
    final current = annotationsFor(bookId);
    final existingIdx = current.bookmarks.indexWhere(
      (b) => b.pageNumber == pageNumber && !b.deleted,
    );

    if (existingIdx >= 0) {
      final list = current.bookmarks.asMap().entries.map((e) {
        if (e.key != existingIdx) return e.value;
        return e.value.copyWith(deleted: true, updatedAt: now);
      }).toList();
      await _saveAnnotations(current.copyWith(bookmarks: list, updatedAt: now));
      return false;
    }

    final item = BookmarkItem(
      id: _uuid.v4(),
      bookId: bookId,
      pageNumber: pageNumber,
      label: label.trim().isEmpty ? 'صفحة $pageNumber' : label.trim(),
      updatedAt: now,
    );
    await _saveAnnotations(
      current.copyWith(bookmarks: [...current.bookmarks, item], updatedAt: now),
    );
    return true;
  }

  // ---------------------------------------------------------------------------
  // Cloud Sync & Portable Backups
  // ---------------------------------------------------------------------------

  void _markPendingChange() {
    _pendingLocalChanges += 1;
    if (_syncConfig.isCloudEnabled && _syncConfig.autoSyncOnSave && !_isSyncing) {
      // Fire-and-forget non-blocking cloud sync after local write succeeds.
      syncWithCloud();
    }
  }

  Future<void> saveSyncConfig(CloudSyncConfig config) async {
    _syncConfig = config;
    _syncCoordinator.updateProvider(CloudSyncCoordinator.providerFromConfig(config));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_syncConfigKey, jsonEncode(config.toJson()));
    notifyListeners();
  }

  Future<SyncResult> testCloudConnection() async {
    final result = await _syncCoordinator.testConnection();
    _lastSyncMessage = result.message;
    _lastSyncSuccess = result.success;
    notifyListeners();
    return result;
  }

  Future<SyncResult> syncWithCloud() async {
    if (_isSyncing) {
      return const SyncResult(success: false, message: 'المزامنة جارية بالفعل...');
    }
    _isSyncing = true;
    notifyListeners();

    final result = await _syncCoordinator.syncNow();
    if (result.success) {
      await _reloadFromDisk();
      if (_syncConfig.isCloudEnabled && result.syncedAt != null) {
        _syncConfig = _syncConfig.copyWith(lastSyncedAt: result.syncedAt);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_syncConfigKey, jsonEncode(_syncConfig.toJson()));
      }
      _pendingLocalChanges = 0;
    }

    _lastSyncMessage = result.message;
    _lastSyncSuccess = result.success;
    _isSyncing = false;
    notifyListeners();
    return result;
  }

  Future<void> exportNotesMarkdown(String bookId) async {
    final book = _books.firstWhere((b) => b.id == bookId);
    await ExportService.shareMarkdownNotes(
      book: book,
      annotations: annotationsFor(bookId),
    );
  }

  Future<void> exportFullBackup() async {
    final bundle = await _storage.buildBundle();
    await ExportService.shareFullBackup(bundle);
  }

  Future<String> importBackupFromDevice() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
      dialogTitle: 'اختر ملف النسخة الاحتياطية',
    );
    if (files.isEmpty) return 'تم إلغاء الاستيراد.';
    final path = files.first.path;
    if (path == null || path.isEmpty) return 'تعذّر قراءة الملف المحدد.';

    final raw = await File(path).readAsString();
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final bundle = SyncBundle.fromJson(decoded);
    await _storage.mergeBundle(bundle);
    await _reloadFromDisk();
    notifyListeners();
    return 'تمت استعادة ودمج ${bundle.books.length} كتاب وجميع الملاحظات بنجاح.';
  }
}
