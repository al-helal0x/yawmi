# مهمتك — العضو 7 (التكامل المستمر والنشر) · الجولة هـ

**السياق:** ملفا `ci.yml` و`deploy.yml`. **اقرأ أولاً:** الملفين كاملين، و`docs/deploy/BACKEND_DEPLOY.md`، و`supabase/migrations/0013_phase4_field.sql`. لا تعدّل `apk.yml` ولا `make-signing-key.yml` (للمدير) ولا أي ملف خارج مساريك.

## المطلوب
1. **`deploy.yml`: خطأ حقيقي يجب إصلاحه.** خطوة `supabase functions deploy --use-api` بلا `--yes`. في بيئة غير تفاعلية ينتظر الأمر تأكيداً على مشروع مستضاف، وقد ظهر هذا السؤال حرفياً عند المالك («Deploy 1 Function on project … ?») حتى ألغاه. أضف `--yes`، وأضف بعدها خطوة `supabase functions list` تطبع الدوال وحالاتها في السجل. تحقق من وجود الراية بـ`supabase functions deploy --help` على CLI 3.x إن أمكنك تشغيله.
2. **`ci.yml` (مهمة `database`):** بعد خطوة «Migration 0012 (API grants) is re-runnable» وقبل خطوة «Grants come only from 0012…» أضف بنفس الأسلوب:
   - **«Migration 0013 is re-runnable»:** `psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/migrations/0013_phase4_field.sql`.
   - **«Phase 4e tests»:** `psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/phase4e_test.sql` (يكتبه العضو 6 باسم الملف هذا؛ إن لم يكن في حزمتك فاعتبره موجوداً وانتبه أنك لا تستطيع تشغيله).
3. **مهمة `workflow-lint` جديدة** في `ci.yml`: تحمّل `actionlint` بإصدار **ثابت** (اختر إصداراً عمره أكثر من أسبوعين وأثبته) وتشغّله على `.github/workflows/*.yml`. اجعلها `continue-on-error: true` في هذا التسليم: إن أبلغت عن مشكلة في ملف ليس لك (`apk.yml` أو `make-signing-key.yml`) فاذكرها في ملاحظاتك ولا تعدّله.
4. **تحقق من أن YAML سليم** لملفيك بمحلّل YAML، وأن الخطوات المضافة لا تغيّر ترتيب الخطوات القائمة ولا خطوات Node 22 وتثبيت `setup-cli@v3` بنطاق `^3` و`flutter analyze --no-fatal-infos`: **أبقِها كما هي**.

## ما لا تستطيع تشغيله
لا يمكنك تشغيل GitHub Actions. اكتب في `DELIVERY_NOTES.md` صراحةً: ما تحققتَ منه (قراءة، YAML، `actionlint` محلياً إن شغّلته) وما لم تشغّله. المدير يتحقق بتشغيل المهمة بعد الدمج.

## ما لا تلمسه
أي ملف غير `.github/workflows/ci.yml` و`.github/workflows/deploy.yml`.
