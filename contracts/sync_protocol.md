# بروتوكول المزامنة

> قاعدة «الكتابة المتأخرة تفوز» وقاعدة الدمج في السحب أدناه **ملغاتان**: يحل محلهما `contracts/sync_v2.md`.

## القواعد العامة
- معرّف الصف `id` (UUID v4) يُولَّد عند العميل. `user_id` يملؤه الخادم (`default auth.uid()`).
- `updated_at` يضبطه **الخادم** (trigger). الكتابة المتأخرة تفوز (last-write-wins).
- الحذف ناعم: `deleted_at = now()`. لا `DELETE` من العملاء أبداً.
- RLS: كل جدول `user_id = auth.uid()`.

## الويب
- قراءة/كتابة مباشرة عبر `useTable.ts`، وRealtime (`subscribeRealtime`) يُبطل الكاش عند أي تغيير.

## الهاتف (محرك المزامنة — M4)
1. **التخزين المحلي**: SQLite، جدول لكل كيان بعمود `json` + أعمدة `id, updated_at, deleted_at, dirty` (أو ما يراه M4 ملائماً داخلياً، شرط تحقق واجهة `Repo<T>`).
2. **الكتابة المحلية**: `upsert` يضع `dirty=1` ويحدّث `updated_at` محلياً.
3. **الدفع (Push)**: لكل جدول في `kSyncTables` (بهذا الترتيب لاحترام المفاتيح الأجنبية): أرسل الصفوف `dirty=1` عبر `upsert(onConflict: id)`؛ عند النجاح ضع `dirty=0` وخزّن النسخة المرجعة.
4. **السحب (Pull)**: `select * where updated_at > lastPulledAt[table] order by updated_at` ثم دمج: إن كان المحلي `dirty=1` وأحدث (`updated_at` محلي > البعيد) فاحتفظ به، وإلا اكتب البعيد.
5. **المشغّلات**: عند الإقلاع، عند عودة الاتصال، كل 15 دقيقة (workmanager)، وبعد كل كتابة (debounce 2 ثانية). بالإضافة إلى اشتراك Realtime أثناء الواجهة المفتوحة.
6. **الحالة**: `syncStatusProvider` (idle / syncing / offline / error) يُعرض كأيقونة صغيرة في `AppShell`.
7. في **وضع Demo** لا مزامنة (المحرك لا يعمل).
