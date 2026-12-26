# مهمتك — العضو 5 · الجولة I: الهاتف: منطق «يومك»

## طريقة العمل
- أربعة أقسام: 5-a ثم 5-b ثم 5-c ثم 5-d. **قسم واحد في كل رد**، ثم توقّف حتى يكتب المالك «التالي».
- في آخر كل قسم: الملفات التي غيّرتها، وما شغّلته، وما لم تشغّله.
- بعد d ملف واحد `yawmi-i-member-5.zip` بملفاتك ومساراتها، مع `docs/deliveries/round-i/member-5.md`.
- لا تلمس `contracts/` و`build/` و`tools/` وما خارج مساراتك. المجلد الجديد `mobile/lib/features/today/` لك. دوال صرفة فقط.

## 5-a: lateShift
`today_v2.md` §3 و§6.
**القبول:** كل حالات `contracts/test_vectors/late_shift.json`؛ `flutter analyze` و`flutter test` إن توفّرا.

## 5-b: dayProgress
§2 و§6.
**القبول:** اختبارات تشمل المتخطّى ومهمة غدٍ أُنجزت اليوم؛ `flutter analyze` و`flutter test` إن توفّرا.

## 5-c: dayTasks
§4 و§6. أعد استعمال ترتيب المهام القائم.
**القبول:** اختبارات للمتأخر وبلا موعد والغد وآخر الشهر؛ `flutter analyze` و`flutter test` إن توفّرا.

## 5-d: freeOptions
§5 و§6.
**القبول:** اختبارات للترتيب والحدود وغياب كل شيء (يبقى «سأرتاح»)؛ `flutter analyze` و`flutter test` إن توفّرا.

