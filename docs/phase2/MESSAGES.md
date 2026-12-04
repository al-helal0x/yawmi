# رسائل المرحلة 2: الأعضاء والمدير

> كل عضو يستلم **الحزمة نفسها** مع رسالته الخاصة أدناه. المدير يستلم رسالته الخاصة (آخر الملف).
> ملاحظة للمرسِل: أضف `tools/make_delivery.py` و`OWNERSHIP.json` المحدَّث من حزمة `yawmi-phase2-tools.zip` إلى الحزمة قبل التوزيع.

## الجزء المشترك: ضعه في أول كل رسالة

مرحباً، هذه **المرحلة 2** من مشروع «يومي». الحزمة المرفقة هي **المشروع كاملاً** (وهي نفسها التي استلمها بقية الأعضاء)، لكنك لست مطالباً بفهم كل شيء فيها: **دورك محدد بملف واحد ومجلدات محددة فقط.**

**الخطوات (بالترتيب):**
1. افتح الحزمة في مجلد خاص بك، ثم افتح ملف **مهمتك** (مذكور أدناه) واقرأه كاملاً. ثم اقرأ بالترتيب: `contracts/entities.md` (الحقول الجديدة)، والملفات المذكورة داخل مهمتك. ولا تحتاج بقية الملفات.
2. اعمل **فقط** داخل المسارات المسموحة لك (مذكورة أدناه). أي ملف خارجها يُرفض آلياً عند الدمج. لا تعدّل `contracts/` ولا `shared/` ولا `router` ولا `bootstrap` ولا `pubspec.yaml` ولا `package.json` ولا `OWNERSHIP.json` ولا ملفات `0001` و`0007`. إن احتجت اعتمادية جديدة اكتبها في ملف `DEPS_REQUEST.md`، وإن احتجت تغييراً في العقود اكتبه في `CONTRACT_REQUEST.md`.
3. اعمل في **وضع Demo** (دون مفاتيح Supabase): كل ميزتك يجب أن تعمل وتُختبر هكذا. لا تنتظر أحداً ولا تفترض شيئاً عن عمل غيرك. ولا تغيّر الأسماء والتواقيع المذكورة في العقود (حرفياً).
4. الاختبارات إلزامية: بعد الانتهاء يجب أن ينجح فحص الجودة الخاص بجزئك (مذكور في معايير القبول).
5. اكتب ملف **`DELIVERY_NOTES.md`** في جذر المشروع: ما أنجزته بندًا بندًا، كيف تُشغّل/تجرّب كل ميزة، ما لم يكتمل ولماذا، وأي افتراضات اتخذتها.
6. **التسليم**: من جذر المشروع نفّذ `python tools/make_delivery.py {رقمك}`. ينتج الأمر ملفاً باسم `yawmi-member-{رقمك}-phase2-delivery.zip` **خارج** مجلد المشروع (في المجلد الأب)، ويحوي **ملفاتك فقط** (مسارات مسموحة لك) مع ملفات الملاحظات. أرسل هذا الملف **وحده**، لا الحزمة كاملة. إن لم تتوفر بايثون: اضغط يدوياً مجلداتك المسموحة فقط مع محافظتك على مساراتها النسبية من جذر المشروع، وسمّ الملف بالصيغة نفسها (يجب أن يحوي الاسم `member-رقمك`).

**الموعد النهائي للتسليم: الأربعاء 16 ديسمبر 2026.**

---

## رسالة العضو 1 — الخلفية (Supabase)

**ملف مهمتك:** `docs/phase2/member-1-backend.md` (نصه الكامل مكرر أدناه)

**المسارات المسموح لك بتعديلها:**
- `supabase/`
- `.github/`
- `docs/deploy/`

**أمر التسليم:** `python tools/make_delivery.py 1` ← ملف `yawmi-member-1-phase2-delivery.zip`

