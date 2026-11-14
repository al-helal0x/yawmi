# DELIVERY_NOTES — العضو 2 (الويب أ)

## ما أُنجز (كل ما في خطتي)
- **الهيكل**: `App`, `providers` (QueryClient + `subscribeRealtime` عند وجود جلسة), `AppShell` (Sidebar ≥ md / BottomBar < md + «المزيد»), `ErrorBoundary`, تركيب `<QuickCaptureHost/>`.
- **الدخول**: `useAuth`, `RequireAuth` (Demo يمرّر دائماً؛ غير مسجّل → `/login`؛ بلا `user_settings`/موقع → `/onboarding`), `LoginPage` (دخول/تسجيل، أخطاء بالعربية).
- **المحرك**: `resolveDay` و`computeGaps` (+ `dayBounds`, `buildDay`, `buildTimeline`, `gapRemaining`). ينجح في `contracts/test_vectors/free_gaps.json` (الكتل والفجوتان 18/234 دقيقة).
- **الصلاة**: `usePrayerTimes` (Edge Function ثم Aladhan مباشرة عند الفشل/Demo + كاش ذاكرة)، `PrayerStrip` (الصلاة القادمة والمتبقي).
- **الجدول**: `TodayPage` (خط زمني، شريط اليوم، فراغات مع `suggestForGap` وزر «ابدأ» ينشئ `activities` بـ status=done، مواصلات قابلة للاستثمار عبر `companion_goal_id`، تعديل لهذا اليوم/تخطّي اليوم)، `WeekPage`, `RoutinesPage` (تبويب لكل يوم، سحب + أسهم، تفعيل/تعطيل، حذف ناعم، نسخ يوم)، `RoutineForm`, `EventForm`.
- **الإعدادات**: `OnboardingPage` (4 خطوات، «حدد موقعي»), `SettingsPage`, تصدير البيانات (`export-data`؛ في Demo يصدّر ما في الذاكرة), تسجيل الخروج.
- **PWA**: `icon-192.png`, `icon-512.png`.

## كيف تُشغَّل
```
cd web && npm install && npm run dev      # Demo تلقائياً
npm run typecheck && npm test
```
في Demo: صفحة `/routines` ← أدخل روتين الأحد ← `/today?date=2026-11-15`. (يتطلب إنترنت لجلب Aladhan.)

## ما تحقّقت منه فعلاً
- `npm run typecheck` نظيف، `vitest`: **69 اختباراً** تنجح تحت مناطق زمنية مختلفة (الرياض/نيويورك/UTC...)، `npm run build` ينجح.
- اختبار متصفح (Playwright، Demo، Aladhan مُحاكى بأوقات المتجه): أدخلتُ روتين الأحد الخمسة **من الواجهة** فظهرت الكتل (05:30→15:30) والفراغان 05:10–05:30 (المتاح 18) و15:30–19:50 (المتاح 3س54د = 234) مطابقةً لـ `expected_*`. جرّبت أيضاً: إعادة الترتيب، نسخ يوم، تخطّي كتلة، إضافة حدث، الأسبوع، التجاوب على 390px.

## لم أستطع التحقق منه (بلا خلفية/زملاء)
- الدخول والـ onboarding والـ realtime وEdge Functions على **Supabase حقيقي** (الكود مكتوب وفق العقد لكنه لم يُجرَّب).
- زر «ابدأ» مع `suggestForGap` الحقيقي (الـ stub يعيد `[]`)، وبطاقة مواصلات الاستثمار (تحتاج أهدافاً من العضو 3). المنطق مغطى جزئياً ولم يُختبر بصرياً.
- خط Tajawal يُحمَّل من Google Fonts (بيئتي بلا إنترنت)، وأوقات الصلاة الحقيقية تحتاج وصولاً إلى Aladhan.

## قرارات في نقاط غير محسومة في العقد (للمطابقة مع نسخة الهاتف M4)
1. `after_previous` يتسلسل على الروتين السابق حسب `sort_order` **حتى لو حُجب** باستثناء، فلا تتحرك الكتل التالية.
2. روتين غير صالح (وقت/صلاة/مدة ناقصة، أو `after_previous` بلا سابق) يُتجاهل بلا خطأ.
3. الحدث يُنسب لليوم حسب **تاريخ بدايته المحلي**؛ كتل الروتين العابرة لمنتصف الليل لا تُنقل لليوم التالي.
4. الحدث العادي بحالة `skipped` (غير الاستثناء) يُضاف كما في العقد، أي يشغل وقته؛ فقط استثناء `skipped` يحجب كتلة روتينه ولا يضيف شيئاً.
5. كل الكتل (بما فيها `free`, `sleep`, `commute`) تشغل الوقت في `computeGaps`.
6. بلا أوقات صلاة: الكتل المرتبطة بالصلاة تُتجاهل والنافذة 05:00–22:00 (`FALLBACK_DAY_START/END`) مع تنبيه ظاهر.
7. موقع احتياطي في Demo/قبل الإعداد: مكة المكرمة، الطريقة 3.
8. «ابدأ» يسجّل النشاط بـ `started_at = الآن`؛ تظهر الاقتراحات لليوم الحالي فقط، وفي فراغ جارٍ يُحسب المتبقي منه.
9. `gapMin` المرسل لـ `suggestForGap` هو `usableMinutes` (بعد هامش الأمان).

## انحرافات بسيطة عن التواقيع (توسيع متوافق)
- `useAuth().user` قد يكون `null` عند عدم تسجيل الدخول (كان الـ stub غير nullable)، و`session` من نوع `Session | null`، و`signUp` تعيد `{ needsConfirmation }`.
- `PrayerStrip` تقبل `dateISO?` اختيارياً؛ `useDay` تعيد حقولاً إضافية (`dayStart`, `dayEnd`, `settings`, `isLoading`, `prayerUnavailable`) فوق `{ blocks, gaps, prayer }`.
- ملفات جديدة داخل مجلداتي: `auth/strings.ts`, `layout/{nav,strings,ErrorBoundary}`, `schedule/{dates,format,Modal,formControls,CopyDayModal,routineDraft,eventDraft}`, `schedule/engine/buildDay.ts`, `prayer/{prayerApi,nextPrayer}`, `settings/{useSettings,settingsDraft,SettingsFields}` وملفات الاختبار.

## ملاحظات للدمج
- `/routines` غير موجود في الشريط الجانبي (العقد لا يذكره)؛ الوصول إليه من أزرار «إدارة الروتين» في اليوم والأسبوع.
- شريط التنقل السفلي على الجوال `z-50` وارتفاعه ~56px: يجب أن يضع العضو 3 زر `QuickCaptureHost` العائم فوقه (مثلاً `bottom-20 md:bottom-6`)، وإلا تغطيه الشريط. `<main>` له `pb-24` على الجوال.
- المنطقة الزمنية في الإعدادات للتوثيق؛ المحرك يعمل بتوقيت الجهاز (حسب `ARCHITECTURE.md`). لا وضع داكن بعد (`theme` يُحفظ فقط).

## DEPS_REQUEST / CONTRACT_REQUEST
لا حاجة: لم أضف اعتماديات ولا طلبت تغيير عقود.
