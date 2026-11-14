# المعمارية

```
 ┌────────────── Web (React+Vite+TS+Tailwind, PWA) ──────────────┐   ┌──── Mobile (Flutter) ────┐
 │ features/*  →  shared/lib/useTable.ts (react-query)           │   │ features/* → repoOf<T>() │
 └───────────────────────────┬───────────────────────────────────┘   │ SQLite + SyncEngine (M4) │
                             │ supabase-js                           └─────────────┬────────────┘
                             ▼                                                     ▼ supabase_flutter
                     ┌────────────── Supabase ──────────────┐
                     │ Postgres (11 tables, RLS, realtime)   │
                     │ Auth · Storage(journal-audio)         │
                     │ Edge: prayer-times, weekly-report,    │
                     │       export-data · RPC search_ideas  │
                     └───────────────────────────────────────┘
```

## قرارات ثابتة
1. **مصدر الحقيقة** واحد: `build/spec.py` → يولّد `schema.sql` و TS و Dart. لا أحد يعدّل الملفات المولَّدة.
2. **كل الصفوف** لها `id (uuid من العميل)`, `user_id`, `created_at`, `updated_at`, `deleted_at` (حذف ناعم).
3. **المزامنة**: آخر كاتب يفوز بحسب `updated_at` (يضبطه الخادم عند التحديث). التفاصيل: `contracts/sync_protocol.md`.
4. **الهاتف أولاً دون إنترنت** (SQLite محلي)؛ **الويب** متصل مباشرة بـ Supabase مع Realtime.
5. **وضع العرض (Demo)**: بلا مفاتيح Supabase يعمل كل شيء بالذاكرة ودون تسجيل دخول — هذا ما يسمح لكل عضو بالعمل منفرداً.
6. **التوقيت**: المحرك يعمل بتوقيت الجهاز المحلي؛ المواقيت نصوص `HH:MM`.
7. **اللغة**: العربية فقط، RTL، وكل نص واجهة داخل ملف `strings` الخاص بالميزة (لا نصوص صلبة داخل الواجهات).