### تفاصيل مهمتك
ابدأ من الشجرة المحدَّثة التي استلمتها. اقرأ: `contracts/backup_format.md` و`contracts/entities.md` (الحقول الجديدة) و`supabase/migrations/0007_phase2_columns.sql` (من المدير، **لا تعدّله**).

## المهام
1. [ ] تحقق أن `0007` يعمل على قاعدة جديدة (`db reset`) وعلى قاعدة فيها بيانات (إضافي فقط، آمن لإعادة التشغيل).
2. [ ] `supabase/tests/phase2_test.sql`: القيم الافتراضية (`bedtime_tolerance_min = 30`)، رفض `target_bedtime = '25:99'` و`bedtime_tolerance_min = 2` و`anchor_offset_min = 5000`، قبول القيم الصحيحة، RLS على الأعمدة الجديدة (مستخدم آخر لا يقرأ/يعدّل)، وأن `0007` لا يكسر `rls_test.sql` الحالي.
3. [ ] `functions/export-data`: أضف `"format": "yawmi-backup"` و`"version": 2` في الرد (بقية الشكل كما هو) + حدّث اختبار Deno.
4. [ ] `seed/seed.sql`: للمستخدم التجريبي `target_bedtime = '23:00'` و`target_wake_time = '05:30'`؛ حدث واحد مرتبط بالمغرب (`anchor_prayer = 'maghrib'`, offset −30)؛ فكرة من نوع `task` بتذكير مرتبط بالفجر (`remind_prayer = 'fajr'`, `remind_date` غداً)؛ وسجلات نوم تغطي ليالي محققة وفائتة.
5. [ ] `.github/workflows/ci.yml`: أضف `phase2_test.sql`.
6. [ ] `docs/deploy/PRIVACY.md`: فقرة عن النسخ الاحتياطي (الملف يحوي كل بياناتك الشخصية: موقع، نوم، يوميات، فيجب حفظه بأمان).
## معايير القبول
`supabase db reset` + كل اختبارات SQL (القديمة والجديدة) تنجح، و`deno test` ينجح، و`export-data` يعيد `format/version`.
## ممنوع
تعديل `0001_init.sql` أو `0007`، أو تغيير شكل ردود الدوال الأخرى.

---

## رسالة العضو 2 — الويب أ

**ملف مهمتك:** `docs/phase2/member-2-web-a.md` (نصه الكامل مكرر أدناه)

**المسارات المسموح لك بتعديلها:**
- `web/src/app/App.tsx`
- `web/src/app/providers.tsx`
- `web/src/app/layout/`
- `web/src/features/auth/`
- `web/src/features/schedule/`
- `web/src/features/prayer/`
- `web/src/features/settings/`
- `web/public/`

**أمر التسليم:** `python tools/make_delivery.py 2` ← ملف `yawmi-member-2-phase2-delivery.zip`

### تفاصيل مهمتك
اقرأ: `contracts/algorithms.md` (§5 و§6 الجديدان)، `contracts/backup_format.md`، متجهات `test_vectors/free_gaps_fixed_bedtime.json` و`backup_*.json`. الحقول الجديدة اختيارية في TS (`undefined` = الافتراضي؛ الثوابت في `@/shared/constants/phase2`).

