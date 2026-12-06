// OWNER: Member 5. Pure helpers (no Flutter/plugin imports) so they are unit-testable.
import '../../shared/enums.dart';
import '../../shared/models/models.dart';

const int kMaxTitleLen = 80;

class IdeaDraft {
  const IdeaDraft({required this.title, this.body, this.linkUrl});
  final String title;
  final String? body;
  final String? linkUrl;
}

/// First non-empty line becomes the title; everything else (or the full text when the
/// first line is too long) goes to the body. Returns null for blank input.
IdeaDraft? draftFromText(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  final lines = text.split(RegExp(r'\r?\n')).map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
  var title = lines.first;
  String? body;
  if (lines.length > 1) body = lines.skip(1).join('\n');
  if (title.length > kMaxTitleLen) {
    var cut = title.substring(0, kMaxTitleLen);
    final sp = cut.lastIndexOf(' ');
    if (sp > kMaxTitleLen ~/ 2) cut = cut.substring(0, sp);
    title = '$cut…';
    body = text; // keep the complete text
  }
  return IdeaDraft(title: title, body: body);
}

final RegExp _urlRe = RegExp(r'https?://[^\s]+', caseSensitive: false);

/// Text/link shared from another app. A URL becomes `linkUrl`.
IdeaDraft? draftFromShared(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  final m = _urlRe.firstMatch(text);
  if (m == null) return draftFromText(text);
  final url = m.group(0)!;
  final rest = text.replaceFirst(url, '').trim();
  if (rest.isEmpty) {
    final host = Uri.tryParse(url)?.host ?? '';
    return IdeaDraft(title: host.isEmpty ? url : host, linkUrl: url);
  }
  final d = draftFromText(rest)!;
  return IdeaDraft(title: d.title, body: d.body, linkUrl: url);
}

/// Inbox view rules: pinned first, then priority, then most recently updated.
/// With no status filter, archived ideas are hidden. Tasks (kind='task') live on the tasks screen: hidden unless [includeTasks].
List<Idea> filterIdeas(List<Idea> all, {IdeaStatus? status, String query = '', bool includeTasks = false}) {
  final q = query.trim().toLowerCase();
  final out = all.where((i) {
    if (i.deletedAt != null) return false;
    if (!includeTasks && i.kind == IdeaKind.task) return false;
    if (status == null ? i.status == IdeaStatus.archived : i.status != status) return false;
    if (q.isEmpty) return true;
    return i.title.toLowerCase().contains(q) ||
        (i.body ?? '').toLowerCase().contains(q) ||
        i.tags.any((t) => t.toLowerCase().contains(q));
  }).toList();
  out.sort((a, b) {
    if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
    if (a.priority != b.priority) return b.priority.compareTo(a.priority);
    return b.updatedAt.compareTo(a.updatedAt);
  });
  return out;
}

GoalDomain goalDomainForIdeaKind(IdeaKind k) {
  switch (k) {
    case IdeaKind.book:
      return GoalDomain.reading;
    case IdeaKind.skill:
      return GoalDomain.skill;
    case IdeaKind.project:
    case IdeaKind.plan:
    case IdeaKind.task:
    case IdeaKind.other:
      return GoalDomain.other;
  }
}

List<String> parseTags(String raw) => raw
    .split(RegExp(r'[,،]'))
    .map((t) => t.trim())
    .where((t) => t.isNotEmpty)
    .toSet()
    .toList();
