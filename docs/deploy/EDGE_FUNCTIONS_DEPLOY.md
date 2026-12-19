# نشر دوال Supabase (Edge Functions) — `prayer-times` ثم `export-data`

لمالك المشروع على ويندوز، مشروعه في `S:\trake\journy\yawmi`، ومشروع Supabase سحابي. كل أمر يُنسخ إلى **PowerShell**.

> **ما جُرِّب وما لم يُجرَّب:** جرّبتُ هنا (على Supabase CLI **3.6.0** على لينكس) أن الأوامر والرايات المذكورة موجودة وأن إعدادات المشروع تُقرأ بلا تحذير، وشغّلتُ اختبارات الدوال (`deno test`، 60 اختباراً). **لم أنشر أي دالة على مشروع حقيقي ولم أستدعِها**، فالنتائج المتوقعة أدناه مأخوذة من كود الدوال وعقدها لا من تشغيل فعلي. ولا Docker عندك، لذلك كل أمر نشر هنا بالراية `--use-api` (يجمّع الدالة على خوادم Supabase).

---

## 0) قبل البدء

1. أنجزتَ ما في `SUPABASE_CLOUD_QUICKSTART.md` حتى الخطوة 5: **المشروع مربوط** (`link`) والهجرات الاثنتا عشرة مطبّقة. الهجرة `0012` ضرورية: الدوال تعمل بصلاحيات المستخدم المسجَّل، وبدونها يفشل الجدول `prayer_cache` بـ`permission denied`.
2. كل الأوامر من **جذر المشروع**:

```powershell
Set-Location S:\trake\journy\yawmi
npx --yes supabase --version
```

3. **أداة Supabase 3.x:** أوامر الدوال (`functions deploy` و`functions list` و`secrets list`) تعمل على **المشروع المربوط** تلقائياً، ولا تحتاج `--remote`. بعكسها `db push` و`migration …` التي تستهدف القاعدة المحلية ما لم تُضف `--remote` (انظر الدليل الآخر). لمشروع غير المربوط أضف `--remote=<PROJECT_REF>`.

---

## 1) ما تفعله الدالتان

| الدالة | الطلب | لماذا |
|---|---|---|
| `prayer-times` | `POST` بـ`{ date, latitude, longitude, method }` | تجلب مواقيت الصلاة من Aladhan **من الخادم**: إحداثيات المستخدم تذهب إلى دالتك فقط، لا من هاتفه إلى طرف ثالث. وتحفظ النتيجة في `prayer_cache` (لك وحدك بحكم RLS) فلا تُعاد الجلبات للمكان نفسه (فرق < 0.05°). |
| `export-data` | `GET` | تعيد نسخة احتياطية كاملة بصلاحياتك (الجداول الأحد عشر، `version: 2`). |

الاثنتان تشترطان **رمز دخول المستخدم** (`Authorization: Bearer <access_token>`)، وإعداد `verify_jwt = true` في `supabase\config.toml` يُطبَّق عند النشر؛ **لا تضف `--no-verify-jwt`**.

---

## 2) الأسرار: لا شيء تضيفه

- كلتا الدالتين تحتاجان `SUPABASE_URL` ومفتاح API العام، وتحقنهما Supabase تلقائياً. بعد تعديل `_shared/auth.ts` تقبل الدالتان المفتاح القديم `SUPABASE_ANON_KEY` **أو** المفتاح الجديد `SUPABASE_PUBLISHABLE_KEYS` (القديم له الأولوية إن وُجد).
- Aladhan مفتوح بلا مفتاح؛ لا سرّ له.
- **لا تنشئ سراً باسم يبدأ بـ`SUPABASE_`** (محجوز). **ولا تضع `service_role`** في أي سرّ: الدالتان لا تستعملانه.
- للاطلاع على ما في مشروعك (أسماء فقط، لا قيم):

```powershell
npx --yes supabase secrets list
```

---

## 3) النشر: `prayer-times` أولاً ثم `export-data`