## المهام
1. [ ] **المحرك**: ربط الأحداث بالصلاة (`anchor_prayer`/`anchor_offset_min`) في `resolveDay`، ونهاية اليوم بحسب `target_bedtime` في `dayBounds`. اختبارات تشمل `free_gaps_fixed_bedtime.json` (الكتل والفجوات الثلاث بالضبط) + الحالات: بلا صلاة متاحة، `target_bedtime` بعد منتصف الليل، الحدث `skipped`.
2. [ ] **EventForm**: خيار «اربط بوقت الصلاة»: اختيار الصلاة + إزاحة بالدقائق (±)، يعرض الوقت الناتج فوراً، ويخزّن `starts_at/ends_at` المحسوبة (راجع §5). وعلامة صغيرة على الكتلة في اليوم («الفجر + 15»).
3. [ ] **الإعدادات**: قسم «النوم»: `target_bedtime`، `bedtime_tolerance_min`، `target_wake_time`، `wake_tolerance_min` (مع التحقق HH:MM والمدى 5–180)، وخطوة اختيارية في onboarding. حدّث `settingsDraft`/`useSettings` والاختبارات.
4. [ ] **النسخ الاحتياطي** في `features/settings/backup/` (ملفات مقترحة: `parseBackup.ts`، `planImport.ts`، `applyImport.ts`، `csv.ts`، `BackupSection.tsx`): تصدير JSON كامل (عبر `export-data`، وفي Demo من الذاكرة) وCSV لكل جدول، واستيراد JSON + CSV للأفكار مع **المعاينة ثم التأكيد ثم التقرير** حرفياً كما في `backup_format.md`. بلا اعتماديات جديدة. اختبارات تمر على `backup_sample.json` وتطابق `backup_import_expected.json` بالضبط.
5. [ ] صفحة اليوم: علامة «موعد النوم» عند نهاية اليوم إن حُدّد.
## معايير القبول
`npm run typecheck` و`npm test` نظيفان؛ في Demo: صدّر ثم استورد في جلسة جديدة فتعود البيانات؛ حدث مرتبط بالمغرب−30 يتحرك عند تغيير التاريخ/الموقع.
## ممنوع
تعديل `shared/**` أو `router.tsx`؛ واستدعاء `sleepAdherence` (يملكها العضو 3).

---

## رسالة العضو 3 — الويب ب

**ملف مهمتك:** `docs/phase2/member-3-web-b.md` (نصه الكامل مكرر أدناه)

**المسارات المسموح لك بتعديلها:**
- `web/src/features/ideas/`
- `web/src/features/goals/`
- `web/src/features/journal/`
- `web/src/features/reports/`
- `web/src/features/places/`
- `web/src/features/sleep/`

**أمر التسليم:** `python tools/make_delivery.py 3` ← ملف `yawmi-member-3-phase2-delivery.zip`

### تفاصيل مهمتك
اقرأ: `contracts/dashboard_spec.md` (الأهم)، `contracts/algorithms.md` §4 و§7، متجه `sleep_adherence.json`.

## المهام
1. [ ] `features/sleep/sleepAdherence.ts`: `sleepAdherence(settings, logs): Adherence` حرفياً حسب §4، واختبارات تطابق `sleep_adherence.json` (كل الحقول المتوقعة). صدّر النوع `Adherence` (يحوي `nights[]` والملخص).
2. [ ] **SleepPage**: بطاقة «الالتزام بموعد النوم» (النسبة، السلسلة، الليالي المحققة/الفائتة)، الرسم #5 (نقاط فوق حزمة الهامش)، ورابط «حدّد موعد نومك» إلى `/settings` إن لم يكن محدداً.
3. [ ] **لوحة المعلومات** (`/reports`): نفّذ الأدوات 1–11 كما في `dashboard_spec.md`: بطاقات KPI بمقارنة الأسبوع السابق، حلقة توزيع الوقت، أعمدة الإنجاز اليومي المكدسة، تقدم الأهداف، رسم التزام النوم، مساحة مدة النوم، الخط الزمني Gantt، المزاج/الطاقة، حلقة الأفكار، الرحلات، والرؤى الذكية (القواعد حرفياً). وسّع `reports/compute.ts` بدوال نقية + اختبارات. `time_by_kind` يستعمل `resolveDay`/`computeGaps` من `@/features/schedule/engine` (استيراد قراءة فقط، لا تعدّلها).
4. [ ] **الأفكار**: في `IdeaDetailPage` تذكير مرتبط بالصلاة (`remind_prayer`, `remind_offset_min`, `remind_date`) بجانب `remind_at`، وشارة على البطاقة؛ وعرض واضح لنوع «مهمة».
5. [ ] صقل: حالات فارغة لكل رسم، تلميحات، تجاوب (عمود واحد على الجوال).
## معايير القبول
`npm run typecheck` و`npm test` نظيفان، ولوحة المعلومات تعرض كل الأدوات بالبيانات التجريبية (Demo) بلا أخطاء، ورؤية «التأخر عن النوم» تظهر عند بيانات `sleep_adherence.json`.
## ممنوع
تعديل `schedule/**` (للعضو 2) أو `shared/**`.

