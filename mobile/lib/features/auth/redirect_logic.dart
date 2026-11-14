// OWNER: Member 4. Pure routing decision used by authRedirect (kept free of Flutter imports for unit tests).

/// Where to go given the auth state and onboarding state ([path] = current location path). null = stay.
String? decideRedirect({required bool signedIn, required bool onboardingComplete, required String path}) {
  if (!signedIn) return path == '/login' ? null : '/login';
  if (path == '/login') return onboardingComplete ? '/today' : '/onboarding';
  if (!onboardingComplete && path != '/onboarding') return '/onboarding';
  return null;
}
