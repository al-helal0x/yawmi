# الاصطلاحات (إلزامية)

**التسمية**
- جداول/أعمدة: `snake_case`. TS يستخدم نفس الأسماء. Dart: `camelCase` للحقول، `PascalCase` للأصناف (انظر `contracts/entities.md`).
- ملفات الويب: مكوّنات `PascalCase.tsx`، الباقي `camelCase.ts`. ملفات Dart: `snake_case.dart`.
- مفاتيح react-query: `[tableName]` فقط (يضبطها `useTable.ts`).

**هيكل الميزة**
- ويب: `features/<name>/routes.tsx` يصدّر `<name>Routes: RouteObject[]`، و`strings.ts` للنصوص، و`hooks.ts` للمنطق.
- هاتف: `features/<name>/<name>_routes.dart` يصدّر `<name>Routes` (قائمة `RouteBase`)، و`<name>_strings.dart`، و`<name>_providers.dart` (Riverpod).

**الوصول للبيانات**
- ويب: `useRows / useUpsertRow / useSoftDelete` فقط. هاتف: `repoOf<T>()` فقط. ممنوع استدعاء supabase مباشرة داخل الميزات
  (باستثناء استدعاء Edge Functions/RPC المعرّفة في العقود، وتحميل الصوت إلى Storage).

**الجودة**
- لا `any` في TS إلا عند الضرورة القصوى. `flutter analyze` و `npm run typecheck` يجب أن ينجحا بلا أخطاء.
- كل خوارزمية (محرك الجدول، اقتراح الفراغ، المزامنة) لها اختبارات.
- لا تُضف اعتماديات (npm/pub) بنفسك: اكتبها في `DEPS_REQUEST.md` داخل مجلدك والمدير سيضيفها. (القوائم الحالية تغطي كل المتوقع.)
- لا تعدّل أي ملف خارج ملكيتك (انظر `OWNERSHIP.json`). أي حاجة لتغيير عقد → `CONTRACT_REQUEST.md` في جذر تسليمك.
