# مهمة العضو 3 — الجولة M (الويب)

اقرأ `contracts/routine_insights.md` و`contracts/test_vectors/round_m.json`، وشاشات `docs/design/habits/{Routine,Year,Review,Stats}.dc.html`. الشكل وفق `contracts/visual_style.md`.
الجدولان والأنواع `StepList` و`StepLog` والمزامنة جاهزة. نفّذ **قسماً واحداً في كل رد**، وسلّم بعد الرابع.

1. **المنطق:** أكمل `web/src/features/habits/stepLogic.ts` و`web/src/features/habits/insightsLogic.ts` دون تغيير التواقيع. اختبارات بجوار الملفين تقرأ **كل** حالات المتجهات.
2. **الروتين (`/habits/routines`):** القوائم، وإضافة قائمة وتعديلها وحذفها (الخطوات بعنوان ومدة وترتيب)، وشاشة Routine: «تم» و«تخطَّ» والتراجع، و«هذا الأسبوع».
3. **السنة (`/habits/year`) والمراجعة (`/habits/review`) والإحصاءات (`/habits/week-stats`)**، وأضف روابطها في صفحة «عاداتي».
4. **بطاقة «اليوم»:** أكمل `web/src/features/habits/StepsTodayCard.tsx`. موضعها جاهز فلا تعدّل صفحة «اليوم». تعرض قوائم اليوم المستحقة بعدّادها والخطوة الحالية، ودون أي قائمة سطراً واحداً برابط `/habits/routines`.

- الخطوات **لا تدخل** أي نسبة أو عدّاد للعادات. معرّف الخطوة (`uuid`) لا يتغير عند تعديل عنوانها أو ترتيبها.
- الكتابة تعدّل الصف الحاكم (الأحدث `updated_at` ثم الأكبر `id`)، وتنشئ صفاً إن لم يوجد. التراجع يكتب `none`.
- أضف مساراتك في ملف مسارات `habits` القائم. النصوص في `web/src/features/habits/strings.ts`. لا سلاسل ولا نقاط ولا لغة تحاسب.
