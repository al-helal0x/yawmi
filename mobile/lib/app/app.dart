// OWNER: Manager (do not edit)
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../shared/theme.dart';
import '../features/settings/settings_providers.dart';
import '../shared/enums.dart';
import 'router.dart';

class YawmiApp extends ConsumerWidget {
  const YawmiApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pref = ref.watch(effectiveSettingsProvider).theme;
    return MaterialApp.router(
      title: 'يومي',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: switch (pref) {
        ThemePref.light => ThemeMode.light,
        ThemePref.dark => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: ref.watch(routerProvider),
    );
  }
}
