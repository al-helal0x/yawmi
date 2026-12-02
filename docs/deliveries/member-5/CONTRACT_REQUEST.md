# CONTRACT_REQUEST — العضو 5 (طلب اختياري، لا يمنع الدمج)

**الموضوع**: ربط مهام الخلفية. `workmanager` يقبل dispatcher واحداً فقط وهو عند العضو 4 (`core/sync`)، لذلك لم أهيّئه.
أصدّرتُ نقطتي دخول؛ وإن أراد المدير/العضو 4 تفعيل الخلفية فليضف في الـ dispatcher (بعد `bootstrapRepos()`):

| اسم المهمة المقترح | الاستدعاء | الملف |
|---|---|---|
| `yawmi.geofence.check` | `await initTripTracking(); await runGeofenceCheckOnce();` | `features/places/geofence_service.dart`, `features/trips/trip_tracker.dart` |
| `yawmi.sleep.sync` | `await runHealthSleepSyncOnce();` | `features/sleep/health_sleep_service.dart` |

الحالة بين التشغيلات محفوظة في `shared_preferences` (`geofence_inside`, `trip_pending_left`) فتعمل من isolate جديد.
لا تغيير مطلوب في العقود نفسها.
