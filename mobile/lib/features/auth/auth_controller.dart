// OWNER: Member 4. Supabase email/password auth. Every method returns an Arabic error message or null on success.
import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/env.dart';
import '../../core/db/settings_gate.dart';
import '../../core/sync/sync_engine.dart';
import 'auth_strings.dart';

/// Result of [AuthController.signUp].
enum SignUpResult { signedIn, needsEmailConfirmation }

class AuthResult {
  const AuthResult({this.error, this.signUp});
  final String? error;
  final SignUpResult? signUp;
  bool get ok => error == null;
}

class AuthController {
  SupabaseClient get _client => Supabase.instance.client;

  String? get currentEmail => kIsDemo ? null : _client.auth.currentUser?.email;

  static String _message(Object e) {
    if (e is SocketException || e is TimeoutException || e is AuthRetryableFetchException) return AuthStrings.network;
    if (e is AuthException) {
      final m = e.message.toLowerCase();
      if (m.contains('invalid login') || m.contains('invalid credentials')) return AuthStrings.invalidCredentials;
      if (m.contains('failed host lookup') || m.contains('socket') || m.contains('network')) return AuthStrings.network;
    }
    return AuthStrings.generic;
  }

  /// After a fresh login, wait (bounded) for the first pull so an existing account does not see onboarding again.
  Future<void> _afterLogin() async {
    try {
      await syncNow().timeout(const Duration(seconds: 12));
    } catch (_) {}
    try {
      await SettingsGate.refresh();
    } catch (_) {}
  }

  Future<AuthResult> signIn(String email, String password) async {
    try {
      await _client.auth.signInWithPassword(email: email.trim(), password: password);
      await _afterLogin();
      return const AuthResult();
    } catch (e) {
      return AuthResult(error: _message(e));
    }
  }

  Future<AuthResult> signUp(String email, String password) async {
    try {
      final res = await _client.auth.signUp(email: email.trim(), password: password);
      if (res.session == null) return const AuthResult(signUp: SignUpResult.needsEmailConfirmation);
      await _afterLogin();
      return const AuthResult(signUp: SignUpResult.signedIn);
    } catch (e) {
      return AuthResult(error: _message(e));
    }
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
  }
}

final authControllerProvider = Provider<AuthController>((ref) => AuthController());
