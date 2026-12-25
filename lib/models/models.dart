import 'dart:ui';

/// Normalized rectangle in page-relative coordinates `[0..1]`, top-left origin.
/// Keeping coordinates normalized ensures highlights align identically across zoom levels and screens.
class NormalizedRect {
  const NormalizedRect({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final double left;
  final double top;
  final double right;
  final double bottom;

  Rect toPageRect(Size pageSize) {
    return Rect.fromLTRB(
      left * pageSize.width,
      top * pageSize.height,
      right * pageSize.width,
      bottom * pageSize.height,
    );
  }

  static NormalizedRect fromPoints(Offset a, Offset b, Size pageSize) {
    final l = (a.dx < b.dx ? a.dx : b.dx).clamp(0.0, pageSize.width) / pageSize.width;
    final r = (a.dx > b.dx ? a.dx : b.dx).clamp(0.0, pageSize.width) / pageSize.width;
    final t = (a.dy < b.dy ? a.dy : b.dy).clamp(0.0, pageSize.height) / pageSize.height;
    final bt = (a.dy > b.dy ? a.dy : b.dy).clamp(0.0, pageSize.height) / pageSize.height;
    return NormalizedRect(left: l, top: t, right: r, bottom: bt);
  }

  double get width => (right - left).abs();
  double get height => (bottom - top).abs();

  Map<String, dynamic> toJson() => {
        'l': double.parse(left.toStringAsFixed(5)),
        't': double.parse(top.toStringAsFixed(5)),
        'r': double.parse(right.toStringAsFixed(5)),
        'b': double.parse(bottom.toStringAsFixed(5)),
      };

  factory NormalizedRect.fromJson(Map<String, dynamic> json) {
    return NormalizedRect(
      left: (json['l'] as num).toDouble(),
      top: (json['t'] as num).toDouble(),
      right: (json['r'] as num).toDouble(),
      bottom: (json['b'] as num).toDouble(),
    );
  }
}

/// Normalized 2D point in page-relative coordinates `[0..1]`, top-left origin.
class NormalizedPoint {
  const NormalizedPoint(this.x, this.y);

  final double x;
  final double y;

  Offset toOffset(Size pageSize) => Offset(x * pageSize.width, y * pageSize.height);

  Map<String, dynamic> toJson() => {
        'x': double.parse(x.toStringAsFixed(5)),
        'y': double.parse(y.toStringAsFixed(5)),
      };

  factory NormalizedPoint.fromJson(Map<String, dynamic> json) {
    return NormalizedPoint(
      (json['x'] as num).toDouble(),
      (json['y'] as num).toDouble(),
    );
  }
}

/// Represents a highlighted text selection or free-form highlight band on a PDF page.
class HighlightAnnotation {
  const HighlightAnnotation({
    required this.id,
    required this.bookId,
    required this.pageNumber,
    required this.rects,
    required this.colorValue,
    required this.updatedAt,
    this.textSnippet = '',
    this.note = '',
    this.isAreaHighlight = false,
    this.deleted = false,
  });

  final String id;
  final String bookId;
  final int pageNumber;
  final List<NormalizedRect> rects;
  final int colorValue;
  final String textSnippet;
  final String note;
  final bool isAreaHighlight;
  final DateTime updatedAt;
  final bool deleted;

  HighlightAnnotation copyWith({
    int? colorValue,
    String? textSnippet,
    String? note,
    DateTime? updatedAt,
    bool? deleted,
  }) {
    return HighlightAnnotation(
      id: id,
      bookId: bookId,
      pageNumber: pageNumber,
      rects: rects,
      colorValue: colorValue ?? this.colorValue,
      textSnippet: textSnippet ?? this.textSnippet,
      note: note ?? this.note,
      isAreaHighlight: isAreaHighlight,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'bookId': bookId,
        'pageNumber': pageNumber,
        'rects': rects.map((r) => r.toJson()).toList(),
        'colorValue': colorValue,
        'textSnippet': textSnippet,
        'note': note,
        'isAreaHighlight': isAreaHighlight,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'deleted': deleted,
      };

  factory HighlightAnnotation.fromJson(Map<String, dynamic> json) {
    return HighlightAnnotation(
      id: json['id'] as String,
      bookId: json['bookId'] as String,
      pageNumber: json['pageNumber'] as int,
      rects: (json['rects'] as List<dynamic>)
          .map((e) => NormalizedRect.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      colorValue: json['colorValue'] as int,
      textSnippet: (json['textSnippet'] as String?) ?? '',
      note: (json['note'] as String?) ?? '',
      isAreaHighlight: (json['isAreaHighlight'] as bool?) ?? false,
      updatedAt: DateTime.parse(json['updatedAt'] as String).toUtc(),
      deleted: (json['deleted'] as bool?) ?? false,
    );
  }
}

/// Freehand ink stroke drawn directly on top of a PDF page.
class InkStroke {
  const InkStroke({
    required this.id,
    required this.bookId,
    required this.pageNumber,
    required this.points,
    required this.colorValue,
    required this.strokeWidthFraction,
    required this.updatedAt,
    this.isHighlighterInk = false,
    this.deleted = false,
  });

  final String id;
  final String bookId;
  final int pageNumber;
  final List<NormalizedPoint> points;
  final int colorValue;
  /// Stroke width expressed as a fraction of the page width for zoom invariance.
  final double strokeWidthFraction;
  final bool isHighlighterInk;
  final DateTime updatedAt;
  final bool deleted;

  InkStroke copyWith({
    DateTime? updatedAt,
    bool? deleted,
  }) {
    return InkStroke(
      id: id,
      bookId: bookId,
      pageNumber: pageNumber,
      points: points,
      colorValue: colorValue,
      strokeWidthFraction: strokeWidthFraction,
      isHighlighterInk: isHighlighterInk,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'bookId': bookId,
        'pageNumber': pageNumber,
        'points': points.map((p) => p.toJson()).toList(),
        'colorValue': colorValue,
        'strokeWidthFraction': strokeWidthFraction,
        'isHighlighterInk': isHighlighterInk,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'deleted': deleted,
      };

  factory InkStroke.fromJson(Map<String, dynamic> json) {
    return InkStroke(
      id: json['id'] as String,
      bookId: json['bookId'] as String,
      pageNumber: json['pageNumber'] as int,
      points: (json['points'] as List<dynamic>)
          .map((e) => NormalizedPoint.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      colorValue: json['colorValue'] as int,
      strokeWidthFraction: (json['strokeWidthFraction'] as num).toDouble(),
      isHighlighterInk: (json['isHighlighterInk'] as bool?) ?? false,
      updatedAt: DateTime.parse(json['updatedAt'] as String).toUtc(),
      deleted: (json['deleted'] as bool?) ?? false,
    );
  }
}

/// A sticky text note pinned to a specific position on a PDF page.
class StickyNote {
  const StickyNote({
    required this.id,
    required this.bookId,
    required this.pageNumber,
    required this.position,
    required this.content,
    required this.colorValue,
    required this.updatedAt,
    this.deleted = false,
  });

  final String id;
  final String bookId;
  final int pageNumber;
  final NormalizedPoint position;
  final String content;
  final int colorValue;
  final DateTime updatedAt;
  final bool deleted;

  StickyNote copyWith({
    String? content,
    int? colorValue,
    DateTime? updatedAt,
    bool? deleted,
  }) {
    return StickyNote(
      id: id,
      bookId: bookId,
      pageNumber: pageNumber,
      position: position,
      content: content ?? this.content,
      colorValue: colorValue ?? this.colorValue,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'bookId': bookId,
        'pageNumber': pageNumber,
        'position': position.toJson(),
        'content': content,
        'colorValue': colorValue,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'deleted': deleted,
      };

  factory StickyNote.fromJson(Map<String, dynamic> json) {
    return StickyNote(
      id: json['id'] as String,
      bookId: json['bookId'] as String,
      pageNumber: json['pageNumber'] as int,
      position: NormalizedPoint.fromJson(Map<String, dynamic>.from(json['position'] as Map)),
      content: json['content'] as String,
      colorValue: json['colorValue'] as int,
      updatedAt: DateTime.parse(json['updatedAt'] as String).toUtc(),
      deleted: (json['deleted'] as bool?) ?? false,
    );
  }
}

/// A saved bookmark pointing to a specific page inside a book.
class BookmarkItem {
  const BookmarkItem({
    required this.id,
    required this.bookId,
    required this.pageNumber,
    required this.updatedAt,
    this.label = '',
    this.deleted = false,
  });

  final String id;
  final String bookId;
  final int pageNumber;
  final String label;
  final DateTime updatedAt;
  final bool deleted;

  BookmarkItem copyWith({
    String? label,
    DateTime? updatedAt,
    bool? deleted,
  }) {
    return BookmarkItem(
      id: id,
      bookId: bookId,
      pageNumber: pageNumber,
      label: label ?? this.label,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'bookId': bookId,
        'pageNumber': pageNumber,
        'label': label,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'deleted': deleted,
      };

  factory BookmarkItem.fromJson(Map<String, dynamic> json) {
    return BookmarkItem(
      id: json['id'] as String,
      bookId: json['bookId'] as String,
      pageNumber: json['pageNumber'] as int,
      label: (json['label'] as String?) ?? '',
      updatedAt: DateTime.parse(json['updatedAt'] as String).toUtc(),
      deleted: (json['deleted'] as bool?) ?? false,
    );
  }
}

/// Complete annotation container stored locally per book and synced to cloud.
class BookAnnotations {
  const BookAnnotations({
    required this.bookId,
    required this.highlights,
    required this.strokes,
    required this.notes,
    required this.bookmarks,
    required this.updatedAt,
  });

  final String bookId;
  final List<HighlightAnnotation> highlights;
  final List<InkStroke> strokes;
  final List<StickyNote> notes;
  final List<BookmarkItem> bookmarks;
  final DateTime updatedAt;

  factory BookAnnotations.empty(String bookId) => BookAnnotations(
        bookId: bookId,
        highlights: const [],
        strokes: const [],
        notes: const [],
        bookmarks: const [],
        updatedAt: DateTime.now().toUtc(),
      );

  List<HighlightAnnotation> get activeHighlights =>
      highlights.where((h) => !h.deleted).toList();
  List<InkStroke> get activeStrokes => strokes.where((s) => !s.deleted).toList();
  List<StickyNote> get activeNotes => notes.where((n) => !n.deleted).toList();
  List<BookmarkItem> get activeBookmarks => bookmarks.where((b) => !b.deleted).toList();

  int get totalActiveCount =>
      activeHighlights.length + activeNotes.length + activeBookmarks.length;

  BookAnnotations copyWith({
    List<HighlightAnnotation>? highlights,
    List<InkStroke>? strokes,
    List<StickyNote>? notes,
    List<BookmarkItem>? bookmarks,
    DateTime? updatedAt,
  }) {
    return BookAnnotations(
      bookId: bookId,
      highlights: highlights ?? this.highlights,
      strokes: strokes ?? this.strokes,
      notes: notes ?? this.notes,
      bookmarks: bookmarks ?? this.bookmarks,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Last-write-wins merge for conflict-free local/cloud synchronization.
  static BookAnnotations merge(BookAnnotations local, BookAnnotations remote) {
    final highlights = _mergeById<HighlightAnnotation>(
      local.highlights,
      remote.highlights,
      (e) => e.id,
      (e) => e.updatedAt,
    );
    final strokes = _mergeById<InkStroke>(
      local.strokes,
      remote.strokes,
      (e) => e.id,
      (e) => e.updatedAt,
    );
    final notes = _mergeById<StickyNote>(
      local.notes,
      remote.notes,
      (e) => e.id,
      (e) => e.updatedAt,
    );
    final bookmarks = _mergeById<BookmarkItem>(
      local.bookmarks,
      remote.bookmarks,
      (e) => e.id,
      (e) => e.updatedAt,
    );

    final latest = local.updatedAt.isAfter(remote.updatedAt)
        ? local.updatedAt
        : remote.updatedAt;

    return BookAnnotations(
      bookId: local.bookId,
      highlights: highlights,
      strokes: strokes,
      notes: notes,
      bookmarks: bookmarks,
      updatedAt: latest,
    );
  }

  static List<T> _mergeById<T>(
    List<T> a,
    List<T> b,
    String Function(T) getId,
    DateTime Function(T) getUpdatedAt,
  ) {
    final map = <String, T>{};
    for (final item in a) {
      map[getId(item)] = item;
    }
    for (final item in b) {
      final id = getId(item);
      final existing = map[id];
      if (existing == null || getUpdatedAt(item).isAfter(getUpdatedAt(existing))) {
        map[id] = item;
      }
    }
    return map.values.toList();
  }

  Map<String, dynamic> toJson() => {
        'bookId': bookId,
        'highlights': highlights.map((h) => h.toJson()).toList(),
        'strokes': strokes.map((s) => s.toJson()).toList(),
        'notes': notes.map((n) => n.toJson()).toList(),
        'bookmarks': bookmarks.map((b) => b.toJson()).toList(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory BookAnnotations.fromJson(Map<String, dynamic> json) {
    return BookAnnotations(
      bookId: json['bookId'] as String,
      highlights: (json['highlights'] as List<dynamic>? ?? [])
          .map((e) => HighlightAnnotation.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      strokes: (json['strokes'] as List<dynamic>? ?? [])
          .map((e) => InkStroke.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      notes: (json['notes'] as List<dynamic>? ?? [])
          .map((e) => StickyNote.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      bookmarks: (json['bookmarks'] as List<dynamic>? ?? [])
          .map((e) => BookmarkItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      updatedAt: DateTime.parse(json['updatedAt'] as String).toUtc(),
    );
  }
}

/// Library metadata for an imported PDF book stored on the device.
class BookRecord {
  const BookRecord({
    required this.id,
    required this.title,
    required this.fileName,
    required this.localPath,
    required this.totalPages,
    required this.currentPage,
    required this.fileSizeBytes,
    required this.coverColorValue,
    required this.addedAt,
    required this.lastOpenedAt,
    required this.updatedAt,
    this.author = '',
    this.isFavorite = false,
    this.deleted = false,
  });

  final String id;
  final String title;
  final String author;
  final String fileName;
  final String localPath;
  final int totalPages;
  final int currentPage;
  final int fileSizeBytes;
  final int coverColorValue;
  final bool isFavorite;
  final DateTime addedAt;
  final DateTime lastOpenedAt;
  final DateTime updatedAt;
  final bool deleted;

  double get progress {
    if (totalPages <= 0) return 0;
    return (currentPage / totalPages).clamp(0.0, 1.0);
  }

  BookRecord copyWith({
    String? title,
    String? author,
    String? localPath,
    int? totalPages,
    int? currentPage,
    bool? isFavorite,
    DateTime? lastOpenedAt,
    DateTime? updatedAt,
    bool? deleted,
  }) {
    return BookRecord(
      id: id,
      title: title ?? this.title,
      author: author ?? this.author,
      fileName: fileName,
      localPath: localPath ?? this.localPath,
      totalPages: totalPages ?? this.totalPages,
      currentPage: currentPage ?? this.currentPage,
      fileSizeBytes: fileSizeBytes,
      coverColorValue: coverColorValue,
      isFavorite: isFavorite ?? this.isFavorite,
      addedAt: addedAt,
      lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'author': author,
        'fileName': fileName,
        'localPath': localPath,
        'totalPages': totalPages,
        'currentPage': currentPage,
        'fileSizeBytes': fileSizeBytes,
        'coverColorValue': coverColorValue,
        'isFavorite': isFavorite,
        'addedAt': addedAt.toUtc().toIso8601String(),
        'lastOpenedAt': lastOpenedAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'deleted': deleted,
      };

  factory BookRecord.fromJson(Map<String, dynamic> json) {
    return BookRecord(
      id: json['id'] as String,
      title: json['title'] as String,
      author: (json['author'] as String?) ?? '',
      fileName: json['fileName'] as String,
      localPath: (json['localPath'] as String?) ?? '',
      totalPages: (json['totalPages'] as int?) ?? 0,
      currentPage: (json['currentPage'] as int?) ?? 1,
      fileSizeBytes: (json['fileSizeBytes'] as int?) ?? 0,
      coverColorValue: (json['coverColorValue'] as int?) ?? 0xFF1F4E46,
      isFavorite: (json['isFavorite'] as bool?) ?? false,
      addedAt: DateTime.parse(json['addedAt'] as String).toUtc(),
      lastOpenedAt: DateTime.parse(json['lastOpenedAt'] as String).toUtc(),
      updatedAt: DateTime.parse(json['updatedAt'] as String).toUtc(),
      deleted: (json['deleted'] as bool?) ?? false,
    );
  }
}

/// Complete portable backup / cloud sync payload.
class SyncBundle {
  const SyncBundle({
    required this.schemaVersion,
    required this.exportedAt,
    required this.books,
    required this.annotationsByBook,
  });

  final int schemaVersion;
  final DateTime exportedAt;
  final List<BookRecord> books;
  final Map<String, BookAnnotations> annotationsByBook;

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'exportedAt': exportedAt.toUtc().toIso8601String(),
        'books': books.map((b) => b.toJson()).toList(),
        'annotationsByBook': annotationsByBook.map(
          (key, value) => MapEntry(key, value.toJson()),
        ),
      };

  factory SyncBundle.fromJson(Map<String, dynamic> json) {
    final rawMap = json['annotationsByBook'] as Map<String, dynamic>? ?? {};
    return SyncBundle(
      schemaVersion: (json['schemaVersion'] as int?) ?? 1,
      exportedAt: DateTime.parse(json['exportedAt'] as String).toUtc(),
      books: (json['books'] as List<dynamic>? ?? [])
          .map((e) => BookRecord.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      annotationsByBook: rawMap.map(
        (key, value) => MapEntry(
          key,
          BookAnnotations.fromJson(Map<String, dynamic>.from(value as Map)),
        ),
      ),
    );
  }
}

/// Available cloud sync backends.
enum CloudBackendType { localOnly, restApi }

/// Persisted settings for optional cloud synchronization.
class CloudSyncConfig {
  const CloudSyncConfig({
    this.backend = CloudBackendType.localOnly,
    this.endpointUrl = '',
    this.authToken = '',
    this.autoSyncOnSave = false,
    this.lastSyncedAt,
  });

  final CloudBackendType backend;
  final String endpointUrl;
  final String authToken;
  final bool autoSyncOnSave;
  final DateTime? lastSyncedAt;

  bool get isCloudEnabled =>
      backend == CloudBackendType.restApi && endpointUrl.trim().isNotEmpty;

  CloudSyncConfig copyWith({
    CloudBackendType? backend,
    String? endpointUrl,
    String? authToken,
    bool? autoSyncOnSave,
    DateTime? lastSyncedAt,
    bool clearLastSyncedAt = false,
  }) {
    return CloudSyncConfig(
      backend: backend ?? this.backend,
      endpointUrl: endpointUrl ?? this.endpointUrl,
      authToken: authToken ?? this.authToken,
      autoSyncOnSave: autoSyncOnSave ?? this.autoSyncOnSave,
      lastSyncedAt: clearLastSyncedAt ? null : (lastSyncedAt ?? this.lastSyncedAt),
    );
  }

  Map<String, dynamic> toJson() => {
        'backend': backend.name,
        'endpointUrl': endpointUrl,
        'authToken': authToken,
        'autoSyncOnSave': autoSyncOnSave,
        'lastSyncedAt': lastSyncedAt?.toUtc().toIso8601String(),
      };

  factory CloudSyncConfig.fromJson(Map<String, dynamic> json) {
    final backendName = json['backend'] as String? ?? CloudBackendType.localOnly.name;
    return CloudSyncConfig(
      backend: CloudBackendType.values.firstWhere(
        (e) => e.name == backendName,
        orElse: () => CloudBackendType.localOnly,
      ),
      endpointUrl: (json['endpointUrl'] as String?) ?? '',
      authToken: (json['authToken'] as String?) ?? '',
      autoSyncOnSave: (json['autoSyncOnSave'] as bool?) ?? false,
      lastSyncedAt: json['lastSyncedAt'] != null
          ? DateTime.parse(json['lastSyncedAt'] as String).toUtc()
          : null,
    );
  }
}
