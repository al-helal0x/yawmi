# خطة العضو 5 — الهاتف ب — الأفكار والأماكن والنوم

> اقرأ بالترتيب: `RULES.md` ← هذا الملف ← `docs/ARCHITECTURE.md` ← `docs/CONVENTIONS.md` ← `contracts/` (خصوصاً `entities.md`, `routes.md`, ما يخص دورك).

## كيف تبدأ فوراً
```
cd mobile
flutter create --org com.yawmi --project-name yawmi --platforms android,ios .   # مرة واحدة محلياً (لا تُسلّم android/ ios/)
flutter pub get
flutter run          # Demo mode (بدون dart-define)
flutter analyze && flutter test
```
راجع `mobile/PLATFORM_SETUP.md` للأذونات (تضيفها محلياً للتجربة فقط).

## ما تملكه (مسارات الكتابة المسموحة)
- `mobile/lib/features/ideas/**`, `goals/**`, `journal/**`, `places/**`, `trips/**`, `sleep/**`
- `mobile/test/ideas/**`, `goals/**`, `places/**`, `trips/**`, `sleep/**`


## الملفات المطلوبة
| الملف | الوظيفة |
|---|---|
| **ideas/quick_capture_sheet.dart** | `Future<void> showQuickCaptureSheet(BuildContext)`: ورقة سفلية: حقل نص فوري (يفتح لوحة المفاتيح مباشرة)، اختيار النوع، زر ميكروفون للإملاء، حفظ → `Idea` (`status: inbox`)؛ يبقى مفتوحاً لإضافة التالي |
| ideas/voice_capture.dart | إملاء صوتي (speech_to_text، لغة `ar`) يحوّل الكلام إلى نص الفكرة (`source: voice`) |
| **ideas/share_receiver.dart** | `Future<void> initShareReceiver()`: استقبال نص/رابط مشارَك من أي تطبيق → ينشئ فكرة `source: share` (+`link_url` إن رابط) ويعرض إشعاراً سريعاً «حُفظت الفكرة» |
| ideas/ideas_page.dart, idea_detail_page.dart | قائمة بالحالات والتصفية والبحث (تصفية محلية على العنوان/النص)، التثبيت، التفاصيل والتحرير، تحويل إلى هدف، تذكير `remind_at` عبر `scheduleReminder`/`cancelReminder` (من `core/notifications/notification_service.dart`) |
| ideas/ideas_routes.dart, ideas_providers.dart, ideas_strings.dart | `ideasRoutes`: `/ideas`, `/ideas/:id` |
| **goals/suggest_for_gap.dart** | `List<Suggestion> suggestForGap({required int gapMin, required List<Goal> goals, required List<Activity> activities, required DateTime weekStart})` حسب `algorithms.md §3` + `test/goals/suggest_test.dart` (نفس حالات نسخة الويب) |
| goals/goals_page.dart, goal_form.dart, activity_log_sheet.dart | الأهداف وتقدمها الأسبوعي، تسجيل إنجاز بضغطة (`Activity`)، السجل |
| goals/goals_routes.dart, goals_providers.dart, goals_strings.dart | `goalsRoutes`: `/goals` |
| journal/journal_page.dart, journal_editor.dart, journal_routes.dart, journal_providers.dart, journal_strings.dart | يومية يومية (نص + مزاج + طاقة) وتسجيل صوتي اختياري (record) يُرفع إلى Storage `journal-audio` ويحفظ `audio_path` (في Demo: يُحفظ محلياً فقط). `journalRoutes`: `/journal` |
| **places/geofence_service.dart** | `Future<void> initGeofences()`: يراقب أماكن المستخدم (`places`) بدخول/خروج (geolocator + workmanager، بدقة منخفضة لتوفير البطارية) ويبثّ أحداث `PlaceEvent(placeId, entered/left, at)` عبر `placeEvents` Stream |
| places/places_page.dart, place_form.dart, places_routes.dart, places_providers.dart, places_strings.dart | إدارة الأماكن بخريطة OSM (flutter_map): «حدد موقعي الحالي» + اسم + نوع + نصف القطر. `placesRoutes`: `/places`. اقتراح ذكي: عند التواجد > 20 دقيقة في مكان غير معرّف → إشعار «ما اسم هذا المكان؟» |
| **trips/trip_tracker.dart** | `Future<void> initTripTracking()`: يستمع لـ `placeEvents`؛ خروج من مكان ثم دخول مكان آخر = رحلة `Trip(source: auto, from_place_id, to_place_id, started_at, ended_at, duration_min)`؛ يحترم المفتاح `tracking_enabled` في shared_preferences (الافتراضي `false`) |
| trips/trips_page.dart, trips_routes.dart, trips_providers.dart, trips_strings.dart | قائمة الرحلات + متوسط المدة لكل مسار + إضافة/تعديل يدوي. `tripsRoutes`: `/trips` |
| **sleep/health_sleep_service.dart** | `Future<void> initHealthSleepSync()`: طلب الإذن، قراءة النوم من Health Connect/HealthKit (حزمة `health`)، إنشاء/تحديث `SleepLog(source: watch)` للأيام الأخيرة (بدون تكرار: مفتاح الفريد `sleep_start`) كل مرة يُفتح التطبيق + workmanager يومياً |
| sleep/sleep_page.dart, sleep_routes.dart, sleep_providers.dart, sleep_strings.dart | عرض الليلة الأخيرة (نمت/استيقظت)، مقارنتها بوقت الفجر المخزّن، تعديل يدوي، رسم 14 يوماً (fl_chart). `sleepRoutes`: `/sleep` |

## المهام (بالترتيب)
1. [ ] `quick_capture_sheet` + `ideas_*` (الميزة المحورية: «لا تضيع الفكرة») ثم الإملاء ثم استقبال المشاركة.
2. [ ] `goals` + `suggest_for_gap` مع الاختبارات.
3. [ ] `journal`.
4. [ ] `places` + `geofence_service`.
5. [ ] `trips`.
6. [ ] `sleep` + الربط مع الساعة.
7. [ ] صقل: حالات فارغة، رفض الأذونات (رسائل واضحة بالعربية دون انهيار)، وضع داكن.

## معايير القبول
- فتح الورقة السفلية والتدوين وحفظ فكرة: أقل من 3 ثوانٍ، وتعمل **دون إنترنت**.
- كل خدمة تهيئة (`init*`) آمنة: عند رفض الإذن أو في Demo/المحاكي تنتهي بدون استثناء.
- `suggestForGap` يطابق قواعد الخوارزمية (اختبارات للحالات: فراغ 20 / 60 / 120، هدف مكتمل، بلا أهداف).
- `flutter analyze` نظيف.

## ممنوع
- تعديل `pubspec.yaml`، `router.dart`، `bootstrap.dart`، `shared/**`، `core/**` (للعضو 4)، أو `android/ ios/`.
- استدعاء Supabase مباشرة إلا رفع الصوت إلى Storage.
- كتابة `trips`/`places` بأسماء حقول غير المعرّفة في `entities.md`.
