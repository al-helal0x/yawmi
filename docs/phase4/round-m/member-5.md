# مهمة العضو 5 — الجولة M (الهاتف)

اقرأ `contracts/routine_insights.md` و`contracts/test_vectors/round_m.json`، وشاشات `docs/design/habits/{Routine,Year,Review,Stats}.dc.html`. الشكل وفق `contracts/visual_style.md`.
الجدولان والأنواع `StepList` و`StepLog` والمزامنة جاهزة. نفّذ **قسماً واحداً في كل رد**، وسلّم بعد الرابع.

1. **المنطق:** أكمل `mobile/lib/features/habits/step_logic.dart` و`mobile/lib/features/habits/insights_logic.dart` دون تغيير التواقيع. اختبارات في `mobile/test/habits/` تقرأ **كل** حالات المتجهات.
2. **الروتين (`/habits/routines`):** القوائم، وإضافة قائمة وتعديلها وحذفها (الخطوات بعنوان ومدة وترتيب)، وشاشة Routine: «تم» و«تخطَّ» والتراجع، و«هذا الأسبوع».
3. **السنة (`/habits/year`) والمراجعة (`/habits/review`) والإحصاءات (`/habits/week-stats`)**، وأضف روابطها في صفحة «عاداتي».
4. **بطاقة «اليوم»:** أكمل `mobile/lib/features/habits/steps_today_card.dart`. موضعها جاهز فلا تعدّل صفحة «اليوم». تعرض قوائم اليوم المستحقة بعدّادها والخطوة الحالية، ودون أي قائمة سطراً واحداً برابط `/habits/routines`.

- الخطوات **لا تدخل** أي نسبة أو عدّاد للعادات. معرّف الخطوة (`uuid`) لا يتغير عند تعديل عنوانها أو ترتيبها.
- الكتابة تعدّل الصف الحاكم (الأحدث `updated_at` ثم الأكبر `id`)، وتنشئ صفاً إن لم يوجد. التراجع يكتب `none`.
- أضف مساراتك في ملف مسارات `habits` القائم. النصوص في `mobile/lib/features/habits/habits_strings.dart`. لا سلاسل ولا نقاط ولا لغة تحاسب.
