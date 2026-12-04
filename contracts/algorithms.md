# الخوارزميات المشتركة (تُنفَّذ مرتين: ويب M2 + هاتف M4 — بنتائج متطابقة)

متجهات الاختبار في `contracts/test_vectors/*.json` **يجب** أن تنجح في الاثنين.

## 1) `resolveDay(date, routines, events, prayer, settings) → ResolvedBlock[]`
1. `dow = isoDow(date)`. خذ الروتينات `active && day_of_week == dow && deleted_at == null` ورتّبها حسب `sort_order`.
2. احسب **البداية** لكل روتين:
   - `fixed`: `hhmmOn(date, start_time)`
   - `prayer_relative`: `hhmmOn(date, prayer[start_prayer]) + start_offset_min`
   - `after_previous`: نهاية الكتلة السابقة (حسب الترتيب). إن لم توجد سابقة → خطأ تحقق (تجاهل الكتلة).
3. احسب **النهاية**:
   - `fixed`: `hhmmOn(date, end_time)`
   - `prayer_relative`: `hhmmOn(date, prayer[end_prayer]) + end_offset_min`
   - `duration`: `start + duration_min`
   - إن كانت النهاية ≤ البداية → أضف 24 ساعة للنهاية (عبور منتصف الليل).
4. **الأحداث** (`events`) في ذلك اليوم و`deleted_at == null`: تُضاف كما هي. حدث له `routine_id` و`is_exception=true` **يحجب** كتلة ذلك الروتين لذلك اليوم
   (إن كان `status == 'skipped'` تُحجب الكتلة ولا تُضاف شيء).
5. أعد القائمة مرتّبة حسب `start`.

## 2) `computeGaps(blocks, dayStart, dayEnd, safetyMarginPct, minGapMin = 15) → Gap[]`
- ادمج الكتل المتداخلة، ثم الفراغ = المسافات بين الكتل داخل `[dayStart, dayEnd]`.
- `usableMinutes = floor(minutes * (100 - safetyMarginPct) / 100)`.
- تجاهل الفراغات التي `minutes < minGapMin`.
- `dayStart` الافتراضي = وقت الفجر + 0، و`dayEnd` = العشاء + `bedtime_after_isha_min`.
- كتل `kind = 'sleep'` لا تُحسب فراغاً.
- كتل `commute` تظهر كفراغ **«مواصلات قابلة للاستثمار»** عبر `companion_goal_id` (تُعرض مع اقتراح لكن لا تدخل ضمن الفراغات الحرة).

## 3) `suggestForGap` (M3 ويب / M5 هاتف — نتائج متطابقة)
المدخل: `gapMin`, الأهداف النشطة، أنشطة الأسبوع الحالي (`status = done`).
1. لكل هدف نشط `remaining = weekly_target_min − Σ duration_min (done هذا الأسبوع)`؛ تجاهل `remaining <= 0`.
2. أهلية المدة: `gapMin >= 15`. اقتراح بمدة `minutes = min(remaining, gapMin, 120)` مقرّبة لأقرب 5 دقائق.
3. أولوية الهدف: `score = remaining / weekly_target_min` (الأكثر تأخراً أولاً). عند التعادل: الأقدم نشاطاً.
4. فراغ **< 30** دقيقة يفضّل مجالات `quran`, `reading`؛ فراغ **≥ 90** يفضّل `course`, `study`, `skill` (ضاعف `score` ×1.5 للمجالات المفضلة).
5. أعد أفضل 3 اقتراحات. `reason` بالعربية، مثال: «متبقي لك 90 دقيقة من هدف القراءة هذا الأسبوع».


---
# المرحلة 2 (إضافات) — تُنفَّذ في الويب والهاتف بنتائج متطابقة

متجهات الاختبار: `test_vectors/sleep_adherence.json` و`free_gaps_fixed_bedtime.json` و`backup_*.json`.

