// OWNER: Member 5 (round L).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';

final habitsProvider = StreamProvider<List<Habit>>((ref) => repoOf<Habit>().watch());
final habitLogsProvider = StreamProvider<List<HabitLog>>((ref) => repoOf<HabitLog>().watch());

final stepListsProvider = StreamProvider<List<StepList>>((ref) => repoOf<StepList>().watch());
final stepLogsProvider = StreamProvider<List<StepLog>>((ref) => repoOf<StepLog>().watch());

final activitiesProvider = StreamProvider<List<Activity>>((ref) => repoOf<Activity>().watch());

/// For the goal label on the detail page.
final habitGoalsProvider = StreamProvider<List<Goal>>((ref) => repoOf<Goal>().watch());
