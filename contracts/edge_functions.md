# Edge Functions و RPC و Storage (ينفّذها العضو 1)

كلها تتطلب JWT المستخدم (`Authorization: Bearer`) عدا ما ذُكر.

## `POST /functions/v1/prayer-times`
**Body**: `{ "date": "YYYY-MM-DD", "latitude": number, "longitude": number, "method": number }`
**Response 200**: صف `prayer_cache` كاملاً (`PrayerDay`): `{ id, date, latitude, longitude, method, fajr, sunrise, dhuhr, asr, maghrib, isha, ... }` حيث الأوقات `"HH:MM"`.
- المنطق: ابحث في `prayer_cache` عن `(user_id, date, method)` بإحداثيات قريبة (< 0.05°)؛ وإلا اجلب من
  `https://api.aladhan.com/v1/timings/{DD-MM-YYYY}?latitude=&longitude=&method=` ثم احفظ وأعد.
- **Fallback للعملاء** (Demo/بلا Supabase): استدعاء Aladhan مباشرة بنفس المعاملات؛ الحقول: `data.timings.{Fajr,Sunrise,Dhuhr,Asr,Maghrib,Isha}` (انزع أي لاحقة بين قوسين).
- أخطاء: 400 معاملات ناقصة، 502 فشل المصدر.

## `POST /functions/v1/weekly-report`
**Body**: `{ "week_start": "YYYY-MM-DD" }` (تاريخ بداية الأسبوع حسب `user_settings.week_start_day`)
**Response 200**:
```json
{
  "week_start": "2026-11-14", "week_end": "2026-11-20",
  "commute_min": 0, "free_min": 0, "invested_min": 0,
  "activities_count": 0, "ideas_captured": 0, "avg_sleep_min": 0,
  "goals": [{ "goal_id": "uuid", "title": "", "domain": "reading", "target_min": 0, "done_min": 0 }],
  "by_domain": { "reading": 0, "skill": 0, "quran": 0, "study": 0, "course": 0, "other": 0 },
  "daily": [{ "date": "2026-11-14", "invested_min": 0, "sleep_min": 0, "mood": null, "energy": null }]
}
```
`commute_min`: مجموع مدد `trips` (أو `events.kind = commute` إن لم توجد رحلات). `free_min`: مجموع فراغات المحرك لا يمكن حسابها في الخادم
→ يُحسب كـ `(مجموع ساعات اليقظة − مجموع الأحداث غير الفارغة)` تقريباً؛ العميل قد يتجاهله ويحسب محلياً.
`invested_min`: مجموع `activities.duration_min` ذات `status = done`.

## `GET /functions/v1/export-data`
يعيد ملف النسخ الاحتياطي حسب `contracts/backup_format.md`: `{ "format": "yawmi-backup", "version": 2, "exported_at": "...", "tables": { "<table>": [rows...] } }` لكل الجداول الـ11 (بما فيها المحذوفة ناعماً). الإضافة في المرحلة 2: الحقلان `format` و`version`.

## RPC `search_ideas(q text) returns setof ideas`
بحث نصي على عمود `search` (tsvector، `plainto_tsquery('simple', q)`)، مرتّب بـ `ts_rank` ثم `updated_at`، مع `deleted_at is null` و RLS.

## Storage
- Bucket خاص `journal-audio`: المسار `{user_id}/{entry_id}.m4a`، سياسة: المالك فقط يقرأ/يكتب.
- يخزَّن المسار في `journal_entries.audio_path`.
