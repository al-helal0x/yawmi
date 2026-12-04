# المرحلة 2 — العضو 5 (الهاتف ب)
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
