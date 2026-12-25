import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/models.dart';

/// Local-first file repository storing books, annotation JSON files, and library index on-device.
///
/// Layout under `<appDocsDir>/mudawwin/`:
/// - `library.json`: metadata index for all books
/// - `books/<bookId>.pdf`: copied PDF files so originals can be moved/deleted safely
/// - `annotations/<bookId>.json`: highlights, ink strokes, sticky notes, and bookmarks
class LocalStorageService {
  LocalStorageService({Directory? rootOverride}) : _rootOverride = rootOverride;

  final Directory? _rootOverride;
  Directory? _rootDir;

  Future<Directory> get rootDir async {
    if (_rootDir != null) return _rootDir!;
    final base = _rootOverride ?? await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'mudawwin'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _rootDir = dir;
    return dir;
  }

  Future<Directory> get booksDir async {
    final root = await rootDir;
    final dir = Directory(p.join(root.path, 'books'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> get annotationsDir async {
    final root = await rootDir;
    final dir = Directory(p.join(root.path, 'annotations'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> get _libraryFile async {
    final root = await rootDir;
    return File(p.join(root.path, 'library.json'));
  }

  Future<List<BookRecord>> loadBooks() async {
    final file = await _libraryFile;
    if (!await file.exists()) return [];
    final raw = await file.readAsString();
    if (raw.trim().isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((e) => BookRecord.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> saveBooks(List<BookRecord> books) async {
    final file = await _libraryFile;
    final payload = const JsonEncoder.withIndent('  ')
        .convert(books.map((b) => b.toJson()).toList());
    await file.writeAsString(payload, flush: true);
  }

  /// Copies a PDF file into managed app storage so reading works offline even if the source changes.
  Future<File> importPdfFile({
    required String bookId,
    required String sourcePath,
  }) async {
    final dir = await booksDir;
    final destination = File(p.join(dir.path, '$bookId.pdf'));
    return File(sourcePath).copy(destination.path);
  }

  /// Writes raw PDF bytes into managed app storage (e.g., for generated sample books).
  Future<File> savePdfBytes({
    required String bookId,
    required List<int> bytes,
  }) async {
    final dir = await booksDir;
    final destination = File(p.join(dir.path, '$bookId.pdf'));
    return destination.writeAsBytes(bytes, flush: true);
  }

  Future<void> deletePdfFile(String localPath) async {
    if (localPath.isEmpty) return;
    final file = File(localPath);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<BookAnnotations> loadAnnotations(String bookId) async {
    final dir = await annotationsDir;
    final file = File(p.join(dir.path, '$bookId.json'));
    if (!await file.exists()) {
      return BookAnnotations.empty(bookId);
    }
    final raw = await file.readAsString();
    if (raw.trim().isEmpty) {
      return BookAnnotations.empty(bookId);
    }
    return BookAnnotations.fromJson(
      Map<String, dynamic>.from(jsonDecode(raw) as Map),
    );
  }

  Future<void> saveAnnotations(BookAnnotations annotations) async {
    final dir = await annotationsDir;
    final file = File(p.join(dir.path, '${annotations.bookId}.json'));
    final payload = const JsonEncoder.withIndent('  ').convert(annotations.toJson());
    await file.writeAsString(payload, flush: true);
  }

  Future<Map<String, BookAnnotations>> loadAllAnnotations(List<BookRecord> books) async {
    final map = <String, BookAnnotations>{};
    for (final book in books) {
      map[book.id] = await loadAnnotations(book.id);
    }
    return map;
  }

  /// Builds a portable sync/backup bundle from current local storage.
  Future<SyncBundle> buildBundle() async {
    final books = await loadBooks();
    final annotations = await loadAllAnnotations(books);
    return SyncBundle(
      schemaVersion: 1,
      exportedAt: DateTime.now().toUtc(),
      books: books,
      annotationsByBook: annotations,
    );
  }

  /// Merges a remote or imported backup bundle into local storage using last-write-wins rules.
  Future<void> mergeBundle(SyncBundle incoming) async {
    final localBooks = await loadBooks();
    final bookMap = <String, BookRecord>{
      for (final b in localBooks) b.id: b,
    };

    for (final remote in incoming.books) {
      final existing = bookMap[remote.id];
      if (existing == null) {
        bookMap[remote.id] = remote;
      } else if (remote.updatedAt.isAfter(existing.updatedAt)) {
        // Always keep the device's valid local PDF file path when merging metadata.
        bookMap[remote.id] = remote.copyWith(
          localPath: existing.localPath.isNotEmpty ? existing.localPath : remote.localPath,
        );
      }
    }

    await saveBooks(bookMap.values.toList());

    for (final entry in incoming.annotationsByBook.entries) {
      final localAnnotations = await loadAnnotations(entry.key);
      final merged = BookAnnotations.merge(localAnnotations, entry.value);
      await saveAnnotations(merged);
    }
  }
}
