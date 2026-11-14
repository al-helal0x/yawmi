# إعداد المنصات (لا تُسلَّم مجلدات android/ و ios/)

للتشغيل محلياً داخل مجلد mobile/:

```
flutter create --org com.yawmi --project-name yawmi --platforms android,ios .
flutter pub get
flutter run --dart-define=SUPABASE_URL= --dart-define=SUPABASE_ANON_KEY=
```
> اترك المتغيرين فارغين لتشغيل **وضع العرض (Demo)**: بيانات في الذاكرة بدون تسجيل دخول.

المدير فقط يضيف الأذونات التالية عند الدمج (الأعضاء لا يعدّلون android/ ios/):

**Android (AndroidManifest.xml):** `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `ACCESS_BACKGROUND_LOCATION`,
`POST_NOTIFICATIONS`, `SCHEDULE_EXACT_ALARM`, `RECORD_AUDIO`, `ACTIVITY_RECOGNITION`,
`health.READ_SLEEP` (Health Connect) + intent-filter `ACTION_SEND` (text/plain) لاستقبال المشاركة.

**iOS (Info.plist):** `NSLocationWhenInUseUsageDescription`, `NSLocationAlwaysAndWhenInUseUsageDescription`,
`NSMicrophoneUsageDescription`, `NSSpeechRecognitionUsageDescription`, `NSHealthShareUsageDescription`
+ قدرات HealthKit و Background Modes (location).
