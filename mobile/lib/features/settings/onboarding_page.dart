// OWNER: Member 4. /onboarding — first-run setup (location, calculation method, time zone).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/db/settings_gate.dart';
import '../../shared/models/models.dart';
import '../../shared/theme.dart';
import 'settings_form.dart';
import 'settings_providers.dart';
import 'settings_strings.dart';

class OnboardingPage extends ConsumerWidget {
  const OnboardingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stored = ref.watch(userSettingsProvider);
    final UserSettings initial = stored.valueOrNull ?? kDefaultSettings;
    return Scaffold(
      body: SafeArea(
        child: stored.isLoading && !stored.hasValue
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 12),
                    const Icon(Icons.explore_outlined, size: 48, color: kBrand),
                    const SizedBox(height: 12),
                    Text(SettingsStrings.onboardingTitle, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Text(SettingsStrings.onboardingIntro, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
                    SettingsForm(
                      initial: initial,
                      onboarding: true,
                      onSaved: () async {
                        await SettingsGate.refresh();
                        if (context.mounted) context.go('/today');
                      },
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
