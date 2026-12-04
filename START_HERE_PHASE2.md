# يومي — المرحلة 2: ابدأ من هنا

هذه الحزمة هي **المشروع كاملاً** وهي نفسها لكل الأعضاء. دورك محدد بملف واحد:

| العضو | ملف مهمتك | الدور |
|---|---|---|
| 1 | `docs/phase2/member-1-backend.md` | الخلفية (Supabase) |
| 2 | `docs/phase2/member-2-web-a.md` | الويب أ |
| 3 | `docs/phase2/member-3-web-b.md` | الويب ب |
| 4 | `docs/phase2/member-4-mobile-a.md` | الهاتف أ |
| 5 | `docs/phase2/member-5-mobile-b.md` | الهاتف ب |

1. اقرأ **رسالتك** في `docs/phase2/MESSAGES.md` (الجزء المشترك + رسالة رقمك فقط) ثم ملف مهمتك.
2. اعمل **فقط** داخل المسارات المسموحة لك (في رسالتك وفي `OWNERSHIP.json`). وغيرها يُرفض عند الدمج.
3. شغّل ميزتك في وضع Demo (بلا مفاتيح). الويب: `cd web && npm install && npm run dev`. الهاتف: `cd mobile && flutter create --org com.yawmi --project-name yawmi --platforms android,ios . && flutter pub get && flutter run -d chrome` (أمر `flutter create` مرة واحدة فقط، ولا تسلّم مجلدي `android/` و`ios/`).
4. اكتب `DELIVERY_NOTES.md` في جذر المشروع، ثم نفّذ من الجذر: `python tools/make_delivery.py رقمك` وأرسل الملف الناتج **وحده** (`yawmi-member-N-phase2-delivery.zip`).

الموعد النهائي: **الأربعاء 16 ديسمبر 2026**.
