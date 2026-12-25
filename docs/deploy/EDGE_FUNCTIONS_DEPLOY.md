# نشر دوال Supabase (Edge Functions) — `prayer-times` ثم `export-data`

لمالك المشروع على ويندوز، مشروعه في `S:\trake\journy\yawmi`، ومشروع Supabase سحابي. كل أمر يُنسخ إلى **PowerShell**.

> **ما جُرِّب وما لم يُجرَّب (الجولة هـ):** تحققتُ من الأوامر والرايات بـ`--help` على Supabase CLI **3.8.0** على لينكس (و`functions deploy --help` على 2.122.1)، وشغّلتُ `deno test` (68 اختباراً). **لم أنشر أي دالة على مشروع حقيقي ولم أستدعِها، ولم أشغّل PowerShell على ويندوز**؛ فالنتائج المتوقعة أدناه مأخوذة من كود الدوال ووثائق Supabase. ولا Docker عندك، لذلك كل أمر نشر هنا بالراية `--use-api` (يجمّع الدالة على خوادم Supabase).

---

## 0) قبل البدء

1. أنجزتَ ما في `SUPABASE_CLOUD_QUICKSTART.md` حتى الخطوة 5: **المشروع مربوط** (`link`) والهجرات الأربع عشرة مطبّقة (`0001`–`0014`). **بعد `0014` أعد نشر `export-data`** (`SUPABASE_CLOUD_QUICKSTART.md` §11). طبّق الهجرات **قبل** نشر الدوال. الهجرة `0012` ضرورية: الدوال تعمل بصلاحيات المستخدم المسجَّل، وبدونها يفشل الجدول `prayer_cache` بـ`permission denied`.
2. كل الأوامر من **جذر المشروع**:

```powershell
Set-Location S:\trake\journy\yawmi
npx --yes supabase --version
```

3. **أداة Supabase 3.x:** أوامر الدوال (`functions deploy` و`functions list` و`secrets list`) تعمل على **المشروع المربوط** تلقائياً، ولا تحتاج `--remote`. بعكسها `db push` و`migration …` التي تستهدف القاعدة المحلية ما لم تُضف `--remote` (انظر الدليل الآخر). ولمشروع غير مربوط أضف `--project-ref` ثم معرّفه (انظر §7).

---

## 1) ما تفعله الدالتان

| الدالة | الطلب | لماذا |
|---|---|---|
| `prayer-times` | `POST` بـ`{ date, latitude, longitude, method }` | تجلب مواقيت الصلاة من Aladhan **من الخادم**: إحداثيات المستخدم تذهب إلى دالتك فقط، لا من هاتفه إلى طرف ثالث. وتحفظ النتيجة في `prayer_cache` (لك وحدك بحكم RLS) فلا تُعاد الجلبات للمكان نفسه (فرق < 0.05°). |
| `export-data` | `GET` | تعيد نسخة احتياطية كاملة بصلاحياتك (الجداول الثلاثة عشر، `version: 2`). |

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

**نفّذ كل أمر وحده** وانتظر نهايته. `wgqxjfkgjvarczhzotlt` هو معرّف المشروع (Reference ID)؛ إن كان معرّف مشروعك غيره فضعه مكانه، **دون** `<` و`>` ودون `https://`.

```powershell
npx --yes supabase functions deploy prayer-times --project-ref wgqxjfkgjvarczhzotlt --use-api --yes
```

```powershell
npx --yes supabase functions deploy export-data --project-ref wgqxjfkgjvarczhzotlt --use-api --yes
```

ثم تأكد:

```powershell
npx --yes supabase functions list --project-ref wgqxjfkgjvarczhzotlt
```

يجب أن ترى `prayer-times` و`export-data` بحالة **ACTIVE**. (وفي اللوحة: **Edge Functions**.) الدالة `weekly-report` اختيارية (التطبيقان يحسبان التقارير محلياً)؛ تُنشر بالأسلوب نفسه إن أردت، وتحتاج أعمدة `0013`.

