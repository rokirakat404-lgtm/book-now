# مُدوِّن — قارئ كتب PDF للموبايل (Flutter)

تطبيق موبايل بواجهة عربية كاملة (RTL) لقراءة كتب PDF، وتلوين النصوص والمقاطع، والكتابة الحرة بالقلم، وإضافة الملاحظات اللاصقة والعلامات المرجعية.

يعتمد التطبيق معمارية **الحفظ المحلي أولاً (Local-First)** بحيث تعمل جميع الميزات بدون إنترنت، مع **إمكانية المزامنة السحابية الاختيارية** أو تصدير نسخة احتياطية كاملة لحفظها في Google Drive / iCloud.

## الميزات الرئيسية
- **قراءة PDF سلسة:** فتح كتب PDF من الجهاز عبر `pdfrx`، التكبير/التصغير، شريط الانتقال بين الصفحات، وضع ملء الشاشة، والبحث داخل الكتاب.
- **3 أوضاع مريحة للعين:** نهاري / ورقي دافئ (Sepia) / ليلي (Dark)، مع فلتر ألوان لا يشوّه ألوان التظليلات أو القلم.
- **تلوين وتظليل النصوص (Text Highlight):** حدّد أي نص في الكتاب لتظهر لك ألوان التظليل (6 ألوان) مع إمكانية إضافة ملاحظة أو نسخ النص.
- **تلوين حر للمناطق (Area Highlight):** مفيد للكتب المصوّرة (Scanned PDFs) والمخططات.
- **الكتابة والرسم الحر (Pen & Eraser):** قلم ناعم بعدة ألوان وسُمك قابل للتعديل، مع التراجع وممحاة ومسح رسومات الصفحة.
- **الملاحظات اللاصقة والعلامات المرجعية:** ثبّت ملاحظاتك في أي موضع بالصفحة واحفظ الصفحات المهمة.
- **لوحة التظليلات والتصدير:** تصفح كل المقتطفات والملاحظات مع تصفية حسب اللون، انتقال فوري للصفحة، وتصدير ملخص `Markdown`.
- **الحفظ المحلي + السحابي الاختياري:**
  - افتراضياً: تُحفظ الكتب وملفات JSON الخاصة بالتظليلات داخل مجلد التطبيق على الجهاز.
  - سحابياً (اختياري): ربط أي خادم REST / Supabase Edge Function / Cloudflare Worker مع دمج تلقائي حسب آخر وقت تحديث (`Last-Write-Wins`).
  - نسخ احتياطي يدوي: تصدير واستيراد ودمج ملف `.json` كامل عبر قائمة المشاركة (Google Drive / iCloud / إلخ).

## هيكل المشروع
```text
lib/
  main.dart                         # تهيئة pdfrx وتشغيل التطبيق
  app.dart                          # MaterialApp بدعم العربية (RTL) والسمات
  theme/app_theme.dart              # ألوان القراءة والتظليل والقلم
  models/models.dart                # النماذج القابلة للتسلسل + منطق دمج المزامنة
  services/
    local_storage_service.dart      # حفظ محلي للكتب وملفات الملاحظات
    cloud_sync_service.dart         # واجهة CloudSyncProvider + REST + محلي فقط
    export_service.dart             # تصدير Markdown ونسخة احتياطية JSON
    sample_pdf_service.dart         # مولّد كتاب تجريبي يعمل بدون إنترنت
  state/app_state.dart              # إدارة حالة المكتبة والقارئ والمزامنة
  screens/
    library_screen.dart             # المكتبة الرئيسية والبحث والتصفية
    reader_screen.dart              # قارئ PDF وأدوات التلوين والكتابة
    sync_settings_screen.dart       # إعدادات الحفظ المحلي والمزامنة السحابية
  widgets/
    annotation_overlay.dart         # طبقة عرض ورسم التظليلات والخطوط والملاحظات
    annotations_sheet.dart          # لوحة استعراض المقتطفات والملاحظات والعلامات
    note_editor_dialog.dart         # محرر الملاحظات والتظليلات
```

## التشغيل والاختبار
```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

## بناء نسخة Android APK
```bash
flutter build apk --release
```

## ربط مزوّد سحابي آخر (Firebase / Supabase / Google Drive)
المشروع مصمم بواجهة موحّدة `CloudSyncProvider` في [`lib/services/cloud_sync_service.dart`](lib/services/cloud_sync_service.dart):
- نفّذ الدوال الثلاث: `testConnection()`, `pullBundle()`, `pushBundle(SyncBundle bundle)`.
- مرّر المزوّد الجديد داخل `CloudSyncCoordinator.providerFromConfig(...)` دون الحاجة لتعديل شاشات القارئ أو المكتبة.

### عقد REST API الافتراضي للمزامنة الاختيارية
- `GET <endpointUrl>` يرجع JSON بصيغة `SyncBundle` (أو `404`/`204` إذا لا توجد نسخة بعد).
- `PUT <endpointUrl>` يستقبل JSON بصيغة `SyncBundle` ويحفظه ويرجع `200`/`201`/`204`.
