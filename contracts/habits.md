# عقد العادات (الجولة L)

المالك اعتمد (26 ديسمبر 2026): العادة كيان مستقل عن الروتين · صفحة Today تُدمج في «اليوم» · «قراءة 10 صفحات» تأشير فقط حتى جولة الكتب.
المتجهات `test_vectors/habits.json` والمرجع `tools/habits_reference.py`. **المتجه هو الحَكَم.** الشاشات `docs/design/habits/` وأرقامها أمثلة.

## 1. النطاق
- داخل الجولة: قائمة «عاداتي» (Habits) · تفاصيل العادة (HabitDetail) · إضافة وتعديل (AddHabit) · لوحة الشهر (Month) · قسم العادات في «اليوم» (Today).
- لاحقاً: Year · Review · Routine · Stats · إشعارات العادات · ربط الكتب.

## 2. البيانات (جدولان جديدان، بنموذج المزامنة والحذف الناعم وRLS كبقية الجداول)
`habits`
| العمود | النوع | الافتراضي | المعنى |
|---|---|---|---|
| `title` | text | مطلوب | |
| `color` | text? | | |
| `freq` | text | `daily` | `daily` · `days` · `weekly` |
| `days_mask` | int | 0 | لـ`days`: ISO، البت = isoDow-1 (كما في الروتين). 1..127 |
| `weekly_count` | int | 0 | لـ`weekly`: 1..7 |
| `time_mode` | text | `any` | `any` · `prayer` · `time` |
| `prayer` | prayer_name? | | لـ`prayer` |
| `time_of_day` | text? | | `HH:mm` لـ`time` |
| `measure` | text | `check` | `check` · `count` · `minutes` |
| `target` | int | 1 | ≥ 1. دائماً 1 لـ`check` |
| `unit` | text? | | لـ`count` (مثل «أكواب») |
| `goal_id` | uuid? | | وسم فقط: **لا يُنشئ نشاطاً** |
| `start_date` | date | يوم الإنشاء | قبله لا تُحسب |
| `sort_order` | int | 0 | |
| `active` | bool | true | غير النشطة تختفي من كل الحسابات |

الهجرة `0015_habits.sql`. الأسماء المولَّدة: `Habit` و`HabitLog`.

`habit_logs`: `habit_id` (مطلوب) · `date` (التاريخ المحلي) · `value` int ≥ 0.
لا قيد تفرّد: إن تكرر (عادة، يوم) من جهازين فالحَكَم الأحدث `updated_at` ثم الأكبر `id`. الكتابة تعدّل هذا الصف، وتنشئ صفاً إن لم يوجد.

## 3. القواعد
- **منجزة في اليوم:** `value >= target`.
- **مستحقة في D:** نشطة و`D >= start_date`، ثم: `daily` دائماً · `days` حسب البت · `weekly` إن أُنجزت في D أو كان المنجز من أيام أسبوعه **قبل D** أقل من `weekly_count`.
- **الأسبوع** يبدأ حسب `user_settings.week_start_day`.
- **النسبة:** `floor((200*done + expected) / (2*expected))`. إن كان `expected = 0` فلا نسبة (تُعرض «—»).
- **الفترة** (أسبوع أو شهر) تنتهي عند اليوم. **اليوم غير المنجز لا يدخل المقام** في الفترات (يدخل في عدّاد اليوم فقط).
- `weekly` في الفترة، لكل أسبوع: الحصة = `weekly_count × أيام الأسبوع الداخلة ÷ 7` مقرّبة نصفاً لأعلى، والمنجز لا يتجاوزها. في الأسبوع الجاري تُحسب الحصة على الأيام قبل اليوم **الداخلة في الفترة**، ولا تقل عن المنجز (بحد `weekly_count`).
- **الأكثر ثباتاً:** 3 بأعلى نسبة، ثم الأكثر منجزاً، ثم `sort_order`، ثم `id`.
- **أيامك المعتادة:** نسبة لكل يوم أسبوع. لا تظهر لعادة `weekly`.

## 4. الواجهة
- **اليوم:** قسم «عاداتي» بالعادات المستحقة وعدّاد خاص «X من Y عادات». **عدّاد «أنجزت X من Y» القائم لا يتغير.** لا تظهر صفحة ثانية.
- التأشير: `check` يقلب 0/1 · `count` كل ضغطة +1، وتعديل العدد من التفاصيل · `minutes` يُدخل عدد الدقائق (يبدأ بالمستهدف).
- يصح تعديل أي يوم مضى من `start_date` (من التفاصيل). لا تأشير لأيام قادمة.
- حذف العادة: حذف ناعم بعد تأكيد، وسجلها يُهمل.
- لا سلاسل ولا نقاط ولا لغة تحاسب. اليوم الماضي غير المنجز محايد بلا علامة.

## 5. التوقيعات (دوال صرفة بلا ساعة ولا قاعدة)
`dayProgress` هنا اسمها `habitDayProgress` كي لا تصطدم بدالة «اليوم» القائمة.
- `habitDayProgress(habits, logs, dateISO, weekStartIso) -> {items: {id, done}[], done, total, pct}`
- `habitPeriod(habit, logs, fromISO, toISO, todayISO, weekStartIso) -> {done, expected, pct}`
- `habitsPeriod(habits, logs, fromISO, toISO, todayISO, weekStartIso) -> {done, expected, pct, top: {id, pct}[]}`
- `weekdayPattern(habit, logs, fromISO, toISO, todayISO, weekStartIso) -> {"1".."7": pct|null} | null`

في المتجهات: `day_progress` · `habit_period` · `period` · `weekday_pattern`.
