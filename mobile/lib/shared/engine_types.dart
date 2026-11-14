// OWNER: Manager. Types exchanged between feature modules (seams). Do not change.
import 'enums.dart';

class ResolvedBlock {
  const ResolvedBlock({required this.title, required this.kind, required this.start, required this.end,
      this.routineId, this.eventId, this.placeId, this.companionGoalId});
  final String? routineId;
  final String? eventId;
  final String title;
  final BlockKind kind;
  final DateTime start;
  final DateTime end;
  final String? placeId;
  final String? companionGoalId;
}

class Gap {
  const Gap({required this.start, required this.end, required this.minutes, required this.usableMinutes});
  final DateTime start;
  final DateTime end;
  final int minutes;        // raw length
  final int usableMinutes;  // after safety margin
}

class Suggestion {
  const Suggestion({required this.title, required this.domain, required this.minutes, required this.reason, this.goalId});
  final String? goalId;
  final String title;
  final GoalDomain domain;
  final int minutes;
  final String reason; // Arabic, short
}
