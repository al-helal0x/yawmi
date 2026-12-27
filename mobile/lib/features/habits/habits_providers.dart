// OWNER: Member 5 (round L).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';

final habitsProvider = StreamProvider<List<Habit>>((ref) => repoOf<Habit>().watch());
final habitLogsProvider = StreamProvider<List<HabitLog>>((ref) => repoOf<HabitLog>().watch());

/// For the goal label on the detail page.
final habitGoalsProvider = StreamProvider<List<Goal>>((ref) => repoOf<Goal>().watch());
