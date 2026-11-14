# خطة العضو 3 — الويب ب — الأفكار والأهداف والتقارير

> اقرأ بالترتيب: `RULES.md` ← هذا الملف ← `docs/ARCHITECTURE.md` ← `docs/CONVENTIONS.md` ← `contracts/` (خصوصاً `entities.md`, `routes.md`, ما يخص دورك).

## كيف تبدأ فوراً
```
cd web
npm install
npm run dev          # Demo mode تلقائياً (بدون .env)
npm run typecheck && npm test
```
ميزتك تعمل مستقلة عن بقية الويب: افتح مساراتك مباشرة (`/ideas`, `/goals`, …).

## ما تملكه (مسارات الكتابة المسموحة)
- `web/src/features/ideas/**`, `goals/**`, `journal/**`, `reports/**`, `places/**`, `sleep/**`


## الملفات المطلوبة
| الملف | الوظيفة |
|---|---|
| **ideas/QuickCapture.tsx** | `export function QuickCaptureHost()`: زر عائم + اختصار `Ctrl/Cmd+K` يفتح نافذة التقاط سريع (عنوان، نوع، ملاحظة اختيارية، وسوم)، حفظ بـ Enter، يبقى مفتوحاً لإضافة التالي (`Ctrl+Enter` للإغلاق). الحقل `source = 'typed'` |
| ideas/IdeasPage.tsx | قائمة بحسب `status` (وارد/قيد العمل/منجز/مؤرشف) + تصفية بالنوع والوسوم + بحث عبر RPC `search_ideas` + تثبيت (`pinned`) + أولوية |
| ideas/IdeaCard.tsx, IdeaDetailPage.tsx | بطاقة؛ صفحة تفاصيل/تحرير (`body`, `link_url`, `remind_at`, `meta` — للكتب: `meta.author`, `meta.pages`) + تحويل الفكرة إلى **هدف** (ينشئ `goals` ويربطه `meta.goal_id`) |
| ideas/hooks.ts, strings.ts, routes.tsx | `ideasRoutes`: `/ideas`, `/ideas/:id` |
| **goals/suggest.ts** | `suggestForGap(i): Suggestion[]` حسب `contracts/algorithms.md` §3 + اختبارات `suggest.test.ts` |
| goals/GoalsPage.tsx, GoalForm.tsx | قائمة الأهداف مع شريط تقدم أسبوعي (هدف مقابل المنجز)، إنشاء/تعديل/أرشفة |
| goals/ActivityLog.tsx | سجل الأنشطة وإضافة إنجاز يدوي (`activities`) وتعديله، مجمّع بالأيام |
| goals/routes.tsx | `goalsRoutes`: `/goals` |
| journal/JournalPage.tsx, JournalEditor.tsx | تقويم شهري + محرر اليومية (`body`, `mood` 1–5, `energy` 1–5)، يومية واحدة لكل `entry_date` (تحرير إن وُجدت)، تحميل مرفق صوتي اختياري إلى bucket `journal-audio` |
| journal/routes.tsx | `journalRoutes`: `/journal` |
| reports/ReportsPage.tsx + charts/*.tsx | استدعاء `weekly-report` وعرض: أعمدة الإنجاز لكل مجال، حلقة تقدم الأهداف، خط النوم اليومي، مزاج/طاقة، ومقارنة بالأسبوع السابق (recharts). Demo: احسب محلياً من `activities`/`sleep_logs` |
| reports/routes.tsx | `reportsRoutes`: `/reports` |
| places/PlacesPage.tsx, PlaceForm.tsx | خريطة Leaflet (OpenStreetMap) لتعريف الأماكن (`places`): النقر على الخريطة يحدد الإحداثيات، الاسم، النوع، نصف القطر |
| places/TripsList.tsx | قائمة الرحلات (`trips`) مع المدة الفعلية ومتوسط كل مسار (من→إلى) + إضافة رحلة يدوية |
| places/routes.tsx | `placesRoutes`: `/places` (تبويبان: الأماكن، الرحلات) |
| sleep/SleepPage.tsx, SleepForm.tsx | قائمة النوم الأخير، إدخال يدوي (`sleep_logs`, `source: 'manual'`)، رسم المدة والانتظام |
| sleep/routes.tsx | `sleepRoutes`: `/sleep` |
| */hooks.ts, strings.ts | منطق الوصول للبيانات والنصوص العربية |

## المهام (بالترتيب)
1. [ ] `ideas` كاملة (QuickCapture أولاً — الميزة المحورية في الطلب: «لا تضيع الفكرة»).
2. [ ] `goals` + `suggest.ts` مع اختباراته.
3. [ ] `journal`.
4. [ ] `places` (خريطة + رحلات) ثم `sleep`.
5. [ ] `reports` (آخر شيء لأنه يعتمد على بقية البيانات).
6. [ ] صقل: حالات فارغة، تحميل، أخطاء، تجاوب.

## معايير القبول
- في أي صفحة: `Ctrl+K` → اكتب → Enter → الفكرة في `/ideas` خلال أقل من ثانية.
- `suggestForGap` يعطي نتائج مطابقة لقواعد `algorithms.md §3` (اختبارات تغطي: فراغ 20 / 60 / 120 دقيقة، هدف مكتمل، لا أهداف).
- كل صفحاتك تعمل في Demo بلا خطأ، و`npm run typecheck` نظيف.

## ممنوع
- كتابة الاستدعاءات لـ supabase مباشرة إلا: `search_ideas` (RPC)، `weekly-report` (Function)، ورفع الصوت إلى Storage.
- لمس `AppShell`/`router`: تعتمد فقط على أن `AppShell` سيركّب `QuickCaptureHost`.
