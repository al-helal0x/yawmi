# العضو 5 · الجولة K · القسمان 5-a و5-b

بصمة الحزمة في `PACK_STAMP.txt` مطابقة: `phase4k-base` · `ba266624c9a4` · `e7c85489af39`.

## 1. ما أُنجز
- `tasksOfDay` في `mobile/lib/features/today/tasks_of_day.dart` بالتوقيع نفسه.
- اختبار `mobile/test/today/tasks_of_day_test.dart` يقرأ `contracts/test_vectors/day_tasks.json`.
- التجربة: `cd mobile && flutter test test/today/tasks_of_day_test.dart`.
- 5-b: ‏`/tasks?new=1&date=D` يملأ موعد المهمة الجديدة بـD، ويظهر فوق حقل الإضافة قبل الحفظ مع زر لإزالته. التاريخ غير الصحيح أو السابق لليوم يُتجاهل. القراءة في `newTaskDate` داخل `task_logic.dart`.
- اختبار القراءة `mobile/test/ideas/task_new_date_test.dart`، واختبار الصفحة `mobile/test/ideas/tasks_new_date_page_test.dart`.
- التجربة: افتح `/tasks?new=1&date=` بتاريخ قادم، ثم أضف مهمة.

## 2. ما لم يُشغَّل
- `flutter pub get` و`flutter analyze` و`flutter test` لم تُشغَّل (Flutter غير متوفر).
- البديل: Dart SDK 3.14.4 مع بدائل مؤقتة (غير مسلَّمة) لحزمتَي `flutter_test` و`uuid`. نجحت حالات المتجه الست في UTC وEurope/Paris وAsia/Riyadh وAmerica/Los_Angeles، ونجح اختبارا `day_tasks` و`day_progress` القائمان. `dart analyze` على الملفين بلا ملاحظات، دون قواعد lint الخاصة بالمشروع.
- في 5-b: نجح `task_new_date_test` بالبديل نفسه. **`tasks_page.dart` و`ideas_routes.dart` و`tasks_new_date_page_test.dart` لم تُترجَم ولم تُشغَّل**؛ فُحصت صياغتها فقط بـ`dart format`.
- بقية اختبارات المشروع لم تُشغَّل.

## 3. ما يحتاج قراراً
- الموعد D يبقى لكل ما يُضاف من الحقل حتى يُزال أو يصل طلب `new=1` آخر. إن أُريد للمهمة الأولى وحدها فالتعديل سطر في `_add`.
- نموذج «إضافة عدة مهام» لا يأخذ D.
- في المتجه صف نوعه `idea`، وليس من قيم `idea_kind`، و`Idea.fromJson` يرمي خطأً عليه. الاختبار يقرؤه `other`. يُستحسن تصحيحه في `tools/day_tasks_reference.py`.
- العقد §4 يقول إن الترتيب كما في صفحة المهام، لكن `openTasks` يضع مهمة موعدها من `remind_at` وحده بعد المؤرَّخة بـ`remind_date` حين يكون اليوم هو موعدها. المتجه يرتّبها بالأولوية ثم الأحدث إنشاءً، وقد اتُّبع المتجه. النتيجة أن ترتيب «اليوم» (من `dayTasks`) قد يختلف عن ترتيب اليوم نفسه حين كان يوماً قادماً.
