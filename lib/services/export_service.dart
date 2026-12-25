import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';

/// Exports reading highlights/notes as readable Markdown or portable JSON backup archives.
class ExportService {
  /// Builds clean Arabic Markdown summary containing all highlights, notes, and bookmarks for a book.
  static String buildMarkdownReport({
    required BookRecord book,
    required BookAnnotations annotations,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('# ${book.title}');
    if (book.author.trim().isNotEmpty) {
      buffer.writeln('**المؤلف:** ${book.author}');
    }
    buffer.writeln(
      '**التقدم:** صفحة ${book.currentPage} من ${book.totalPages} (${(book.progress * 100).round()}%)',
    );
    buffer.writeln();

    final bookmarks = annotations.activeBookmarks
      ..sort((a, b) => a.pageNumber.compareTo(b.pageNumber));
    if (bookmarks.isNotEmpty) {
      buffer.writeln('## العلامات المرجعية');
      for (final b in bookmarks) {
        final label = b.label.trim().isEmpty ? 'صفحة ${b.pageNumber}' : '${b.label} (صفحة ${b.pageNumber})';
        buffer.writeln('- $label');
      }
      buffer.writeln();
    }

    final highlights = annotations.activeHighlights
      ..sort((a, b) => a.pageNumber.compareTo(b.pageNumber));
    if (highlights.isNotEmpty) {
      buffer.writeln('## التظليلات والمقتطفات');
      for (final h in highlights) {
        final colorName = HighlightPalette.labelFor(h.colorValue);
        buffer.writeln('### صفحة ${h.pageNumber} — لون $colorName');
        if (h.textSnippet.trim().isNotEmpty) {
          buffer.writeln('> ${h.textSnippet.trim()}');
        } else if (h.isAreaHighlight) {
          buffer.writeln('> *(تظليل منطقة من الصفحة)*');
        }
        if (h.note.trim().isNotEmpty) {
          buffer.writeln();
          buffer.writeln('**ملاحظة:** ${h.note.trim()}');
        }
        buffer.writeln();
      }
    }

    final notes = annotations.activeNotes
      ..sort((a, b) => a.pageNumber.compareTo(b.pageNumber));
    if (notes.isNotEmpty) {
      buffer.writeln('## الملاحظات اللاصقة');
      for (final n in notes) {
        buffer.writeln('- **صفحة ${n.pageNumber}:** ${n.content.trim()}');
      }
      buffer.writeln();
    }

    buffer.writeln('---');
    buffer.writeln('تم التصدير من تطبيق book now لقراءة الكتب');
    return buffer.toString();
  }

  static Future<void> shareMarkdownNotes({
    required BookRecord book,
    required BookAnnotations annotations,
  }) async {
    final md = buildMarkdownReport(book: book, annotations: annotations);
    final dir = await getTemporaryDirectory();
    final safeName = book.title.replaceAll(RegExp(r'[^\w\u0600-\u06FF-]+'), '_');
    final file = File(p.join(dir.path, '${safeName}_notes.md'));
    await file.writeAsString(md, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/markdown')],
        subject: 'ملاحظات وتظليلات: ${book.title}',
        text: 'ملخص تظليلاتي وملاحظاتي من كتاب ${book.title}',
      ),
    );
  }

  static Future<void> shareFullBackup(SyncBundle bundle) async {
    final dir = await getTemporaryDirectory();
    final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
    final file = File(p.join(dir.path, 'book_now_backup_$timestamp.json'));
    final json = const JsonEncoder.withIndent('  ').convert(bundle.toJson());
    await file.writeAsString(json, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        subject: 'نسخة احتياطية من مكتبة book now',
        text: 'يمكنك حفظ هذا الملف في Google Drive أو iCloud أو استعادته لاحقاً داخل التطبيق.',
      ),
    );
  }
}
