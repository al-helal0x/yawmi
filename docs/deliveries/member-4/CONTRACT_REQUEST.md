# طلب تغيير عقد (العضو 4)

1. **تطبيق تفضيل المظهر**: `lib/app/app.dart` (ملك المدير) لا يمرّر `themeMode`، فتفضيل `user_settings.theme` الذي تحفظه شاشة الإعدادات لا أثر له. المطلوب في `YawmiApp.build`:
   ```dart
   final pref = ref.watch(userSettingsProvider).valueOrNull?.theme ?? ThemePref.system;
   // MaterialApp.router(..., themeMode: switch (pref) { ThemePref.light => ThemeMode.light, ThemePref.dark => ThemeMode.dark, _ => ThemeMode.system })
   ```
   مع `import 'features/settings/settings_providers.dart';` (الـ provider موجود ومُسلَّم).
2. (اختياري) `router.dart`: `/onboarding` داخل `ShellRoute` فيُحاط بـ AppShell؛ تعاملتُ معه بإخفاء الشريط والزر داخل `AppShell`، ولا تغيير مطلوب.
