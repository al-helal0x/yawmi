Overlay = ملفات الأعضاء 1-5 (المرحلة 2) المدموجة بعد فحص الملكية (0 مرفوض).
ضعها فوق شجرتك التي تحوي ملفات المدير للمرحلة 2 (0007، shared، contracts، tools/make_delivery، pubspec، OWNERSHIP).
لا تحوي أي ملف للمدير. الخطوات:
1) cd docs\deliveries && for /L %i in (1,1,5) do ren member-%i member-%i-phase1   (قبل فك الطبقة)
2) فك هذه الطبقة داخل المجلد الذي فيه yawmi مع الاستبدال.
3) احذف الملف القديم الذي حذفه العضو 4:  del mobile\lib\features\settings\export_service.dart
4) git add -A && git commit -m "phase2: merge deliveries" && git tag merged-phase2
