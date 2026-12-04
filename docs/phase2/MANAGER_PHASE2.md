# دليل المدير — المرحلة 2

## ما غيّره هذا التحديث (ملفات المدير فقط)
- `build/spec.py`: حقول المرحلة 2 (كلها اختيارية/بقيم افتراضية) + `gen_migration_p2`. **`0001_init.sql` لم يتغير حرفياً** (تحققتُ بالمقارنة بالبايت).
- ملف جديد `supabase/migrations/0007_phase2_columns.sql` (إضافات فقط + قيود).
- أنواع TS/Dart مُولَّدة من جديد. حقول المرحلة 2 **اختيارية في TS** (لا يكسر كود الويب الحالي: `tsc` و112 اختباراً تنجح)، وفي Dart لها قيم افتراضية.
- `contracts/`: `backup_format.md`، `dashboard_spec.md`، إضافات `algorithms.md` (§4–§7)، `routes.md` (`/stats`)، `edge_functions.md` (`export-data`)، ومتجهات `sleep_adherence.json` و`free_gaps_fixed_bedtime.json` و`backup_*.json` (حُسبت بمرجع Python مستقل).
- `OWNERSHIP.json`: العضو 5 يملك أيضاً `features/stats/` و`test/stats/`. `router.dart` فيه `statsRoutes`. `pubspec.yaml`: `file_picker` و`share_plus` (**لم تُجرَّب مع Flutter**).
- `docs/phase2/`: مهمة كل عضو.

## ترتيب التطبيق (مهم)
1. طبّق الحزمة فوق شجرتك (انسخ الملفات فوق الموجودة).
2. **طبّق `0007` على قاعدة Supabase قبل تشغيل نسخة الهاتف الجديدة**: نماذج Dart الجديدة ترسل الأعمدة الجديدة، فيفشل الدفع إن لم تكن موجودة.
3. `cd mobile && flutter pub get && flutter analyze && flutter test` (للتأكد من حل الاعتماديات الجديدة).
4. `cd web && npm run typecheck && npm test` (تنجح عندي).
5. ثبّت الحالة بـ Git (وسم `phase2-contracts`) ثم وزّع الشجرة المحدَّثة + `docs/phase2/member-N-*.md` على كل عضو.
6. الدمج بـ `tools/merge.py` كالمعتاد (OWNERSHIP محدَّث).

## بنود الفحص الإضافية
- الويب والهاتف: متجهات `free_gaps_fixed_bedtime.json` و`sleep_adherence.json` و`backup_*` تنجح في الجهتين.
- تصدير من الويب واستيراد على الهاتف (والعكس) يعيد نفس البيانات.
- الحدث المرتبط بالصلاة يتحرك بتغيّر التاريخ على الجهتين.
- لوحة المعلومات تعرض الأدوات بلا أخطاء، والنوم يعرض نسبة الالتزام.
