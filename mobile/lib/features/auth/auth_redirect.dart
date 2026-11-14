// OWNER: Member 4. go_router redirect (synchronous).
//  * Demo (`kIsDemo`): never redirects (no accounts).
//  * No session -> /login. Session but onboarding not complete -> /onboarding. Signed in on /login -> /today.
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/env.dart';
import '../../core/db/settings_gate.dart';
import 'redirect_logic.dart';

export 'redirect_logic.dart' show decideRedirect;

String? authRedirect(BuildContext context, GoRouterState state) {
  if (kIsDemo) return null; // demo: always passes
  bool signedIn;
  try {
    signedIn = Supabase.instance.client.auth.currentSession != null;
  } catch (_) {
    signedIn = false;
  }
  return decideRedirect(signedIn: signedIn, onboardingComplete: SettingsGate.onboardingComplete, path: state.uri.path);
}