---

## رسالة العضو 4 — الهاتف أ (Flutter)

**ملف مهمتك:** `docs/phase2/member-4-mobile-a.md` (نصه الكامل مكرر أدناه)

**المسارات المسموح لك بتعديلها:**
- `mobile/lib/core/`
- `mobile/lib/app/app_shell.dart`
- `mobile/lib/features/auth/`
- `mobile/lib/features/schedule/`
- `mobile/lib/features/prayer/`
- `mobile/lib/features/settings/`
- `mobile/test/core/`
- `mobile/test/schedule/`

**أمر التسليم:** `python tools/make_delivery.py 4` ← ملف `yawmi-member-4-phase2-delivery.zip`

### تفاصيل مهمتك
اقرأ: `contracts/algorithms.md` §5 و§6، `contracts/backup_format.md`، متجهات `free_gaps_fixed_bedtime.json` و`backup_*.json`. النماذج في `shared/models/models.dart` أضيفت لها الحقول الجديدة بقيم افتراضية (لا تكسر شيئاً). **تذكير:** طبّق إصلاح تعليق `prayer_service.dart` (`whenComplete`) إن لم يُطبَّق.
## المهام
1. [ ] **المحرك**: الأحداث المرتبطة بالصلاة في `resolveDay` ونهاية اليوم من `target_bedtime` في `dayBounds` + اختبارات `free_gaps_fixed_bedtime.json`.
2. [ ] **event_form**: «اربط بوقت الصلاة» (صلاة + إزاحة)، ويخزّن `starts_at/ends_at` المحسوبة. التذكيرات (`schedule_reminders`) تعمل تلقائياً على الكتل المحلولة؛ تأكد.
3. [ ] **الإعدادات**: قسم «النوم» (الحقول الأربعة) + مفتاح محلي «تذكير قبل موعد النوم بـ30 دقيقة» (`LocalPrefs`) يجدول إشعاراً يومياً عبر `scheduleReminder`.
4. [ ] **النسخ الاحتياطي** `features/settings/backup/`: تصدير JSON كامل من المستودعات المحلية (يعمل دون إنترنت) عبر `share_plus`، وCSV لكل جدول، واستيراد بـ `file_picker` مع **المعاينة ثم التأكيد ثم التقرير** حرفياً كـ `backup_format.md`؛ اختبارات على `backup_sample.json` تطابق `backup_import_expected.json`. (`file_picker` و`share_plus` أُضيفتا إلى `pubspec.yaml` من المدير.)
5. [ ] **AppShell → «المزيد»**: أضف «لوحة المعلومات» تفتح `/stats` (يملكها العضو 5).
## معايير القبول
`flutter analyze` و`flutter test` نظيفان؛ صدّر نسخة ثم استوردها على جهاز/جلسة أخرى فتعود البيانات (والمزامنة ترفعها).
## ممنوع
تعديل `pubspec.yaml` أو `shared/**`؛ وكتابة منطق التزام النوم (للعضو 5).

---

## رسالة العضو 5 — الهاتف ب (Flutter)

**ملف مهمتك:** `docs/phase2/member-5-mobile-b.md` (نصه الكامل مكرر أدناه)

**المسارات المسموح لك بتعديلها:**
- `mobile/lib/features/ideas/`
- `mobile/lib/features/goals/`
- `mobile/lib/features/journal/`
- `mobile/lib/features/places/`
- `mobile/lib/features/trips/`
- `mobile/lib/features/sleep/`
- `mobile/test/ideas/`
- `mobile/test/goals/`
- `mobile/test/places/`
- `mobile/test/trips/`
- `mobile/test/sleep/`
- `mobile/lib/features/stats/`
- `mobile/test/stats/`

