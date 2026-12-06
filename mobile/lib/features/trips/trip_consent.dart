// OWNER: Member 5. First-open consent for automatic trip tracking. Pure Dart (unit-tested).
//
// Tracking is OFF by default and is never switched on silently: the first time the trips page opens, the user is
// asked once. Whatever the answer, the question is not repeated.

/// Ask only while tracking is off and the question has not been asked yet.
bool shouldPromptTracking({required bool enabled, required bool prompted}) => !enabled && !prompted;
