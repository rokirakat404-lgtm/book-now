import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mudawwin_pdf/app.dart';
import 'package:mudawwin_pdf/models/models.dart';
import 'package:mudawwin_pdf/services/cloud_sync_service.dart';
import 'package:mudawwin_pdf/services/export_service.dart';
import 'package:mudawwin_pdf/services/local_storage_service.dart';
import 'package:mudawwin_pdf/services/sample_pdf_service.dart';
import 'package:mudawwin_pdf/state/app_state.dart';
import 'package:mudawwin_pdf/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryCloudProvider implements CloudSyncProvider {
  SyncBundle? remoteBundle;
  int pushCount = 0;

  @override
  Future<SyncResult> testConnection() async =>
      const SyncResult(success: true, message: 'OK');

  @override
  Future<SyncBundle?> pullBundle() async => remoteBundle;

  @override
  Future<SyncResult> pushBundle(SyncBundle bundle) async {
    remoteBundle = bundle;
    pushCount += 1;
    return SyncResult(success: true, message: 'Synced', syncedAt: DateTime.now().toUtc());
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Models & Last-Write-Wins Merge', () {
    test('BookAnnotations.merge keeps newer edits and propagates tombstones', () {
      final t1 = DateTime.utc(2026, 1, 1, 10, 0);
      final t2 = DateTime.utc(2026, 1, 1, 12, 0);

      final local = BookAnnotations(
        bookId: 'b1',
        highlights: [
          HighlightAnnotation(
            id: 'h1',
            bookId: 'b1',
            pageNumber: 2,
            rects: const [NormalizedRect(left: 0.1, top: 0.2, right: 0.8, bottom: 0.25)],
            colorValue: HighlightPalette.yellow,
            textSnippet: 'Old text',
            updatedAt: t1,
          ),
          HighlightAnnotation(
            id: 'h_deleted',
            bookId: 'b1',
            pageNumber: 1,
            rects: const [NormalizedRect(left: 0.1, top: 0.1, right: 0.5, bottom: 0.15)],
            colorValue: HighlightPalette.green,
            updatedAt: t2,
            deleted: true,
          ),
        ],
        strokes: const [],
        notes: [
          StickyNote(
            id: 'n1',
            bookId: 'b1',
            pageNumber: 3,
            position: const NormalizedPoint(0.4, 0.5),
            content: 'ملاحظة محلية',
            colorValue: HighlightPalette.blue,
            updatedAt: t2,
          ),
        ],
        bookmarks: const [],
        updatedAt: t2,
      );

      final remote = BookAnnotations(
        bookId: 'b1',
        highlights: [
          HighlightAnnotation(
            id: 'h1',
            bookId: 'b1',
            pageNumber: 2,
            rects: const [NormalizedRect(left: 0.1, top: 0.2, right: 0.8, bottom: 0.25)],
            colorValue: HighlightPalette.pink,
            textSnippet: 'Updated from cloud',
            note: 'فكرة مهمة',
            updatedAt: t2,
          ),
          HighlightAnnotation(
            id: 'h_deleted',
            bookId: 'b1',
            pageNumber: 1,
            rects: const [NormalizedRect(left: 0.1, top: 0.1, right: 0.5, bottom: 0.15)],
            colorValue: HighlightPalette.green,
            updatedAt: t1,
            deleted: false,
          ),
        ],
        strokes: const [],
        notes: const [],
        bookmarks: [
          BookmarkItem(
            id: 'bm1',
            bookId: 'b1',
            pageNumber: 5,
            label: 'الفصل الثاني',
            updatedAt: t1,
          ),
        ],
        updatedAt: t2,
      );

      final merged = BookAnnotations.merge(local, remote);
      expect(merged.activeHighlights.length, 1);
      expect(merged.activeHighlights.first.colorValue, HighlightPalette.pink);
      expect(merged.activeHighlights.first.note, 'فكرة مهمة');
      expect(merged.activeNotes.length, 1);
      expect(merged.activeBookmarks.length, 1);
    });
  });

  group('LocalStorageService & CloudSyncCoordinator', () {
    test('persists locally and merges two-way with cloud provider', () async {
      final tempDir = await Directory.systemTemp.createTemp('mudawwin_test_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final storage = LocalStorageService(rootOverride: tempDir);
      final now = DateTime.utc(2026, 5, 1, 9, 0);
      final book = BookRecord(
        id: 'book-1',
        title: 'رحلة القراءة',
        fileName: 'journey.pdf',
        localPath: '${tempDir.path}/journey.pdf',
        totalPages: 40,
        currentPage: 12,
        fileSizeBytes: 1024,
        coverColorValue: 0xFF1F4E46,
        addedAt: now,
        lastOpenedAt: now,
        updatedAt: now,
      );

      await storage.saveBooks([book]);
      final localAnn = BookAnnotations(
        bookId: 'book-1',
        highlights: [
          HighlightAnnotation(
            id: 'hl-local',
            bookId: 'book-1',
            pageNumber: 4,
            rects: const [NormalizedRect(left: 0.1, top: 0.2, right: 0.9, bottom: 0.26)],
            colorValue: HighlightPalette.yellow,
            textSnippet: 'العلم نور',
            updatedAt: now,
          ),
        ],
        strokes: const [],
        notes: const [],
        bookmarks: const [],
        updatedAt: now,
      );
      await storage.saveAnnotations(localAnn);

      final fakeCloud = _InMemoryCloudProvider();
      fakeCloud.remoteBundle = SyncBundle(
        schemaVersion: 1,
        exportedAt: now.add(const Duration(minutes: 5)),
        books: [book],
        annotationsByBook: {
          'book-1': BookAnnotations(
            bookId: 'book-1',
            highlights: const [],
            strokes: const [],
            notes: [
              StickyNote(
                id: 'note-remote',
                bookId: 'book-1',
                pageNumber: 7,
                position: const NormalizedPoint(0.5, 0.5),
                content: 'ملاحظة من الهاتف الآخر',
                colorValue: HighlightPalette.green,
                updatedAt: now.add(const Duration(minutes: 5)),
              ),
            ],
            bookmarks: const [],
            updatedAt: now.add(const Duration(minutes: 5)),
          ),
        },
      );

      final coordinator = CloudSyncCoordinator(storage: storage, provider: fakeCloud);
      final result = await coordinator.syncNow();
      expect(result.success, isTrue);
      expect(fakeCloud.pushCount, 1);

      final mergedAfterSync = await storage.loadAnnotations('book-1');
      expect(mergedAfterSync.activeHighlights.length, 1);
      expect(mergedAfterSync.activeNotes.length, 1);
      expect(mergedAfterSync.activeNotes.first.content, 'ملاحظة من الهاتف الآخر');
    });

    test('Markdown export includes highlights, notes, and bookmarks', () {
      final now = DateTime.utc(2026, 6, 1);
      final book = BookRecord(
        id: 'b1',
        title: 'كتاب المعرفة',
        author: 'أحمد',
        fileName: 'knowledge.pdf',
        localPath: '/tmp/k.pdf',
        totalPages: 10,
        currentPage: 5,
        fileSizeBytes: 2048,
        coverColorValue: 0xFF1F4E46,
        addedAt: now,
        lastOpenedAt: now,
        updatedAt: now,
      );
      final ann = BookAnnotations(
        bookId: 'b1',
        highlights: [
          HighlightAnnotation(
            id: 'h1',
            bookId: 'b1',
            pageNumber: 3,
            rects: const [NormalizedRect(left: 0.1, top: 0.1, right: 0.9, bottom: 0.2)],
            colorValue: HighlightPalette.yellow,
            textSnippet: 'القراءة توسّع الأفق',
            note: 'تطبيق عملي',
            updatedAt: now,
          ),
        ],
        strokes: const [],
        notes: [
          StickyNote(
            id: 'n1',
            bookId: 'b1',
            pageNumber: 5,
            position: const NormalizedPoint(0.2, 0.2),
            content: 'ملخص الفصل الأول',
            colorValue: HighlightPalette.blue,
            updatedAt: now,
          ),
        ],
        bookmarks: [
          BookmarkItem(id: 'bm1', bookId: 'b1', pageNumber: 5, label: 'بداية الفصل', updatedAt: now),
        ],
        updatedAt: now,
      );

      final md = ExportService.buildMarkdownReport(book: book, annotations: ann);
      expect(md, contains('# كتاب المعرفة'));
      expect(md, contains('القراءة توسّع الأفق'));
      expect(md, contains('تطبيق عملي'));
      expect(md, contains('ملخص الفصل الأول'));
      expect(md, contains('بداية الفصل'));
    });

    test('SamplePdfService generates a valid non-empty PDF', () async {
      final bytes = await SamplePdfService.generateWelcomePdf();
      expect(bytes.length, greaterThan(1000));
      // PDF header magic bytes "%PDF-"
      expect(String.fromCharCodes(bytes.sublist(0, 5)), '%PDF-');
    });
  });

  group('UI Smoke Tests', () {
    testWidgets('Library screen renders Arabic RTL UI and navigates to Sync Settings',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'mudawwin_seeded_sample_v1': true});
      late Directory tempDir;
      late AppState appState;
      await tester.runAsync(() async {
        tempDir = await Directory.systemTemp.createTemp('mudawwin_ui_');
        appState = AppState(storage: LocalStorageService(rootOverride: tempDir));
        await appState.initialize();
      });
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      await tester.pumpWidget(MudawwinApp(appState: appState));
      await tester.pumpAndSettle();

      expect(find.text('book now'), findsOneWidget);
      expect(find.text('إضافة كتاب PDF'), findsOneWidget);
      expect(find.text('مكتبتك الشخصية'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.cloud_outlined));
      await tester.pumpAndSettle();

      expect(find.text('الحفظ والمزامنة السحابية'), findsOneWidget);
      expect(find.text('حفظ محلي فقط (الافتراضي)'), findsOneWidget);
    });
  });
}
