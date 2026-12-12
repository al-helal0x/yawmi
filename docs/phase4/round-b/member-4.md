# مهمتك — العضو 4 (هاتف: الجدول والصلاة) · الجولة ب: المحرك

## الهدف
بناء **محرك الصلاة في Dart** ليطابق الويب والمتجهات حتى الدقيقة: القاعدة P (كتل الصلاة المولَّدة) والقاعدة N («الآن والتالي») والقاعدة C (اقتراح معايرة الإعدادات من القياسات)، دون أي واجهة جديدة. **القياس نفسه (جمع المشي والعودة) ليس في هذه الجولة.**

## اقرأ أولاً (بالترتيب)
1. `contracts/phase4_prayer.md` كاملاً (الأقسام 3 و5 و6).
2. **`tools/phase4_reference.py`: التنفيذ المرجعي بالبايثون** (`generated_for_day` و`plan_day` و`now_and_next` و`suggest_prayer_settings`). انقل منطقه، ولا تخترع منطقاً جديداً.
3. `contracts/phase3_routines.md` للقاعدتين W (نافذة اليوم) وM (الهوامش).
4. `mobile/lib/shared/phase4.dart` (للمدير، لا يُعدَّل): `mergedPrayerSettings` و`venueFor` و`medianHalfUp` و`kMinGapMin` والأنواع. **استعملها ولا تكرّرها.**

## المتجهات (الحَكَم)
`prayer_blocks.json` و`free_gaps_with_prayer.json` و`now_and_next.json` و`prayer_calibration.json`. **انتبه:** `prayer_settings = {}` معناها «مفعَّلة بالقيم الافتراضية»، و`null` معناها «معطَّلة» والسلوك القديم بالحرف. كل المتجهات القديمة يجب أن تبقى خضراء دون تغيير.

## المطلوب
1. **`mobile/lib/features/schedule/engine/prayer_blocks.dart`**: دالة `computePrayerBlocks(...)` (الكتل المولَّدة مع `prayer` و`jama` و`start` و`end` و`overlap` و`visible`، وقائمة `suppressed`). التوقيع لك والقيم كما في المتجه.
2. **ربط محرك اليوم والميزان** (`resolve_routines.dart` و`ledger.dart` و`compute_gaps.dart`): حين يكون `prayer_settings` في إعدادات المستخدم غير `null` تُضاف الكتل المولَّدة بنوع `prayer` وعلامة `source = generated` (علامة محلية في ملفاتك، دون تغيير `shared/`). ترتيب ملكية الدقيقة: الصريحة أولاً، ثم المولَّدة، ثم الهوامش؛ وكل شيء يُقصّ بنافذة اليوم. الميزان: الدقائق المولَّدة في حساب `prayer` والقيد مجموع = طول النافذة. الفراغات بعد الخصم بـ`kMinGapMin` (لا تترك `15` رقماً حرفياً في كودك الجديد).
3. **`mobile/lib/features/schedule/engine/now_and_next.dart`**: دالة `nowAndNext(...)` بالقاعدة N وبالشكل الحرفي في `now_and_next.json`.
4. **`mobile/lib/features/prayer/prayer_calibration.dart`**: الدالة النقية `suggestPrayerSettings(observations, current)` بالقاعدة C: حذف القيم خارج المدى أولاً، وحد أدنى 5 مشاهدات للمجموعة، وسيط يُقرَّب **نصفاً لأعلى** بالأعداد الصحيحة (`medianHalfUp` الجاهزة)، واقتراح فقط إن اختلف الوسيط عن القيمة الحالية، والمخرجات مرتبة بالمجموعة، بالأقسام `suggestions` و`unchanged` و`insufficient` كما في المتجه. لا تخزين ولا واجهة ولا مستشعرات.
5. **قاعدة البيانات المحلية (`mobile/lib/core/db/local_schema.dart`):** العمودان الجديدان (`user_settings.prayer_settings` و`places.prayer_venue`) يعيشان داخل `json` ولا يحتاجان عموداً، **لكن** الصفوف المسحوبة قبل معرفة التطبيق بهما لن تُسحب ثانية. ارفع `kLocalDbVersion` إلى 4 مع إعادة ضبط مؤشرات السحب كما فعلت في الإصدار 2، واكتب اختبار هجرة على نمط اختباراتك الحالية.
6. **النسخ الاحتياطي (`mobile/lib/features/settings/backup/`):** أضف العمودين كحقلين اختياريين في التصدير والاستيراد، على نمط الحقول الاختيارية الموجودة، بحيث تبقى النسخ القديمة تُستورد دون خطأ. إن لم يتسع التنسيق فاكتب `CONTRACT_REQUEST.md`.
7. **الاختبارات:** `mobile/test/schedule/phase4_engine_test.dart` للمتجهات الثلاثة الأولى (كل سيناريو وكل حالة)، و`mobile/test/core/prayer_calibration_test.dart` لمتجه المعايرة، واختبار الهجرة، وحدّيات من عندك (جمعة، صلاة مصادَرة بموعد ثابت، `null` مقابل `{}`).

## معايير القبول
`flutter analyze` بلا `error` ولا `warning`، و`flutter test` أخضر دون تغيير أي اختبار قديم، والمتجهات الأربعة خضراء. **لا أحد غالباً يشغّل Flutter قبل المدير:** إن لم تستطع تشغيله فاذكر ذلك صراحةً واكتب Dart بسيطاً صريحاً، وراجع كل `import` وكل نوع يدوياً. وإن لم ينجح سيناريو فاذكر السبب ولا تعدّل المتجه.

## ما لا تلمسه
`shared/` و`contracts/` و`tools/` والملفات المولَّدة (`mobile/lib/shared/models/`)، وأي شيء خارج مساراتك. **لا تبنِ واجهات** (بطاقة «الآن والتالي» وإعدادات الصلاة في جولة لاحقة). والصلاة المولَّدة لا تُخزَّن أبداً.
