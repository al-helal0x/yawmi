// OWNER: Member 5. Neutral wording for the gap suggestions that come from a habit (no blame, no pressure).
class HabitStrings {
  HabitStrings._();
  static const habitReason = 'تفعله عادة في مثل هذا الوقت';

  /// The suggestion's reason with the habit note after it.
  static String withHabit(String reason) => '$reason — $habitReason';
}