**أمر التسليم:** `python tools/make_delivery.py 5` ← ملف `yawmi-member-5-phase2-delivery.zip`

### تفاصيل مهمتك
اقرأ: `contracts/dashboard_spec.md` (علامة ★ = المطلوب على الهاتف)، `contracts/algorithms.md` §4، متجه `sleep_adherence.json`. مجلد جديد لك: `features/stats/` و`test/stats/` (فيه stub).
## المهام
1. [ ] `features/sleep/sleep_adherence.dart`: `Adherence sleepAdherence(UserSettings s, List<SleepLog> logs)` حرفياً حسب §4 + اختبارات `sleep_adherence.json`؛ وفي `sleep_page`: بطاقة الالتزام والرسم #5 ورابط «حدّد موعد نومك» إلى `/settings`.
2. [ ] **صفحة الإحصاءات `/stats`** (`stats_routes` موجود كـ stub): أدوات ★: بطاقات KPI، حلقة توزيع الوقت، أعمدة الإنجاز اليومي، تقدم الأهداف، التزام النوم، الرؤى الذكية (القواعد حرفياً). الحسابات في `stats_compute.dart` نقية + اختبارات؛ `time_by_kind` يستعمل `resolveDay`/`computeGaps` من `features/schedule/engine` (استيراد فقط). الرسم بـ `fl_chart`.
3. [ ] **الأفكار**: تذكير مرتبط بالصلاة في `idea_detail_page` (`remindPrayer`, `remindOffsetMin`, `remindDate`) مع جدولة الإشعار عبر `scheduleReminder` بوقت الصلاة من `prayerService.forDate`، وأضف `rescheduleIdeaReminders()` تُستدعى داخل `initShareReceiver()` عند الإقلاع لتعيد الجدولة عند تغيّر الأوقات.
4. [ ] (معلّق من التسليم السابق) جهّز الربط الخلفي للجيوفنس/النوم كما في `CONTRACT_REQUEST.md` إن طُلب منك.
## معايير القبول
`flutter analyze` و`flutter test` نظيفان؛ `/stats` تعمل في Demo بلا أخطاء بحالات فارغة واضحة.
## ممنوع
تعديل `core/**` و`pubspec.yaml` و`shared/**`.

---

## رسالة المدير المسؤول عن الدمج

مرحباً، ستصلك بحلول **الأربعاء 16 ديسمبر 2026** خمسة ملفات تسليم بالاسم `yawmi-member-N-phase2-delivery.zip` (N من 1 إلى 5). هذه خطوات الدمج بالترتيب. افتح `docs/phase2/MANAGER_PHASE2.md` للتفاصيل الإضافية.

### 0) قبل الدمج
1. تأكد أن شجرتك مثبَّتة في Git (الوسم `phase2-contracts`) وأن `git status` نظيفة.
2. **احفظ ملاحظات المرحلة الأولى**، لأن الدمج يكتب ملاحظات المرحلة 2 في نفس المجلدات فيستبدل القديمة:
   ```
   cd docs\deliveries
   for /L %i in (1,1,5) do ren member-%i member-%i-phase1
   cd ..\..
   ```
3. ضع ملفات التسليم الخمسة في مجلد واحد خارج المشروع، ولا تغيّر أسماءها (الاسم يجب أن يحوي `member-N`). قد يصلك بعضها متأخراً: ادمج ما وصل ولا تنتظر الكل (كل عضو مستقل).

### 1) فحص الملكية (لا يكتب شيئاً)
```
python tools\merge.py --dry-run <مجلد-التسليمات>\yawmi-member-1-phase2-delivery.zip <...>\yawmi-member-2-phase2-delivery.zip <...>\yawmi-member-3-phase2-delivery.zip <...>\yawmi-member-4-phase2-delivery.zip <...>\yawmi-member-5-phase2-delivery.zip
```
- المطلوب: **0 REJECTED** لكل عضو. أي ملف مرفوض يعني أن العضو كتب خارج ملكيته: لا تدمجه؛ أعد الملف لصاحبه مع سطر يذكر المسار المرفوض ليحذفه ويعيد التسليم.

