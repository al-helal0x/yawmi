# مهمتك — العضو 4 (هاتف: ورد اليوم) · الجولة ز: واجهة الحفظ

**اقرأ أولاً:** `contracts/quran_ui.md` ثم `contracts/quran_memory.md`.

## المطلوب
1. `mobile/lib/features/quran/ward/`: صفحة `/quran/today` (العقد §4): المحوّل، وثبات القائمة، وتسجيل التسميع. يعمل دون إنترنت. النصوص في `ward/quran_ward_strings.dart`، والاختبارات في `mobile/test/quran/ward/`.
2. بطاقة صفحة اليوم في `features/schedule/` ومدخل «القرآن» في التنقل `app/app_shell.dart` (العقد §5).

## معايير القبول
العقد `contracts/quran_ui.md` مطبَّق على بنود مهمتك، واختبارات للمنطق الصرف (المحوّل أو تحضير الإضافة). `flutter analyze` و`flutter test` بلا أخطاء، وإن تعذّر تشغيلهما فاكتب ذلك.

## ما لا تلمسه
المحرك و`ranges` و`contracts/` و`shared/` والهجرات والراوتر العام. لا اعتمادية جديدة. **لا نص قرآني.**
