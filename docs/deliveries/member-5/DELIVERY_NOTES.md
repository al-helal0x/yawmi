# DELIVERY_NOTES — العضو 5 (الهاتف ب)

## ما أُنجز (كل الملفات المملوكة بنفس التواقيع الحرفية)
| الميزة | الملفات الرئيسية | الحالة |
|---|---|---|
| الأفكار | `ideas/quick_capture_sheet.dart` (`showQuickCaptureSheet`), `voice_capture.dart`, `share_receiver.dart` (`initShareReceiver`), `ideas_page`, `idea_detail_page`, routes (`/ideas`, `/ideas/:id`) | مكتمل |
| الأهداف | `goals/suggest_for_gap.dart` (`suggestForGap` حسب `algorithms.md §3`), `goals_page`, `goal_form`, `activity_log_sheet`, `/goals` | مكتمل |
| اليوميات | `journal/*` + تسجيل صوتي (`journal_audio.dart`) يُرفع إلى `journal-audio/{user_id}/{entry_id}.m4a`؛ في Demo/بلا اتصال يبقى محلياً ويُعاد رفعه لاحقاً | مكتمل |
| الأماكن | `places/geofence_service.dart` (`initGeofences`, `placeEvents`), `places_page` (flutter_map/OSM), `place_form`, اقتراح «ما اسم هذا المكان؟» بعد 20 دقيقة | مكتمل |
| الرحلات | `trips/trip_tracker.dart` (`initTripTracking`, مفتاح `tracking_enabled` الافتراضي `false`), `trips_page` (متوسط لكل مسار + إضافة/تعديل يدوي), `/trips` | مكتمل |
| النوم | `sleep/health_sleep_service.dart` (`initHealthSleepSync`), `sleep_page` (الليلة الأخيرة، مقارنة بالفجر، رسم 14 يوماً، تعديل يدوي) | مكتمل |

نصوص الواجهة كلها عربية داخل ملفات `*_strings.dart`. الألوان من `ColorScheme` (تعمل في الوضع الداكن) عدا لون العلامة على الخريطة. لا أستدعي Supabase إلا لرفع الصوت.

## كيف تُشغَّل
```
cd mobile && flutter create --org com.yawmi --project-name yawmi --platforms android,ios . && flutter pub get
flutter run                 # Demo (ذاكرة، بلا مفاتيح)
flutter analyze && flutter test
```
- الإضافة السريعة: الزر العائم في `AppShell` (العضو 4) يستدعي `showQuickCaptureSheet(context)`. تحفظ محلياً فقط (لا شبكة) وتبقى مفتوحة للفكرة التالية.
- في Demo/المحاكي: كل `init*` تنتهي بسلام (تلتقط الاستثناءات ولا تطلب أذونات عند الإقلاع).

## ما تحققتُ منه وما لم أتحقق منه (بصدق)
- **نُفِّذ فعلاً**: منطق Dart النقي (suggestForGap، تحليل نص الفكرة/المشاركة والتصفية، تقدم الأهداف، آلة حالة الجيوفنس، بناء الرحلات وإحصاءات المسارات، دمج جلسات النوم وخطة المزامنة بلا تكرار) شُغّل على Dart SDK 3.14 مع بدائل محلية لـ `uuid` و`flutter_test`: **55 اختباراً ناجحاً** (suggest 12، goal_progress 4، idea_text 12، geofence 8، trips 7، sleep 12)، و`dart analyze` نظيف على ملفات المنطق، وفحص الصياغة ناجح على كل ملفات Dart التي أملكها.
- **لم يُنفَّذ** (لا يتوفر Flutter SDK في بيئتي): `flutter analyze` و`flutter test` الحقيقيان وتشغيل الواجهات. كُتبت الواجهات مقابل واجهات الحزم في `pubspec.yaml` دون تجربة، لذا **يُرجى تشغيل `flutter analyze && flutter test` عند الدمج**. اختبار الواجهة `test/ideas/quick_capture_test.dart` لم يُشغَّل أيضاً.
- افتراضات على واجهات الحزم يجب أن يؤكدها `flutter analyze`: `health ^10.2` (`configure()` ثم `getHealthDataFromTypes` بمعاملات مسماة)، `receive_sharing_intent ^1.8` (`ReceiveSharingIntent.instance`, `SharedMediaType.text/url`)، `speech_to_text ^7`، `fl_chart ^0.69`، `flutter_map ^7`.
- لم أقس زمن «أقل من 3 ثوانٍ» على جهاز؛ التصميم يضمنه بأن الحفظ محلي بلا أي استدعاء شبكة.

## قرارات حيث لم يكفِ العقد (RULES §1: الحل الأبسط)
1. **تقريب `suggestForGap`**: أقرب 5 دقائق لكن لا يتجاوز الفراغ (فراغ 18 → 15 لا 20). التعادل: الأقدم نشاطاً، وهدف بلا أي نشاط يُعدّ الأقدم. يُرجى مطابقة نسخة الويب (العضو 3) إن اختلف التقريب.
2. **workmanager**: لا أستدعي `Workmanager().initialize` لأن للحزمة dispatcher واحداً عند العضو 4. أصدّرتُ `runGeofenceCheckOnce()` و`runHealthSleepSyncOnce()` للربط (انظر `CONTRACT_REQUEST.md`). بدونهما يعمل الجيوفنس ومزامنة النوم عند فتح التطبيق/استخدامه فقط.
3. **الجيوفنس**: مواقع منخفضة الدقة (`distanceFilter` 100 م) مع هامش 30 م عند الخروج لمنع التذبذب. لا يطلب إذن الموقع عند الإقلاع؛ يُطلب من «حدد موقعي الحالي» أو عند تفعيل تتبع الرحلات.
4. **إشعار «حُفظت الفكرة»** بعد المشاركة: عبر `scheduleReminder` بعد ثانية (لا يوجد API «إشعار فوري» في العقد).
5. **صندوق الأفكار**: «الكل» يخفي المؤرشف (له شريحته). أول سطر عنوان والباقي نص؛ عنوان أطول من 80 حرفاً يُقتطع ويُحفظ النص كاملاً في `body`.
6. **تحويل فكرة إلى هدف**: ينشئ `Goal` (كتاب→قراءة، مهارة→مهارة، غير ذلك→أخرى)، ويجعل الفكرة `active` ويحفظ `meta.goal_id`.
7. **النوم**: تُدمج مقاطع الساعة إن كانت الفجوة ≤ 60 د؛ تُهمل الجلسات < 30 د أو > 16 س. المفتاح الفريد `sleep_start` (للدقيقة). سجل يدوي يغطي ≥ 50% من الليلة لا يُنسخ. الليلة تُنسب ليوم الاستيقاظ. iOS يقرأ `SLEEP_ASLEEP` وأندرويد `SLEEP_SESSION`.
8. **الأذونات** (يضيفها المدير حسب `PLATFORM_SETUP.md`): الموقع (+الخلفية)، الميكروفون والتعرف على الكلام، Health/Sleep، intent `ACTION_SEND`. عند الرفض تظهر رسائل عربية بلا انهيار.
9. لا اختبارات في `test/journal` لأن المسار غير مملوك لي في `OWNERSHIP.json`.
