// OWNER: Member 4. SyncRemote implemented with supabase_flutter (PostgREST).
import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'sync_core.dart';
import 'sync_reliability.dart';

class SupabaseSyncRemote implements SyncRemote {
  SupabaseSyncRemote(this._client, {this.timeout = const Duration(seconds: 30)});
  final SupabaseClient _client;
  final Duration timeout;

  @override
  Future<List<Map<String, dynamic>>> upsertRows(String table, List<Map<String, dynamic>> rows) => _guard(table, () async {
        final res = await _client.from(table).upsert(rows, onConflict: 'id').select().timeout(timeout);
        return [for (final r in res) Map<String, dynamic>.from(r as Map)];
      });

  @override
  Future<Map<String, dynamic>?> fetchById(String table, String id) => _guard(table, () async {
        final res = await _client.from(table).select().eq('id', id).maybeSingle().timeout(timeout);
        return res == null ? null : Map<String, dynamic>.from(res);
      });

  @override
  Future<List<Map<String, dynamic>>> fetchSince(String table, String? since, {required int limit}) => _guard(table, () async {
        final base = _client.from(table).select();
        final filtered = since == null ? base : base.gte('updated_at', since);
        final res = await filtered.order('updated_at', ascending: true).order('id', ascending: true).limit(limit).timeout(timeout);
        return [for (final r in res) Map<String, dynamic>.from(r as Map)];
      });

  Future<T> _guard<T>(String table, Future<T> Function() f) async {
    try {
      return await f();
    } on SocketException catch (e) {
      throw SyncOfflineException(e);
    } on TimeoutException catch (e) {
      throw SyncOfflineException(e);
    } on http.ClientException catch (e) {
      throw SyncOfflineException(e);
    } on AuthRetryableFetchException catch (e) {
      throw SyncOfflineException(e);
    } on PostgrestException catch (e) {
      if (e.code == 'PT409' || e.message.contains('sync_conflict')) throw SyncConflictException(table, '${e.code ?? ''} ${e.message}'.trim());
      if (isAuthFailure(code: e.code, message: e.message, status: int.tryParse(e.code ?? ''))) throw SyncAuthException(table, e.message);
      throw SyncRemoteException(table, '${e.code ?? ''} ${e.message}'.trim());
    } on AuthException catch (e) {
      if (isInvalidRefreshToken(message: e.message)) throw SyncSignInAgainException();
      throw SyncAuthException(table, e.message);
    }
  }
}