```powershell
npx --yes supabase functions deploy prayer-times --use-api
npx --yes supabase functions deploy export-data --use-api
```

ثم تأكد أنهما ظهرتا:

```powershell
npx --yes supabase functions list
```

يجب أن ترى `prayer-times` و`export-data` بحالة **ACTIVE**. (وفي اللوحة: **Edge Functions**.) الدالة `weekly-report` اختيارية ولا يستعملها التطبيق حالياً؛ تُنشر بالأسلوب نفسه إن أردت.

> إذا قال الأمر إنه لا يجد المشروع (`Cannot find project ref` أو ما يشبهه) فلم تنفّذ `link` بعد: `npx --yes supabase link --project-ref <PROJECT_REF>`. ولنشر إلى مشروع آخر دون ربطه: أضف `--remote=<PROJECT_REF>`.

---

## 4) التحقق: طلب حقيقي برمز مستخدم

الكتلة التالية تسجّل دخولك (كلمة السر تُسأل ولا تُحفظ) ثم تستدعي `prayer-times` مرتين، ثم `export-data`. عدّل القيم الثلاث الأولى:

```powershell
$URL = 'https://<PROJECT_REF>.supabase.co'
$KEY = '<المفتاح العام: sb_publishable_… أو anon القديم>'
$EMAIL = '<بريد حسابك>'

$pw = Read-Host 'كلمة سر حسابك' -AsSecureString
$cred = [Net.NetworkCredential]::new('', $pw).Password
$login = Invoke-RestMethod -Method Post -Uri "$URL/auth/v1/token?grant_type=password" -Headers @{ apikey = $KEY } -ContentType 'application/json' -Body (@{ email = $EMAIL; password = $cred } | ConvertTo-Json)
$H = @{ apikey = $KEY; Authorization = "Bearer $($login.access_token)" }

# prayer-times (طرق الحساب method = 3 هي الافتراضية في التطبيق). الإحداثيات هنا مثال (الرياض).
$body = @{ date = (Get-Date -Format 'yyyy-MM-dd'); latitude = 24.7136; longitude = 46.6753; method = 3 } | ConvertTo-Json
$r1 = Invoke-WebRequest -Method Post -Uri "$URL/functions/v1/prayer-times" -Headers $H -ContentType 'application/json' -Body $body -UseBasicParsing
"المحاولة 1: HTTP $($r1.StatusCode)  x-cache = $($r1.Headers['x-cache'])"
$r1.Content | ConvertFrom-Json | Format-List fajr, sunrise, dhuhr, asr, maghrib, isha
$r2 = Invoke-WebRequest -Method Post -Uri "$URL/functions/v1/prayer-times" -Headers $H -ContentType 'application/json' -Body $body -UseBasicParsing
"المحاولة 2: HTTP $($r2.StatusCode)  x-cache = $($r2.Headers['x-cache'])"

# export-data
$out = Invoke-RestMethod -Uri "$URL/functions/v1/export-data" -Headers $H
"export-data: version = $($out.version)؛ الجداول: $(($out.tables.PSObject.Properties.Name) -join ', ')"
```

**النتيجة المتوقعة** (من كود الدالة وعقدها):
- المحاولة 1: `HTTP 200` و`x-cache = miss` وستة أوقات بصيغة `HH:MM`.
- المحاولة 2: `HTTP 200` و`x-cache = hit` (قُدِّمت من `prayer_cache`).
- `export-data`: `version = 2` وأسماء الجداول الأحد عشر.
- في اللوحة: **Table Editor ← prayer_cache** يظهر فيه صف جديد باسمك.

---

## 5) كيف تعرف أن التطبيق يستعمل الدالة؟

التطبيقان (الويب والهاتف) يجلبان المواقيت بهذا الترتيب: **ذاكرة محلية ← الدالة `prayer-times` (إذا كنتَ مسجَّلاً الدخول وغير في وضع Demo) ← Aladhan مباشرة**. والانتقال إلى Aladhan المباشر يحدث عند Demo **أو عند فشل الدالة، دون أي رسالة للمستخدم** (هذا ما ينص عليه العقد). أي أنك لا ترى فرقاً في الشاشة بين الحالتين، فاعتمد على هذه العلامات:

