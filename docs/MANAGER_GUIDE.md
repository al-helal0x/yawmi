# دليل المدير

أنت المسؤول عن الأعضاء الخمسة وعن الدمج النهائي. الأعضاء لا يتواصلون، لذلك **العقود هي لغتهم الوحيدة**.

## 1) قبل التوزيع (نقطة الصفر)
1. تحقق أن الهيكل يعمل: `cd web && npm i && npm run dev` (Demo) و`cd mobile && flutter create --org com.yawmi --project-name yawmi --platforms android,ios . && flutter pub get && flutter run`.
2. (اختياري) عدّل `build/spec.py` إن أردت تغيير حقل/جدول ثم أعد التوليد: `python build/generate_contracts.py`. **لا تفعل ذلك بعد التوزيع** إلا للضرورة (انظر §4).
3. وزّع الحزم: كل عضو يستلم **حزمته فقط** (`yawmi-member-N-*.zip`). لا تعطِ أحداً حزمة غيره.

## 2) أثناء العمل
- كل عضو يعمل في Demo ولا ينتظر أحداً. لا حاجة لتنسيق بينهم.
- الطلبات الاستثنائية تصلك فقط عبر `CONTRACT_REQUEST.md` / `DEPS_REQUEST.md` في التسليم.

## 3) الدمج
```
cd yawmi                                   # الحزمة الأساسية
python tools/merge.py --dry-run ../delivery/*.zip     # يفحص حدود الملكية أولاً
python tools/merge.py ../delivery/*.zip               # يدمج
```
- `merge.py` يرفض أي ملف خارج ملكية العضو (ويكتب تقريراً)، ويحفظ ملاحظات كل عضو في `docs/deliveries/member-N/`.
- بعد الدمج: أضف الاعتماديات المطلوبة (`DEPS_REQUEST.md`) إلى `web/package.json` و`mobile/pubspec.yaml`.
- طبّق أذونات `mobile/PLATFORM_SETUP.md`.
- نفّذ `docs/INTEGRATION_CHECKLIST.md` بالترتيب: **الخلفية → الويب → الهاتف → التكامل الشامل**.

## 4) إن احتجت تغيير عقد بعد التوزيع
1. لا تعدّل الملفات المولَّدة يدوياً: عدّل `build/spec.py` وأعد التوليد.
2. أرسل لكل عضو متأثر ملف «ملاحظة تغيير» (ما تغيّر بالضبط). التغيير الآمن: **إضافة** حقل اختياري (nullable). تجنّب إعادة التسمية.
3. تذكّر أن `0001_init.sql` يُستبدل عند الدمج، وأن M1 لا يعدّله.

## 5) أين تتوقع المشاكل عند الدمج
| الخطر | المصدر | العلاج |
|---|---|---|
| اختلاف نتائج المحرك بين الويب والهاتف | M2 / M4 | شغّل `free_gaps.json` في الاثنين؛ الفرق = خطأ تفسير لـ `algorithms.md` |
| شكل ردّ `weekly-report` / `prayer-times` | M1 مقابل M2/M3/M4 | قارن بالأمثلة في `edge_functions.md` |
| مزامنة الهاتف مع RLS | M4 مقابل M1 | اختبر دفع كل جدول (ترتيب المفاتيح الأجنبية) |
| صلاحيات الهاتف (موقع/صحة/إشعارات) | M5 | `PLATFORM_SETUP.md` + جهاز حقيقي |
| تعارض أسماء مسارات | — | غير ممكن آلياً (كل مسار له مالك واحد) |

## 6) الإطلاق
Supabase (إنتاج) ← نشر `migrations/` والدوال ← نشر الويب (Vercel/Netlify/Cloudflare Pages) بمتغيرات `VITE_*` ← بناء الهاتف (APK/TestFlight) بـ `--dart-define`.

## 7) طريقة التسليم للمالك (إلزامية، دُوّنت بطلبه في 26 ديسمبر 2026)
هذا القسم يحل محل ما يخالفه أعلاه (توزيع الحزم في §1).

**لا ترسل للمالك حزم الأعضاء ولا رسائلهم.** أرسل ملف حزمة git للأساس أو الدمج وحده، ومعه الأوامر. هو يولّد حزم الأعضاء عنده من المستودع.

- المالك على Windows (CMD). المستودع `S:\trake\journy\yawmi`، والتنزيلات `D:\Downloads`.
- كل خطوة أمر من سطر واحد يبدأ بـ`cd /d`، ويربط الأوامر بـ`&&`، ومعه شرط نجاح واضح.
- أرفق ملف الحزمة واذكر اسمه. إن قال Git إنه ليس مستودعاً فالملف غير موجود بهذا الاسم: `dir D:\Downloads\<الاسم>*`.

**الخطوة 1: التطبيق والفحص** (مثال الجولة K):

    cd /d S:\trake\journy\yawmi && git pull --ff-only D:\Downloads\yawmi-round-k-base.bundle round-k-base && tools\check_all.bat

النجاح: `ALL CHECKS PASSED`.

**الخطوة 2: بعد النجاح فقط: الوسم والرفع وتوليد الحزم:**

    cd /d S:\trake\journy\yawmi && git tag phase4k-base && git push origin main phase4k-base && python tools\make_member_packs.py --tag phase4k-base --round K --members 2345 --deadline "الأربعاء 30 ديسمبر 2026"

النجاح: أربعة أسطر `member N: ... files`، والحزم في `S:\trake\journy\yawmi-phase4-packs\round-k`.

قبل إرسال الأوامر: أضف عنوان الجولة وملاحظتها و`PLATFORM_SKIP` في `tools/make_member_packs.py`، وتأكد أن وسم الأساس يحوي الدمج السابق.
