# خطة العضو 2 — الويب أ — الهيكل والجدول والصلاة

> اقرأ بالترتيب: `RULES.md` ← هذا الملف ← `docs/ARCHITECTURE.md` ← `docs/CONVENTIONS.md` ← `contracts/` (خصوصاً `entities.md`, `routes.md`, ما يخص دورك).

## كيف تبدأ فوراً
```
cd web
npm install
npm run dev          # Demo mode تلقائياً (بدون .env)
npm run typecheck && npm test
```

## ما تملكه (مسارات الكتابة المسموحة)
- `web/src/app/App.tsx`, `providers.tsx`, `layout/**` (الـ `router.tsx` للمدير)
- `web/src/features/auth/**`, `schedule/**`, `prayer/**`, `settings/**`
- `web/public/**` (الأيقونات `icon-192.png`, `icon-512.png`)


## الملفات المطلوبة
| الملف | الوظيفة |
|---|---|
| `app/App.tsx` | `<Providers><RouterProvider router={router}/></Providers>` |
| `app/providers.tsx` | `QueryClientProvider` + استدعاء `subscribeRealtime(qc, TABLES)` عند وجود جلسة |
| `app/layout/AppShell.tsx` | الهيكل: `Sidebar` (شاشات كبيرة) / `BottomBar` (صغيرة)، `<Outlet/>`، ويركّب `<QuickCaptureHost/>` من `@/features/ideas/QuickCapture` |
| `app/layout/Sidebar.tsx`, `BottomBar.tsx` | التنقل حسب `contracts/routes.md`، مع تمييز الصفحة الحالية |
| `features/auth/useAuth.ts` | `{ session, user, loading, signIn, signUp, signOut }`؛ في Demo: مستخدم وهمي ثابت |
| `features/auth/RequireAuth.tsx` | يمنع غير المسجّلين → `/login`؛ يمرّر دائماً في Demo؛ إن لم يكن للمستخدم `user_settings` أو بلا موقع → `/onboarding` |
| `features/auth/LoginPage.tsx`, `routes.tsx` | تسجيل/إنشاء حساب (بريد+كلمة مرور)، يصدّر `authRoutes` |
| `features/settings/OnboardingPage.tsx` | معالج: الاسم، المدينة/الإحداثيات (زر «حدد موقعي» عبر geolocation + إدخال يدوي)، طريقة حساب الصلاة، المنطقة الزمنية، بداية الأسبوع (افتراضي السبت)، النوم بعد العشاء، هامش الأمان |
| `features/settings/SettingsPage.tsx`, `routes.tsx` | تعديل `user_settings` + تصدير البيانات (استدعاء `export-data`) + تسجيل الخروج، يصدّر `settingsRoutes` |
| `features/prayer/usePrayerTimes.ts` | `usePrayerTimes(dateISO): { data: PrayerDay \| undefined, isLoading }` — استدعاء `prayer-times`، وفي Demo/عند الفشل: Aladhan مباشرة (انظر العقد) + كاش في الذاكرة |
| `features/prayer/PrayerStrip.tsx` | شريط أوقات الصلاة الخمس + الصلاة القادمة والمتبقي لها |
| `features/schedule/engine/resolveRoutines.ts` | `resolveDay(dateISO, routines, events, prayer, settings): ResolvedBlock[]` حسب `contracts/algorithms.md` |
| `features/schedule/engine/computeGaps.ts` | `computeGaps(blocks, dayStart, dayEnd, safetyMarginPct, minGapMin?): Gap[]` |
| `features/schedule/engine/engine.test.ts` | اختبارات vitest تشمل `contracts/test_vectors/free_gaps.json` + حالات: عبور منتصف الليل، حدث استثناء، `skipped`، تداخل |
| `features/schedule/hooks.ts` | `useDay(dateISO)` يجمع routines+events+prayer+settings ويعيد `{ blocks, gaps, prayer }` |
| `features/schedule/TodayPage.tsx` | خط زمني لليوم بألوان `BLOCK_KIND_COLORS`، شريط الصلاة، الفراغات كبطاقات «فراغ X دقيقة» تحوي اقتراحات `suggestForGap` (من `@/features/goals/suggest`) وزر «ابدأ» ينشئ `activities` (`status: done`, `started_at`, `duration_min`, `goal_id`) |
| `features/schedule/WeekPage.tsx` | شبكة 7 أيام (تبدأ من `week_start_day`) + إجمالي الفراغ/المواصلات لكل يوم |
| `features/schedule/RoutinesPage.tsx`, `RoutineForm.tsx` | إدارة قوالب الروتين: تحرير كل حقول `routines` (بما فيها الصلاة النسبية وبعد السابق)، نسخ يوم لآخر، تفعيل/تعطيل، ترتيب بالسحب (`sort_order`) |
| `features/schedule/EventForm.tsx` | حدث ليوم محدد/استثناء (`events`) + تعيين `status` (planned/done/skipped) |
| `features/schedule/routes.tsx` | يصدّر `scheduleRoutes`: `/today`, `/week`, `/routines` |
| `*/strings.ts` | كل النصوص العربية |

## المهام (بالترتيب)
1. [ ] `strings.ts` + `useAuth` + `RequireAuth` + `AppShell` + التنقل (الأساس الذي يبني عليه الكل).
2. [ ] المحرك (`resolveDay`, `computeGaps`) **مع اختباراته أولاً** — هو قلب التطبيق ويجب أن يطابق نسخة الهاتف.
3. [ ] `usePrayerTimes` + `PrayerStrip`.
4. [ ] `RoutinesPage/RoutineForm` ثم `TodayPage` ثم `WeekPage` ثم `EventForm`.
5. [ ] Onboarding + Settings + تصدير البيانات.
6. [ ] صقل: حالات فارغة، تحميل، أخطاء، تجاوب (جوال/لوحي/حاسوب)، وضع PWA.

## معايير القبول
- في Demo: أدخل روتين الأحد من `free_gaps.json` يدوياً → يظهر الخط الزمني والفراغات **كما في `expected_*`**.
- تغيير موقع المستخدم/طريقة الحساب يحدّث الأوقات والكتل المرتبطة بالصلاة.
- اختبارات المحرك تنجح، `npm run typecheck` نظيف.
- الواجهة تعمل بلا أخطاء حتى وكل ميزات الزملاء ما زالت stubs.

## ممنوع
- كتابة كود تقترح الأنشطة بنفسك: استدعِ `suggestForGap` فقط (يملكه العضو 3؛ الـ stub يعيد `[]` فعامل ذلك كحالة طبيعية).
- تعديل `router.tsx` أو `shared/**`.