1. **اللوحة ← Edge Functions ← `prayer-times` ← Invocations / Logs**: بعد فتح شاشة الصلاة في التطبيق (مسجَّلاً الدخول، وفي مكان جديد أو يوم جديد) يجب أن يزيد عدد الطلبات بحالة **200**. إن بقي العدد **0** والمواقيت تظهر فالتطبيق يجلبها **مباشرة من Aladhan**: إما أنك في Demo، أو لم تسجّل الدخول، أو الدالة تفشل.
2. **Table Editor ← `prayer_cache`**: يظهر صف لكل (يوم، طريقة، موقع) جُلب عبر الدالة.
3. **على الهاتف** (نسخة APK): عند فشل الدالة يطبع التطبيق `prayer-times edge function failed: …`. لرؤيته وهاتفك موصول بالحاسوب: `adb logcat -s flutter`.

> ⚠️ **للمدير:** هدف الدالة (ألا تصل الإحداثيات إلى Aladhan من الجهاز) **لا يتحقق عند فشلها**، لأن العميل يعود بصمت إلى الجلب المباشر. هذا قرار في العقد وفي الكود (ليس من هذه الجولة)؛ ولذلك التحقق من الـInvocations أعلاه مهم.

---

## 6) أعطال شائعة

| ما تراه | السبب الأرجح | العمل |
|---|---|---|
| `401` وجسمه `Invalid JWT` (من المنصة قبل وصول الدالة) | أُرسل المفتاح العام كـ`Bearer` بدل رمز دخول المستخدم، أو المستخدم غير مسجَّل | استعمل `access_token` من تسجيل الدخول (الكتلة أعلاه). في التطبيق: سجّل الدخول. |
| `401` وجسمه `unauthorized` | رمز منتهٍ أو غير صالح | سجّل الدخول من جديد. |
| `404` على `/functions/v1/…` | الدالة غير منشورة، أو الرابط لمشروع آخر | `npx --yes supabase functions list` وتأكد من `<PROJECT_REF>`. |
| `500` برمز `server_misconfigured` | لا مفتاح API متاح للدالة (لا `SUPABASE_ANON_KEY` ولا `SUPABASE_PUBLISHABLE_KEYS`) أو لا `SUPABASE_URL` | أعد النشر؛ إن استمر فأبلغ المدير مع نص الرد. لا تحاول ضبطه كسرّ (الأسماء `SUPABASE_*` محجوزة). |
| `500` برمز `internal` («تعذّر حفظ المواقيت»)، ولا تظهر `x-cache: hit` أبداً | غالباً الهجرة `0012` لم تُطبَّق فلا صلاحية على `prayer_cache` (قراءة الكاش تفشل بصمت ثم يفشل الحفظ). الدليل: اللوحة ← Edge Functions ← `prayer-times` ← **Logs** تحوي `permission denied for table prayer_cache` | `npx --yes supabase db push --remote` ثم `cloud_smoke.sql` (الدليل الآخر). |
| `400` | جسم الطلب ناقص أو غير صالح | يلزم `date` بصيغة `YYYY-MM-DD` و`latitude` و`longitude` و`method` أرقاماً. |
| `502` من `prayer-times` (`upstream_error` أو `upstream_timeout` بعد 8 ثوانٍ أو `upstream_invalid`) | تعذّر الوصول إلى Aladhan أو ردّه غير صالح | أعد المحاولة بعد قليل؛ والتطبيق يعود بنفسه للجلب المباشر. |
| الأمر يشكو من Docker | تجميع محلي | أضف `--use-api` (موجودة في كل أوامر هذا الدليل). |
| `Cannot find project ref` | لم تُنفَّذ `link` | `npx --yes supabase link --project-ref <PROJECT_REF>` |

للاستفسار أرسل **نص الخطأ كاملاً ورقم الخطوة**، دون أي مفتاح أو كلمة سر أو رمز دخول.
