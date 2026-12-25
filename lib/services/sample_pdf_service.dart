import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Generates a crisp 3-page welcome PDF locally so first-time users can immediately
/// test text selection highlighting, area highlighting, freehand pen, and sticky notes.
class SamplePdfService {
  static Future<Uint8List> generateWelcomePdf() async {
    final doc = pw.Document(
      title: 'book now — Welcome Guide',
      author: 'book now',
    );

    final primary = PdfColor.fromInt(0xFF1F4E46);
    final accent = PdfColor.fromInt(0xFFC27A3E);
    final paper = PdfColor.fromInt(0xFFFDFBF7);
    final muted = PdfColor.fromInt(0xFF5A544C);

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.base(),
        build: (context) => pw.Container(
          color: paper,
          padding: const pw.EdgeInsets.all(42),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: pw.BoxDecoration(
                  color: primary,
                  borderRadius: pw.BorderRadius.circular(20),
                ),
                child: pw.Text(
                  'BOOK NOW  |  PDF GUIDE',
                  style: const pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 10,
                    letterSpacing: 1.4,
                  ),
                ),
              ),
              pw.SizedBox(height: 28),
              pw.Text(
                'The Art of Deep Reading\nand Thoughtful Annotation',
                style: pw.TextStyle(
                  fontSize: 28,
                  fontWeight: pw.FontWeight.bold,
                  color: primary,
                  lineSpacing: 6,
                ),
              ),
              pw.SizedBox(height: 14),
              pw.Container(width: 72, height: 3, color: accent),
              pw.SizedBox(height: 24),
              pw.Text(
                'Try selecting any sentence on this page to highlight it with your favorite color, '
                'or switch to the Freehand Pen tool to sketch notes directly in the margins.',
                style: pw.TextStyle(fontSize: 13.5, color: muted, lineSpacing: 5),
              ),
              pw.SizedBox(height: 24),
              pw.Container(
                padding: const pw.EdgeInsets.all(18),
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  border: pw.Border.all(color: PdfColor.fromInt(0xFFE0D9CC)),
                  borderRadius: pw.BorderRadius.circular(10),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Chapter 1: Why Highlighting Works',
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                        color: primary,
                      ),
                    ),
                    pw.SizedBox(height: 10),
                    pw.Text(
                      'Reading is not a passive race to the final page. It is an active conversation '
                      'between the author and your own memory. When you highlight a key insight, '
                      'you create a visual anchor that lets you rediscover the heart of a book in seconds.',
                      style: const pw.TextStyle(fontSize: 12.5, lineSpacing: 5),
                    ),
                    pw.SizedBox(height: 12),
                    pw.Text(
                      'A color-coded system makes review effortless: use yellow for core ideas, '
                      'green for practical examples, blue for questions to revisit, and pink for '
                      'quotes you want to remember and share.',
                      style: const pw.TextStyle(fontSize: 12.5, lineSpacing: 5),
                    ),
                  ],
                ),
              ),
              pw.Spacer(),
              pw.Divider(color: PdfColor.fromInt(0xFFD8D1C4)),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'Local-First Storage | Optional Cloud Sync',
                    style: pw.TextStyle(fontSize: 10, color: muted),
                  ),
                  pw.Text('Page 1 / 3', style: pw.TextStyle(fontSize: 10, color: muted)),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (context) => pw.Container(
          color: paper,
          padding: const pw.EdgeInsets.all(42),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Chapter 2: Building a Local-First Library',
                style: pw.TextStyle(
                  fontSize: 22,
                  fontWeight: pw.FontWeight.bold,
                  color: primary,
                ),
              ),
              pw.SizedBox(height: 16),
              pw.Text(
                'Your books, highlights, freehand drawings, and sticky notes are stored safely '
                'inside your device first. That means instant page loads, complete privacy, and '
                'reliable reading on airplanes, trains, or anywhere without internet access.',
                style: const pw.TextStyle(fontSize: 13, lineSpacing: 6),
              ),
              pw.SizedBox(height: 20),
              pw.Text(
                'Whenever you want backup or multi-device access, enable optional Cloud Sync in '
                'Settings or export a portable JSON backup file to Google Drive or iCloud.',
                style: const pw.TextStyle(fontSize: 13, lineSpacing: 6),
              ),
              pw.SizedBox(height: 28),
              pw.Container(
                padding: const pw.EdgeInsets.all(16),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromInt(0xFFF3EFE6),
                  borderRadius: pw.BorderRadius.circular(10),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Practice Margin Box',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: accent),
                    ),
                    pw.SizedBox(height: 6),
                    pw.Text(
                      'Tap the Note tool to drop a sticky note anywhere in this box, '
                      'or switch to the Pen tool to sketch freely below.',
                      style: pw.TextStyle(fontSize: 12, color: muted, lineSpacing: 4),
                    ),
                    pw.SizedBox(height: 180),
                  ],
                ),
              ),
              pw.Spacer(),
              pw.Divider(color: PdfColor.fromInt(0xFFD8D1C4)),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('book now Sample Book', style: pw.TextStyle(fontSize: 10, color: muted)),
                  pw.Text('Page 2 / 3', style: pw.TextStyle(fontSize: 10, color: muted)),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (context) => pw.Container(
          color: paper,
          padding: const pw.EdgeInsets.all(42),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Chapter 3: Exporting Your Ideas',
                style: pw.TextStyle(
                  fontSize: 22,
                  fontWeight: pw.FontWeight.bold,
                  color: primary,
                ),
              ),
              pw.SizedBox(height: 18),
              pw.Text(
                'Every highlight you create and every sticky note you attach is collected in the '
                'Annotations panel. Jump straight to any page with one tap, filter highlights by '
                'color, or export a clean Markdown summary to your favorite note-taking app.',
                style: const pw.TextStyle(fontSize: 13, lineSpacing: 6),
              ),
              pw.SizedBox(height: 22),
              pw.Bullet(text: 'Use Reading mode to scroll and zoom freely.'),
              pw.Bullet(text: 'Select text directly to highlight with exact word bounds.'),
              pw.Bullet(text: 'Use Area Highlight for scanned PDFs or diagrams.'),
              pw.Bullet(text: 'Use Pen and Eraser for handwritten annotations.'),
              pw.Bullet(text: 'Use Bookmarks to keep track of key chapters.'),
              pw.Spacer(),
              pw.Divider(color: PdfColor.fromInt(0xFFD8D1C4)),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('Happy Reading!', style: pw.TextStyle(fontSize: 10, color: muted)),
                  pw.Text('Page 3 / 3', style: pw.TextStyle(fontSize: 10, color: muted)),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    return doc.save();
  }
}