## 4) التزام النوم (`sleepAdherence(settings, logs) → Adherence`)
المدخل: `user_settings.target_bedtime` (HH:MM أو null) و`bedtime_tolerance_min`، و`target_wake_time` و`wake_tolerance_min`، وقائمة `sleep_logs` (غير المحذوفة) لفترة.
1. تجاهل أي سجل مدته **أقل من 180 دقيقة** (قيلولة).
2. **نسب كل سجل إلى «ليلة»**: `night_date = تاريخ sleep_start` إن كانت ساعته **≥ 12**، وإلا اليوم السابق. إن وُجد أكثر من سجل في الليلة فالأطول مدةً هو المعتمد.
3. **موعد النوم المستهدف** لليلة: `target_bedtime` في `night_date` إن كانت ساعته ≥ 12، وإلا في **اليوم التالي** لـ `night_date` (مثلاً 00:30).
   `bedtime_dev_min = sleep_start − الهدف` بالدقائق (موجب = تأخر، سالب = مبكر)، ومُقرَّب لأقرب دقيقة.
   `bedtime_met = |bedtime_dev_min| <= bedtime_tolerance_min` (الهامش **متماثل**: المبكر الزائد يُعدّ غير محقق أيضاً).
4. **الاستيقاظ**: الهدف `target_wake_time` في **تاريخ sleep_end**. `wake_dev_min` و`wake_met` بالمنطق نفسه مع `wake_tolerance_min`.
5. الملخص: `tracked_nights` (ليالٍ بسجل معتمد)، `bedtime_met_nights`، `bedtime_rate_pct = round(100·met/tracked)` (النصف يُقرَّب للأعلى)،
   `avg_bedtime_dev_min` (المتوسط الموقّع، مُقرَّب)، `wake_met_nights`، و`bedtime_streak` = عدد الليالي **المتتالية تقويمياً** المحققة المنتهية بآخر ليلة مسجلة (ليلة ناقصة أو غير محققة تقطعها).
6. الليالي بلا سجل **لا تُحتسب** لا نجاحاً ولا فشلاً (لا تدخل في المقام).
7. إن كان `target_bedtime = null` فلا حقول bedtime في الناتج (والواجهة تعرض «حدّد موعد نومك»)؛ وكذلك الاستيقاظ.

## 5) ربط أي مهمة بالصلاة (الأحداث)
- `events.anchor_prayer` + `anchor_offset_min` (دقائق، سالب = قبل). إن كان `anchor_prayer != null` فعند حساب اليوم:
  `start = prayer[anchor_prayer] + anchor_offset_min` و`end = start + (ends_at − starts_at)` (**المدة تبقى كما خُزّنت**). تاريخ الحدث = التاريخ المحلي لـ `starts_at`.
- إن لم تتوفر أوقات الصلاة لذلك اليوم: استعمل `starts_at/ends_at` المخزنة كما هي.
- عند **إنشاء/تعديل** الحدث تحسب الواجهة `starts_at/ends_at` الفعلية من أوقات ذلك اليوم وتخزّنها (ليبقى التقرير والخادم متسقين)، وتعيد حسابها عند كل عرض (فالمخزَّن مجرد كاش).
- **التذكير بالصلاة للأفكار**: `ideas.remind_prayer` + `remind_offset_min` + `remind_date`. وقت التذكير = `prayer[remind_prayer] على remind_date + offset`. يتقدم على `remind_at` إن وُجدا معاً. الهاتف يجدول الإشعار عبر `scheduleReminder` ويعيد الجدولة عند تغيّر الأوقات.
- الروتينات تدعم الصلاة أصلاً (`prayer_relative`). فالمهام الثلاث (روتين، حدث، فكرة/مهمة) كلها قابلة للربط.

## 6) نهاية اليوم عند وجود موعد نوم ثابت
`dayEnd = target_bedtime` على تاريخ اليوم إن كانت ساعته ≥ 12، وإلا اليوم التالي؛ وإن كان `target_bedtime = null` فالسلوك القديم: `isha + bedtime_after_isha_min`. (`dayStart` كما هو: الفجر.)

## 7) تجميعات لوحة المعلومات (`contracts/dashboard_spec.md`)
`time_by_kind` لأسبوع = لكل يوم `resolveDay` ثم مجموع دقائق كل `kind` بعد دمج التداخل (الأقدم يفوز)؛ وفراغات `computeGaps` تُحسب كـ `free`.
