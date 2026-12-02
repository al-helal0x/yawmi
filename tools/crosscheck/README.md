# فحص التطابق التفاضلي لـ suggestForGap (ويب ↔ هاتف)
يشغّل 400 حالة عشوائية ثابتة (`cases.json`) على نسختي TypeScript وDart ويقارن النتائج. **النتيجة المطلوبة: MISMATCHES=0.**
شغّله بعد أي تعديل على `suggest.ts` أو `suggest_for_gap.dart`، وبنفس المنطقة الزمنية للتشغيلين (يوصى بتجربة منطقتين مثل `Asia/Riyadh` و`America/New_York`).
```
# 1) الويب (من web/)
cp ../tools/crosscheck/suggest_diff.test.ts src/features/goals/zz_diff.test.ts
TZ=Asia/Riyadh npx vitest run src/features/goals/zz_diff.test.ts     # ثم احذف zz_diff.test.ts
# 2) الهاتف (من mobile/)
cp ../tools/crosscheck/suggest_diff.dart test/zz_diff.dart
TZ=Asia/Riyadh dart run test/zz_diff.dart                              # ثم احذف test/zz_diff.dart
# 3) المقارنة
python ../tools/crosscheck/compare.py
```
(على Windows: عيّن `$env:TZ="Asia/Riyadh"` في PowerShell قبل الأمرين، أو استعمل WSL.)
المتحقَّق منه: 0 اختلاف في المنطقتين؛ وكانت نسخة العضو 5 الأصلية تختلف في 276 من 400.
