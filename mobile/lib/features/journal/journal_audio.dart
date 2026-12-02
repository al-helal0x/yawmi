// OWNER: Member 5. Optional voice note for a journal entry.
// Recording -> local file. Upload to Storage bucket `journal-audio` at {user_id}/{entry_id}.m4a
// (the only direct Supabase call allowed for this feature). Demo/offline: stays local.
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../app/env.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';

const String kJournalAudioBucket = 'journal-audio';

/// A local file path is absolute; a Storage object path ('{uid}/{id}.m4a') is not.
bool isLocalAudioPath(String? p) => p != null && p.startsWith('/');

class JournalRecorder {
  AudioRecorder? _rec;
  String? _path;

  /// Returns null on success, otherwise a reason code: 'denied' | 'failed'.
  Future<String?> start(String entryId) async {
    try {
      _rec ??= AudioRecorder();
      if (!await _rec!.hasPermission()) return 'denied';
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory('${dir.path}/journal_audio');
      if (!await folder.exists()) await folder.create(recursive: true);
      _path = '${folder.path}/$entryId.m4a';
      await _rec!.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: _path!);
      return null;
    } catch (_) {
      return 'failed';
    }
  }

  /// Stops and returns the local file path (null if nothing was recorded).
  Future<String?> stop() async {
    try {
      final p = await _rec?.stop();
      return p ?? _path;
    } catch (_) {
      return null;
    }
  }

  Future<void> dispose() async {
    try {
      await _rec?.dispose();
    } catch (_) {}
  }
}

/// Uploads [localPath]; returns the Storage path on success, or null (demo / signed out / offline).
Future<String?> uploadJournalAudio({required String entryId, required String localPath}) async {
  if (kIsDemo) return null;
  try {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return null;
    final objectPath = '$uid/$entryId.m4a';
    await client.storage.from(kJournalAudioBucket).upload(
          objectPath,
          File(localPath),
          fileOptions: const FileOptions(upsert: true, contentType: 'audio/mp4'),
        );
    return objectPath;
  } catch (_) {
    return null;
  }
}

/// Best-effort: uploads entries whose audio is still only on the device.
Future<void> retryPendingAudioUploads() async {
  if (kIsDemo) return;
  try {
    final entries = await repoOf<JournalEntry>().list();
    for (final e in entries) {
      final p = e.audioPath;
      if (!isLocalAudioPath(p) || !File(p!).existsSync()) continue;
      final remote = await uploadJournalAudio(entryId: e.id, localPath: p);
      if (remote != null) {
        await repoOf<JournalEntry>().upsert(e.copyWithJson({'audio_path': remote}));
      }
    }
  } catch (_) {}
}