### 2) الدمج الفعلي (أعضاء الخلفية أولاً ثم الويب ثم الهاتف)
```
python tools\merge.py <zip-1> <zip-2> <zip-3> <zip-4> <zip-5>
git add -A
git commit -m "phase2: merge deliveries"
git tag merged-phase2
```
(لا تعارضات ممكنة: كل مسار له مالك واحد.)

### 3) اقرأ ملاحظات الأعضاء
في `docs\deliveries\member-N\`: `DELIVERY_NOTES.md` وأي `DEPS_REQUEST.md` أو `CONTRACT_REQUEST.md`.
- **`DEPS_REQUEST.md`**: أضف الاعتماديات المطلوبة إلى `web\package.json` أو `mobile\pubspec.yaml` (ملفاتك أنت).
- **`CONTRACT_REQUEST.md`**: لا تنفّذ طلباً يغيّر اسماً أو حقلاً بعد التوزيع إلا لضرورة. القاعدة: الإضافة الاختيارية آمنة؛ إعادة التسمية ممنوعة. إن قبلتَ طلباً فعدّل `build\spec.py` وأعد التوليد بـ `python build\generate_contracts.py`، واعتمد ملف هجرة جديداً بدل تعديل `0001` أو `0007`، ثم أبلغ الأعضاء المتأثرين.

### 4) الفحص بالترتيب
1. **الخلفية:** `supabase db reset` (أو `supabase db push` على مشروع الاختبار) ← تنجح الهجرات 0001…0007 ← تنجح كل اختبارات SQL (ومنها `phase2_test.sql`) ← `deno test` للدوال.
2. **الويب:** `cd web` ثم `npm install` ثم `npm run typecheck` ثم `npm test` ← بلا أخطاء.
3. **الهاتف:** `cd mobile` ثم `flutter pub get` ثم `flutter analyze` ثم `flutter test` ← بلا أخطاء.
4. **المتجهات المشتركة** (يجب أن تنجح في الويب والهاتف بنفس النتائج): `free_gaps_fixed_bedtime.json` و`sleep_adherence.json` و`backup_sample.json` مع `backup_import_expected.json` (الاختبارات عند الأعضاء 2 و3 و4 و5 تغطيها؛ تأكد أنها ضمن ما يعمل).
5. **تشغيل التطبيق (Demo):** ويب: `npm run dev`. هاتف: `flutter run -d chrome`. جرّب:
   - الروتين ثم اليوم (الفراغات).
   - حدث مرتبط بالصلاة (المغرب − 30).
   - هدف نوم (إعدادات ← النوم) ثم صفحة النوم (نسبة الالتزام).
   - لوحة المعلومات (`/reports` على الويب و`/stats` على الهاتف).
   - الإعدادات ← النسخ الاحتياطي: صدّر JSON ثم استورده.
6. **مع Supabase (مشروع اختبار):** تصدير من الويب واستيراد في الهاتف (والعكس) يعيد نفس الأعداد؛ حدث مرتبط بالصلاة يتحرك بتغيّر التاريخ.
7. **قائمة `docs\INTEGRATION_CHECKLIST.md`** (قسم المرحلة 2).

### 5) إن فشل شيء
صنّف الخطأ حسب صاحب الملف (`OWNERSHIP.json`) وأعده لصاحبه برسالة تحوي: الأمر الذي فشل، ونص الخطأ، واسم الملف. لا تُصلحه بنفسك داخل مسار عضو إلا لتعديل صغير جداً، ودوّنه في تقريرك.

### 6) التقرير النهائي
أرسل إلى صاحب المشروع: ما دُمج، نتائج الخطوات 4 (نجاح/فشل لكل بند)، الأخطاء المعادة وأصحابها، وتحذيرات أو طلبات عقود معلقة.
