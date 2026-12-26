# مهمتك — العضو 5 · الجولة K: الهاتف: منطق مهام اليوم المختار

## طريقة العمل
- **قسم واحد في كل رد**، ثم توقّف حتى يكتب المالك «التالي».
- العقد: `contracts/today_v2.md` §4 و§6. لا هجرة ولا جدول ولا حزمة جديدة.

## 5-a: `tasksOfDay`
- أكمل `mobile/lib/features/today/tasks_of_day.dart` بالتوقيع نفسه. المتجه هو الحَكَم: `contracts/test_vectors/day_tasks.json` (الحقل `deleted: true` يعني `deleted_at` غير فارغ).
**القبول:** اختبار يقرأ ملف المتجهات وينجح في كل حالاته؛ `flutter analyze` و`flutter test` إن توفّرا.

## 5-b: `date` في صفحة المهام
- `/tasks?new=1&date=D` في `ideas_routes.dart` و`tasks_page.dart`.
- تُملأ المهمة الجديدة بالموعد D ويظهر للمالك قبل الحفظ. `date` غير الصحيح أو السابق لليوم يُتجاهل. بلا `date` لا يتغير شيء.
**القبول:** اختبار لقراءة `date` (صحيح، غير صحيح، ماضٍ، غائب)؛ `flutter analyze` و`flutter test` إن توفّرا.
