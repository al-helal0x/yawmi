# نقل «يومي» إلى Supabase السحابي — دليل البدء السريع

لمستخدم واحد على ويندوز، مشروعه في `S:\trake\journy\yawmi`. كل الأوامر تُنسخ كما هي إلى **PowerShell** (ابحث في قائمة ابدأ عن «PowerShell»). ما بين `<…>` تستبدله بقيمتك **وتحذف القوسين `<` و`>`** (PowerShell يفسّرهما ولا يقبل الأمر). ونفّذ **أمراً واحداً في كل مرة**.

> **اقرأ هذا أولاً:** مشروع Supabase الجديد **لا يمنح تلقائياً** جداول `public` للتطبيق (القاعدة الافتراضية للمشاريع الجديدة منذ 30 مايو 2026). الهجرات `0001…0011` لا تمنحها (تمنحها `0012`)، فبدون **الخطوة 5** سيفشل كل طلب من التطبيق بالخطأ `permission denied for table` رغم أن سياسات RLS سليمة. الخطوة 5 قصيرة ولا غنى عنها.
>
> **مشروعك قائم وتريد تحديثه لواجهة حفظ القرآن (الهجرة `0014`)؟** انتقل إلى **§11**، ونفّذه **قبل** بناء أي APK أو نشر الويب.
>
> **ما لم يُجرَّب:** كتبتُ هذا الدليل وفحصتُ كل SQL فيه على PostgreSQL محلي يحاكي Supabase (انظر `DELIVERY_NOTES.md`)، ولم يُنفَّذ شيء منه على مشروع Supabase حقيقي. أسماء الأزرار والقوائم في اللوحة قد تختلف قليلاً عمّا أذكره؛ إن اختلفت فابحث عن الاسم الأقرب. ابدأ بمشروع فارغ جديد؛ إن تعثّر شيء فاحذف المشروع (مجاني) وأعد المحاولة.

---

## 0) قبل أن تبدأ

```powershell
Set-Location S:\trake\journy\yawmi
node --version      # يجب أن يكون v20 أو أحدث
```

لا تحتاج تثبيت شيء آخر: أداة Supabase تُشغَّل بـ `npx --yes supabase …` (تُنزَّل عند أول استعمال). إن كان `node` غير موجود فثبّته من nodejs.org ثم أعد فتح PowerShell. **Docker غير مطلوب** لهذا الدليل.

