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