> في الأداة 3.x يظهر تحذير `--project-ref is deprecated and will be removed in v4`. هو تحذير لا خطأ. ومن الإصدار 4 استعمل `--remote=wgqxjfkgjvarczhzotlt` مكانه.

---

## 4) التحقق: طلب حقيقي برمز مستخدم

الكتلة التالية سكربت واحد محاط بـ`& { … }` (الصقه كاملاً من أول قوس إلى آخره كي لا يُقرأ سطر تالٍ جواباً لسؤال كلمة السر). تسجّل دخولك (كلمة السر تُسأل ولا تُحفظ) ثم تستدعي `prayer-times` مرتين، ثم `export-data`. عدّل القيم الثلاث الأولى:

```powershell
& {
$URL = 'https://wgqxjfkgjvarczhzotlt.supabase.co'
$KEY = 'ضع-المفتاح-العام-هنا'      # sb_publishable_… أو anon القديم
$EMAIL = 'ضع-بريد-حسابك-هنا'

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
}
```

**النتيجة المتوقعة** (من كود الدالة وعقدها):
- المحاولة 1: `HTTP 200` و`x-cache = miss` وستة أوقات بصيغة `HH:MM`.
- المحاولة 2: `HTTP 200` و`x-cache = hit` (قُدِّمت من `prayer_cache`).
- `export-data`: `version = 2` وأسماء الجداول الثلاثة عشر.
- في اللوحة: **Table Editor ← prayer_cache** يظهر فيه صف جديد باسمك.

---

## 5) كيف تعرف أن التطبيق يستعمل الدالة؟

**منذ الجولة هـ لا يعود التطبيق (الويب والهاتف) إلى Aladhan مباشرة عند فشل الدالة** (العقد `phase4_field.md` §7)، فلا تخرج إحداثياتك من جهازك إلى طرف ثالث. عند الفشل:

1. يستعمل المواقيت المخزّنة في `prayer_cache` **لليوم نفسه** إن وُجدت.
2. وإلا **لا تظهر كتل صلاة** لذلك اليوم، وتظهر ملاحظة تعذّر الجلب (على الهاتف: «تعذّر جلب مواقيت اليوم»). لا يُقدَّر شيء من أيام أخرى.

(الجلب المباشر من Aladhan باقٍ في وضع Demo فقط، حيث لا يوجد خادم.)

علامتان على أن الدالة تعمل:

1. **Table Editor ← `prayer_cache`**: صف بتاريخ اليوم.
2. **Edge Functions ← `prayer-times` ← Invocations**: طلب بحالة **200** بعد فتح شاشة اليوم وأنت مسجَّل الدخول.

قد لا يظهر طلب جديد إن كانت مواقيت اليوم في الذاكرة المحلية. وعند وجود مشكلة اقرأ تبويب **Logs**: كل سطر يذكر النتيجة ورمز الحالة ورمز الخطأ فقط، مثل `prayer-times: save_failed status=500 code=42501` (لا إحداثيات ولا بريد ولا رموز دخول). وعلى الهاتف الموصول بالحاسوب: `adb logcat -s flutter` يعرض `prayer-times edge function failed: …`.

---

## 6) أعطال شائعة