كل أمر `npx --yes supabase` أدناه يُشغَّل **من جذر المشروع** `S:\trake\journy\yawmi` (المجلد الذي يحوي `supabase\`)، لا من داخل `supabase\`.

---

## 1) إنشاء المشروع

1. ادخل supabase.com ← سجّل الدخول ← **New project**.
2. **Name**: `yawmi`.
3. **Database password**: اضغط **Generate a password** (أو اكتب كلمة طويلة)، ثم **احفظها فوراً في مدير كلمات مرور** (Bitwarden/KeePass/…). هي وحدها تفتح قاعدتك مباشرةً. **لا تكتبها في أي ملف داخل المشروع ولا ترسلها لأحد** (ولا لي). إن ضاعت: Project Settings ← Database ← Reset database password.
4. **Region**: اختر أقرب منطقة متاحة لمكان استعمالك الفعلي. **لا تُغيَّر لاحقاً.**
5. **Plan**: Free.
6. إن ظهر خيار بعنوان مثل **«Automatically expose new tables and functions»** (أو *Default privileges for new entities*) فاتركه **كما هو (غير مفعّل)**؛ سنمنح الصلاحيات صراحةً وبقدر الحاجة فقط في الخطوة 5.
7. **Create new project** وانتظر دقيقة أو دقيقتين حتى تكتمل التهيئة.

دوّن من اللوحة (ليست أسراراً، لكنها تُحتاج):

| القيمة | أين تجدها | مثال |
|---|---|---|
| `PROJECT_REF` | Project Settings ← General ← **Project ID / Reference ID** (أو الجزء الأول من عنوان المشروع) | `abcdefghijklmnop` |
| `SUPABASE_URL` | Project Settings ← **API** (أو زر **Connect**) ← **Project URL** | `https://abcdefghijklmnop.supabase.co` |
| المفتاح العام | Project Settings ← **API Keys** | يبدأ بـ `sb_publishable_…` (الجديد) **أو** `eyJ…` (مفتاح `anon` القديم) |

---

## 2) ضبط المصادقة

من اللوحة ← **Authentication**:

1. **Sign In / Providers ← Email**: مفعّل. خيار **Confirm email** (تأكيد البريد):
   - **للتجربة الأولى (أنت مستخدم واحد):** ما يُرسَل ببريد Supabase المدمج محدود جداً: **رسالتان في الساعة**، وتصل **فقط إلى عناوين أعضاء مؤسستك في Supabase**. استعمل بريد حسابك نفسه، أو **عطّل Confirm email مؤقتاً** كي تجرّب دون بريد.
   - **قبل أي مستخدم آخر:** فعّل Confirm email **و**اضبط SMTP خاصاً: Authentication ← **Emails ← SMTP Settings** (أي مزوّد: Resend أو SendGrid أو غيرهما).
2. **URL Configuration**:
   - **Site URL**: `http://localhost:5173` (عنوان الويب أثناء التطوير؛ هو المنفذ الافتراضي لـ Vite). غيّره إلى عنوان موقعك الحقيقي عند نشر الويب.
   - **Redirect URLs**: أضف `http://localhost:5173` و`http://127.0.0.1:5173`.
3. لا تحتاج غير ذلك الآن (لا مزوّدات اجتماعية، ولا الدخول المجهول).

---

## 3) ربط أداة Supabase بمشروعك

```powershell
Set-Location S:\trake\journy\yawmi
npx --yes supabase --version
npx --yes supabase login
```

يفتح المتصفح لتأكيد الدخول؛ الرمز يُحفظ على جهازك لدى الأداة (لا تنسخه إلى المشروع). ثم:

```powershell
npx --yes supabase link --project-ref wgqxjfkgjvarczhzotlt
```

(`wgqxjfkgjvarczhzotlt` معرّف المشروع: ضع معرّف مشروعك إن اختلف.) يطلب **كلمة سر القاعدة**: ألصقها (لا تظهر أثناء الكتابة) ثم Enter. نجاحه ينتهي برسالة ربط دون أخطاء.

> ⚠️ **أداة Supabase 3.x تستهدف القاعدة المحلية افتراضياً.** كل أمر يمس قاعدتك السحابية (`db push` و`migration list` و`migration repair`) يحتاج الراية **`--remote`** (للمشروع الذي ربطتَه). نسيانها يعطي `Target: local stack` ثم خطأ يطلب Docker، وهذا يعني أن الأمر **لم يصل إلى السحابة**. الأمر `link` وحده سحابي دائماً. وجميع الأوامر هنا بصيغة `npx --yes supabase …` كي لا ينتظر `npx` سؤال التثبيت.
> إن فشل `link` أو `db push` بخطأ اتصال (`failed to connect` أو ما يشبهه) فاستعمل **الطريقة ب** في الخطوة 4، فهي لا تحتاج اتصال الأداة بقاعدتك.

---

## 4) تطبيق الهجرات بالترتيب

الترتيب الإلزامي وبلا تخطٍّ: **`0001` ← `0002` ← `0003` ← `0004` ← `0005` ← `0006` ← `0007` ← `0008` ← `0009` ← `0010` ← `0011` ← `0012` ← `0013` ← `0014`** (أربعة عشر ملفاً في `supabase\migrations\`). `0002`–`0006` تخص الخلفية (حاوية الصوت، البحث في الأفكار، إنشاء الإعدادات تلقائياً، القيود، عرض التقارير) و`0007`–`0011` للمراحل 2–4 و`0012` صلاحيات التطبيق (الخطوة 5) و`0013` الوضع الميداني وأهداف الصفحات وتذكيرات المهام و`0014` جدولا حفظ القرآن وصلاحياتهما؛ كلها لازمة. **اختر طريقة واحدة فقط**: أ أو ب.

### الطريقة أ — `supabase db push` (الأسهل)

```powershell
npx --yes supabase db push --remote --dry-run
```

يجب أن يبدأ بسطر الهدف (المشروع المربوط، **لا** `local stack`) ثم يسرد **14 ملفاً** (على قاعدة فارغة) بالترتيب أعلاه. ثم:

```powershell
npx --yes supabase db push --remote
```

أجب `Y` عند السؤال (أو أضف `--yes` لتجاوز السؤال). رسائل `NOTICE … does not exist, skipping` **طبيعية**. لا يُنفَّذ `seed.sql` (وهذا مقصود: لا بيانات تجريبية على السحابة). للتأكد بعد الانتهاء:

```powershell
npx --yes supabase migration list --remote
```

يجب أن تظهر الهجرات الأربع عشرة في عمودي **Local** و**Remote** معاً.

### الطريقة ب — اللصق اليدوي في SQL Editor

1. الصق **الملفات الأربعة عشر دفعة واحدة** (الأضمن: لو فشل شيء يُتراجَع عن الكل في الغالب، فلا تبقى قاعدة نصف مبنية):

```powershell
Get-ChildItem supabase\migrations\*.sql | Sort-Object Name | ForEach-Object { Get-Content -Raw -Encoding UTF8 $_.FullName } | Set-Clipboard
```

2. اللوحة ← **SQL Editor ← New query** ← **Ctrl+V** ← **Run**. إن ظهر تحذير عن عمليات `drop` (سياسات وقيود قديمة تُعاد إنشاؤها) فأكّد **Run this query**. النجاح: `Success. No rows returned`.
3. تحقق أنها كلها طُبّقت (يجب أن تعيد `13`):

```sql
select count(*) from pg_tables where schemaname = 'public';
```

> ⚠️ **لا تلصق `0001` مرتين.** هي مخصصة لقاعدة فارغة ولا تُعاد (تفشل بـ `type … already exists`). إن حدث خطأ وتبيّن أن عدد الجداول بين 1 و12 (حالة جزئية) فأسهل علاج: **احذف المشروع وأنشئ غيره** (Project Settings ← General ← Delete project) وابدأ من الخطوة 1.
> ⚠️ **لا تخلط الطريقتين.** إن طبّقتَ يدوياً ثم أردت `db push` لاحقاً فسجّل الهجرات كمطبّقة أولاً:
> `npx --yes supabase migration repair --remote --status applied 0001 0002 0003 0004 0005 0006 0007 0008 0009 0010 0011 0012 0013 0014`

---

## 5) منح الصلاحيات للتطبيق (جزء من الهجرة `0012`)

الهجرة **`0012_api_grants.sql`** تمنح المستخدم المسجَّل (`authenticated`) صلاحيات القراءة والكتابة على جداوله الـ11، لأن مشاريع Supabase الجديدة **لا تمنح** جداول `public` تلقائياً، وتفشل كل الطلبات بالخطأ `permission denied for table …` مع أن سياسات RLS سليمة. تُطبَّق مع بقية الهجرات في الخطوة 4 (ملف واحد بالترتيب).

- جدولا القرآن `quran_segments` و`quran_tests` تمنح صلاحياتهما الهجرة `0014` نفسها (§11).
- إن كنت طبّقت `0001`–`0011` من قبل بدونها: الصق محتوى `supabase/migrations/0012_api_grants.sql` وحده في **SQL Editor ← Run**. آمنة عند التكرار.
- `anon` (الزائر غير المسجَّل) **لا يُمنح شيئاً**، و**RLS تبقى الحاجز** فلا يرى أحد غير صفوفه.
- **لا** تستعمل `grant … to anon` ولا تعطّل RLS لإسكات الخطأ.

---

## 6) نشر الدوال (Edge Functions)

الدليل الكامل (يشمل `prayer-times` ويشرح التحقق): **`docs/deploy/EDGE_FUNCTIONS_DEPLOY.md`**. للتجربة السريعة بعد الربط (الخطوة 3):

```powershell
npx --yes supabase functions deploy export-data --use-api --yes
```

الأمر ينشر إلى **المشروع المربوط** (لا يلزم `--project-ref`). `--use-api` يجعل التجميع يتم على خوادم Supabase فلا تحتاج Docker.

- **لا أسرار إضافية مطلوبة**: الدالة تستعمل `SUPABASE_URL` و`SUPABASE_ANON_KEY` وتحقنهما Supabase في الدوال تلقائياً. **لا** تنشئ سراً باسم يبدأ بـ `SUPABASE_` (تُرفض الأسماء المحجوزة)، ولا تضع `service_role` في أي سر؛ الدالة لا تستعمله أصلاً.
- `prayer-times` تُنشر بالأمر نفسه باسمها (انظر `EDGE_FUNCTIONS_DEPLOY.md`: تمنع وصول إحداثياتك من جهازك إلى Aladhan مباشرة).
- للتحقق: اللوحة ← **Edge Functions** ← تظهر `export-data` بحالة Active. اختبارها الكامل في الخطوة 8.

---

## 7) أي مفتاح يذهب أين

| القيمة | أين تُوضع | ملاحظة |
|---|---|---|
| `SUPABASE_URL` + المفتاح العام (`sb_publishable_…` **أو** `anon` القديم) | تطبيق الويب والهاتف **فقط** | عامّان بطبيعتهما؛ الحماية بـ RLS. أيٌّ من نوعي المفتاح يعمل في المتغير نفسه. |
| `service_role` / `secret` key | **لا مكان** | يتجاوز RLS. لا يُنسخ إلى أي ملف في المشروع ولا يُرسل لأحد. التطبيق لا يحتاجه. |
| كلمة سر القاعدة | مدير كلمات المرور فقط | تُكتب في موجّه `supabase link` ولا تُحفظ في ملف. |
| رمز الوصول `sbp_…` (Access Token) | لا تنسخه | تحفظه الأداة بعد `login`. قيمة سر `SUPABASE_ACCESS_TOKEN` في GitHub تُضاف لاحقاً فقط إذا فعّلتَ `deploy.yml`. |

**الويب** (ملف `web\.env.local` مُتجاهَل من git):

```powershell
Copy-Item web\.env.example web\.env.local
notepad web\.env.local
```

عبّئ السطرين ثم احفظ وأغلق:

```
VITE_SUPABASE_URL=https://wgqxjfkgjvarczhzotlt.supabase.co
VITE_SUPABASE_ANON_KEY=<المفتاح العام>
```

ثم `Set-Location web; npm ci; npm run dev`. **بقاء المتغيرين فارغين = وضع Demo** (بيانات في الذاكرة بلا دخول).

**الهاتف** (لا ملف؛ تُمرَّر عند التشغيل):

```powershell
flutter run --dart-define=SUPABASE_URL=https://wgqxjfkgjvarczhzotlt.supabase.co --dart-define=SUPABASE_ANON_KEY=ضع-المفتاح-العام-هنا
```

> إن لصقتَ `service_role` أو كلمة سر القاعدة في مكان ما خطأً فاعتبرها مكشوفة: **أعد توليدها** من Project Settings (API Keys / Database).

---

## 8) التحقق بعد التطبيق

### أ) فحص القاعدة (`cloud_smoke.sql`)

سكربت **للقراءة فقط** (يُشغَّل بقراءة فقط ولا يُدرج ولا يعدّل ولا يحذف):

```powershell
Get-Content -Raw -Encoding UTF8 supabase\tests\cloud_smoke.sql | Set-Clipboard
```

SQL Editor ← New query ← Ctrl+V ← Run.

- **النجاح:** جدول نتائج من صف واحد: **`CLOUD SMOKE: ok`**.
- **الفشل:** خطأ أحمر يبدأ بـ `CLOUD SMOKE FAILED (n مشكلة من m فحصاً)` ثم **قائمة كل المشكلات** (سطر لكل مشكلة، يذكر الجدول أو الهجرة المعنية). عالج كل بند ثم أعد التشغيل. أشيعها: «الدور authenticated ينقصه …» (= الخطوة 5 لم تُنفَّذ) أو «الجدول … غير موجود» (= هجرة ناقصة).
- يفحص: الجداول الـ13، RLS عليها، 4 سياسات لكل جدول، صلاحيات `authenticated`، العمودين `prayer_settings` و`prayer_venue` وقيديهما، مشغّل `updated_at`، مشغّلات `*_same_owner`، أعمدة `0013` و`0014` وقيودهما، مشغّل إنشاء الإعدادات التلقائي، Realtime، الدالة `search_ideas`، العرض الأسبوعي، وحاوية `journal-audio`. إن ظهرت ملاحظة «تُخطّي فحص حاوية journal-audio» فتحقق منها يدوياً: Storage ← الحاوية موجودة وغير عامة.

### ب) إنشاء مستخدم وقراءة صفوفه (تطبيق الويب)

1. شغّل الويب بعد ضبط `web\.env.local` وسجّل حساباً جديداً. (وبتأكيد البريد مفعّلاً: افتح الرابط الذي يصل ثم سجّل الدخول.)
2. اللوحة ← **Authentication ← Users**: يجب أن يظهر المستخدم.
3. اللوحة ← **Table Editor ← user_settings**: يجب أن يوجد له صف **تلقائياً** (`prayer_settings` فارغة = `NULL`، وهذا طبيعي: كتل الصلاة المولَّدة معطَّلة افتراضياً).
4. أنشئ مكاناً في التطبيق وأعد تحميل الصفحة: يبقى. (`places.prayer_venue` فارغة حتى تضع علامة مسجد.)

### ج) الدالة `export-data`

أسهلها من التطبيق: الإعدادات ← تصدير البيانات. أو من PowerShell (يسأل عن كلمة سر حسابك ولا يحفظها في ملف):

```powershell
& {
$URL = 'https://wgqxjfkgjvarczhzotlt.supabase.co'
$KEY = 'ضع-المفتاح-العام-هنا'
$pw  = Read-Host 'كلمة سر حسابك' -AsSecureString
$cred = [Net.NetworkCredential]::new('', $pw).Password
$login = Invoke-RestMethod -Method Post -Uri "$URL/auth/v1/token?grant_type=password" -Headers @{ apikey = $KEY } -ContentType 'application/json' -Body (@{ email = 'ضع-بريدك-هنا'; password = $cred } | ConvertTo-Json)
$out = Invoke-RestMethod -Uri "$URL/functions/v1/export-data" -Headers @{ apikey = $KEY; Authorization = "Bearer $($login.access_token)" }
$out.version; $out.tables.PSObject.Properties.Name
}
```

المتوقع: `2` ثم أسماء الجداول الثلاثة عشر (`user_settings` و`places` … `quran_tests`). صفوف مستخدمك فقط تظهر.

---

## 9) ما يُنتظر أن ينكسر أولاً، وما العمل

| ما تراه | السبب الأرجح | العمل |
|---|---|---|
| `permission denied for table …` أو الرمز `42501` من أي طلب | الخطوة 5 لم تُنفَّذ (أو جدول جديد بلا منح) | نفّذ الخطوة 5 ثم أعد `cloud_smoke.sql`. **لا** تعطّل RLS. |
| `email rate limit exceeded` أو `Email address not authorized` عند التسجيل | بريد Supabase المدمج: رسالتان/ساعة ولأعضاء مؤسستك فقط | عطّل Confirm email مؤقتاً للتجربة، أو اضبط SMTP خاصاً (الخطوة 2). |
| `Email not confirmed` عند الدخول بعد التسجيل | Confirm email مفعّل ولم يُفتح رابط التأكيد | افتح الرابط من البريد (يقود إلى **Site URL**؛ وهو `localhost` الآن فلن يعمل من الهاتف). ثم سجّل الدخول من التطبيق. أو عطّل التأكيد في التجربة. |
| الرابط في بريد التأكيد يفتح صفحة لا تعمل | **Site URL / Redirect URLs** لا تطابق عنوان تطبيقك | صحّحها في Authentication ← URL Configuration (الخطوة 2). |
| قوائم فارغة بلا خطأ بعد تسجيل الدخول | الطلب يجري بدور `anon` (لم تُمرَّر جلسة) أو يقرأ صفوفاً لمستخدم آخر؛ RLS تُخفيها | تأكد أن المستخدم مسجَّل في التطبيق. تحقق في Table Editor أن `user_id` للصف هو معرّف مستخدمك. |
| `new row violates row-level security policy` | الصف يحمل `user_id` غير مستخدمك | يجب أن يساوي `user_id` معرّف المستخدم المسجَّل (القيمة الافتراضية `auth.uid()` تكفي). لا تحاول إدراجاً باسم غيرك. |
| بداية اليوم/الأسبوع في التقارير تبدو **منزاحة** ساعات أو يوماً | المنطقة الزمنية المحفوظة `user_settings.timezone` قيمتها الافتراضية **`UTC`**، وعرض التقرير الأسبوعي يحسب الأيام بها | اضبط المنطقة الزمنية في إعدادات التطبيق (مثل `Asia/Riyadh`). الأوقات نفسها تُخزَّن بـ `timestamptz` فلا تضيع. وساعة الخادم تضعها القاعدة (`updated_at`) فلا تتأثر بساعة جهازك، لكن اضبط ساعة جهازك تلقائياً مع ذلك. |
| `export-data` يعيد **500** برمز `server_misconfigured` | الدالة لا تجد `SUPABASE_URL` أو مفتاحاً عاماً (`SUPABASE_ANON_KEY` أو `SUPABASE_PUBLISHABLE_KEYS`) | أعد نشر الدالة. إن استمر فأبلغ المدير بنص الرد. لا يمكنك ضبطها كأسرار (الأسماء `SUPABASE_*` محجوزة). |
| `export-data` يعيد **401** | أُرسل المفتاح العام كـ `Bearer` بدل **رمز جلسة المستخدم** | استعمل `access_token` من تسجيل الدخول (الخطوة 8ج)، وليس المفتاح العام. |
| فشل تطبيق `0002` بخطأ صلاحيات على `storage.objects` | سياسات حاوية الصوت على جدول يملكه Storage | (الطريقة ب) نفّذ المحتوى نفسه في SQL Editor ثم أكمل الباقي؛ وإن رُفض فأنشئ السياسات الأربع من اللوحة: Storage ← Policies على `journal-audio` بالشرط ذاته المكتوب في `0002` (أول مجلد في المسار = `auth.uid()`). ثم أعد `cloud_smoke.sql`. |
| `type "block_kind" already exists` | لُصقت `0001` مرتين | احذف المشروع وأنشئ غيره (الخطوة 4، التحذير). |
| المشروع «Paused» أو الرمز `540` | المشروع متوقف (قد تتوقف مشاريع الخطة المجانية لقلة النشاط؛ راجع صفحة خطتك الحالية في اللوحة) | أعد تشغيله من اللوحة. وراجع في صفحة خطتك ما تشمله من نسخ احتياطية، وخذ نسخة يدوية (`BACKEND_DEPLOY.md` §5) قبل أي تغيير كبير. |

أعطال المزامنة في التطبيق: **`SYNC_TROUBLESHOOTING.md`**.

---

## 10) تطبيق هجرة يدوياً وفحصها

استعمل هذا حين تضيف نسخة جديدة هجرة (مثل `0013_phase4_field.sql`) ومشروعك قائم.

1. انسخ **ملف الهجرة الجديدة وحده** (هذا أمر واحد):

```powershell
Get-Content -Raw -Encoding UTF8 supabase\migrations\0013_phase4_field.sql | Set-Clipboard
```

2. اللوحة ← **SQL Editor ← New query** ← **Ctrl+V** ← **Run**. إن ظهر تحذير عن `drop constraint` فأكّد: القيود تُعاد إنشاؤها في الملف نفسه، و`0013` آمنة عند التكرار.
3. افحص (الصق في استعلام جديد ← Run):

```sql
select table_name, column_name from information_schema.columns
where table_schema = 'public' and (table_name, column_name) in (
  ('user_settings','field_mode'), ('user_settings','field_state'), ('goals','unit'), ('goals','weekly_target_pages'),
  ('activities','pages'), ('ideas','remind_before_min'), ('ideas','group_name'))
order by 1, 2;
```

**النتيجة الصحيحة 7 صفوف.** أقل من ذلك يعني أن الهجرة لم تُطبَّق كاملة: أعد الخطوتين 1 و2. (ويفحصها `cloud_smoke.sql` أيضاً.)

إن صارت الأعمدة موجودة وبقي التطبيق يقول `PGRST204` فحدّث ذاكرة المخطط: نفّذ `notify pgrst, 'reload schema';` في SQL Editor.

> إن استعملتَ `db push` لاحقاً فسجّل ما طبّقته يدوياً أولاً:
> `npx --yes supabase migration repair --remote --status applied 0013`

### النشر التلقائي لا يعمل بلا الأسرار

سير العمل `deploy.yml` في GitHub يحتاج ثلاثة أسرار في **Repository secrets**: `SUPABASE_ACCESS_TOKEN` و`SUPABASE_PROJECT_ID` و`SUPABASE_DB_PASSWORD`. إن غاب **أيٌّ منها يُتخطّى النشر** ولا يحمرّ الرفع (يظهر إشعار `Deploy skipped`). معنى ذلك أن **الهجرات والدوال لا تصل إلى السحابة** حتى تطبّقها يدوياً: الهجرة كما أعلاه، والدوال كما في `EDGE_FUNCTIONS_DEPLOY.md`.

---

## 11) الجولة ز: تطبيق `0014` (حفظ القرآن) على مشروع قائم

> ⚠️ **هذه الخطوات تسبق أي APK أو نشر ويب** من النسخة التي فيها واجهة الحفظ. التطبيق الجديد يزامن جدولين لا وجود لهما قبل `0014`، فتتعطل المزامنة. **الترتيب: `0014` ← `cloud_smoke.sql` ← `export-data` ← ثم APK أو الويب.**

يلزم أن تكون الهجرات حتى `0013` مطبّقة (§4 و§10). خذ نسخة احتياطية أولاً (`BACKEND_DEPLOY.md` §5 أو التصدير من التطبيق).

**أ. الهجرة.** من جذر المشروع:

```powershell
Get-Content -Raw -Encoding UTF8 supabase\migrations\0014_quran.sql | Set-Clipboard
```

اللوحة ← **SQL Editor ← New query** ← **Ctrl+V** ← **Run**. إن ظهر تحذير عن `drop` فأكّد: السياسات والقيود والمشغّلات تُعاد إنشاؤها في الملف نفسه. الملف إضافي وآمن عند التكرار. النجاح: `Success. No rows returned`.

**ب. الفحص.**

```powershell
Get-Content -Raw -Encoding UTF8 supabase\tests\cloud_smoke.sql | Set-Clipboard
```

SQL Editor ← New query ← Ctrl+V ← Run. **النتيجة الصحيحة: `CLOUD SMOKE: ok`.** إن ذكرت رسالة الفشل الهجرة `0014` فأعد الخطوة أ. لا تنتقل إلى ج قبل `ok`.

**ج. أعد نشر `export-data`** كي تشمل النسخة الاحتياطية جدولي الحفظ (النسخة المنشورة قديماً تُسقطهما دون أي خطأ):

```powershell
npx --yes supabase functions deploy export-data --project-ref wgqxjfkgjvarczhzotlt --use-api --yes
```

ثم تحقق بالخطوة 8ج: تظهر `quran_segments` و`quran_tests` ضمن أسماء الجداول.

**د. الآن فقط** ابنِ الـAPK أو انشر الويب.

- إن صار التطبيق يقول `PGRST205` أو `PGRST204` والخطوات السابقة ناجحة: نفّذ `notify pgrst, 'reload schema';` في SQL Editor.
- إن استعملتَ `db push` لاحقاً فسجّل ما طبّقته يدوياً: `npx --yes supabase migration repair --remote --status applied 0014`
- إن كانت أسرار `deploy.yml` الثلاثة مضبوطة في GitHub فالدمج في `main` يطبّق الهجرة وينشر الدوال وحده: انتظر أن ينجح التشغيل، ثم نفّذ الخطوة ب، ثم د.

---

للاستفسار عن مشكلة غير مذكورة أرسل **نص رسالة الخطأ كاملاً ورقم الخطوة** (دون أي مفتاح أو كلمة سر).
