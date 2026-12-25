# مهمتك — العضو 2 (ويب: ورد اليوم) · الجولة ز: واجهة الحفظ

**اقرأ أولاً:** `contracts/quran_ui.md` ثم `contracts/quran_memory.md`.

## المطلوب
1. `web/src/features/quran/ward/`: صفحة `/quran/today` (العقد §4): المحوّل، وثبات القائمة، وتسجيل التسميع. النصوص في `ward/strings.ts`.
2. بطاقة صفحة اليوم في `features/schedule/` ومدخل «القرآن» في `app/layout/` (العقد §5).

## معايير القبول
العقد `contracts/quran_ui.md` مطبَّق على بنود مهمتك، واختبارات للمنطق الصرف (المحوّل أو تحضير الإضافة). `npm run typecheck` بلا أخطاء و`npm test` أخضر.

## ما لا تلمسه
المحرك و`ranges` و`contracts/` و`shared/` والهجرات والراوتر العام. لا اعتمادية جديدة. **لا نص قرآني.**