| ما تراه | السبب الأرجح | العمل |
|---|---|---|
| `401` وجسمه `Invalid JWT` (من المنصة قبل وصول الدالة) | أُرسل المفتاح العام كـ`Bearer` بدل رمز دخول المستخدم، أو المستخدم غير مسجَّل | استعمل `access_token` من تسجيل الدخول (الكتلة أعلاه). في التطبيق: سجّل الدخول. |
| `401` وجسمه `unauthorized` | رمز منتهٍ أو غير صالح | سجّل الدخول من جديد. |
| `404` على `/functions/v1/…` | الدالة غير منشورة، أو الرابط لمشروع آخر | `npx --yes supabase functions list` وتأكد من معرّف المشروع. |
| `500` برمز `server_misconfigured` | لا مفتاح API متاح للدالة (لا `SUPABASE_ANON_KEY` ولا `SUPABASE_PUBLISHABLE_KEYS`) أو لا `SUPABASE_URL` | أعد النشر؛ إن استمر فأبلغ المدير مع نص الرد. لا تحاول ضبطه كسرّ (الأسماء `SUPABASE_*` محجوزة). |
| `500` برمز `internal` («تعذّر حفظ المواقيت»)، ولا تظهر `x-cache: hit` أبداً | غالباً الهجرة `0012` لم تُطبَّق فلا صلاحية على `prayer_cache` (قراءة الكاش تفشل بصمت ثم يفشل الحفظ). الدليل: اللوحة ← Edge Functions ← `prayer-times` ← **Logs** تحوي `save_failed status=500 code=42501` | `npx --yes supabase db push --remote --yes` ثم `cloud_smoke.sql` (الدليل الآخر). |
| `400` | جسم الطلب ناقص أو غير صالح | يلزم `date` بصيغة `YYYY-MM-DD` و`latitude` و`longitude` و`method` أرقاماً. |
| `502` من `prayer-times` (`upstream_error` أو `upstream_timeout` بعد 8 ثوانٍ أو `upstream_invalid`) | تعذّر الوصول إلى Aladhan أو ردّه غير صالح | أعد المحاولة بعد قليل. إلى ذلك الحين يستعمل التطبيق مواقيت اليوم المخزّنة، أو لا يعرض كتل صلاة. |
| الأمر يشكو من Docker | تجميع محلي | أضف `--use-api` (موجودة في كل أوامر هذا الدليل). |
| `Cannot find project ref` | لم تُنفَّذ `link` | `npx --yes supabase link --project-ref wgqxjfkgjvarczhzotlt` |
| `540` | المشروع متوقف (Paused) | افتح اللوحة وأعد تشغيل المشروع. |

---

## 7) أخطاء وقعت للمالك

### `<` و`>` حول المعرّف

`<PROJECT_REF>` في الأدلة كان يعني «ضع قيمتك هنا». **لا تكتب القوسين**: في PowerShell الرمز `>` إعادة توجيه إلى ملف، و`<` محجوز ويعطي `The '<' operator is reserved for future use`. والمطلوب **المعرّف وحده** (20 حرفاً لاتينياً صغيراً) لا عنوان المشروع:

```text
صحيح:  --project-ref wgqxjfkgjvarczhzotlt
خطأ:   --project-ref <wgqxjfkgjvarczhzotlt>
خطأ:   --project-ref https://wgqxjfkgjvarczhzotlt.supabase.co
```

### لصق عدة أوامر دفعة واحدة

إن سأل أمرٌ سؤال تأكيد وقد لصقتَ بعده أوامر أخرى، دخل نصها في جواب السؤال **فأُلغي النشر**. انسخ **أمراً واحداً**، ونفّذه، وانتظر، ثم التالي.

### الدالة لم تُنشر («تعذّر جلب المواقيت»)

انشرها بـ`--use-api --yes` (بلا Docker وبلا سؤال تأكيد):

```powershell
npx --yes supabase functions deploy prayer-times --project-ref wgqxjfkgjvarczhzotlt --use-api --yes
```

ثم:

```powershell
npx --yes supabase functions list --project-ref wgqxjfkgjvarczhzotlt
```

لا تعتبر النشر تمّ حتى ترى `prayer-times` بحالة **ACTIVE**. ثم تحقق من الاستعمال (§5): صف في `prayer_cache`، وطلب بحالة **200** في Invocations.

إن ظهر `Access token not provided` فنفّذ `npx --yes supabase login` ثم أعد الأمر.

---

للاستفسار أرسل **نص الخطأ كاملاً ورقم الخطوة**، دون أي مفتاح أو كلمة سر أو رمز دخول.
