// OWNER: Member 2 (half A) — THE CONTRACT between the Phase 3 engine and the Phase 3 UI (half B).
// Import from '@/features/schedule/engine/phase3' only; everything below is pure (no I/O, no clock).
//
// Rule R (weekdays + overrides):  routineAppliesOn, effectiveRoutine, routineDays, setRoutineDays,
//                                 writeDayOverride, clearDayOverride, hasDayOverride, parseDayOverrides
// Rule M (trip margins):          effectiveMarginMin, marginSpans        (gaps/ledger already exclude margins)
// Rule L (learned end):           planVsAverage, occurrenceDeviations, shiftFor
// §4 occurrence + exceptions:     buildFinishNowEvent, buildEditedTimesEvent, buildOccurrenceEvent,
//                                 buildSkipEvent, buildDayOnlyEvent, findOccurrence, baselineBlock
// Rule A (ledger):                buildLedger  (also returned by buildDay as `ledger`)
// Types:                          EngineBlock, Ledger, PlanVsAverage, EventPayload, OccurrenceResult, DayOverride(s)
export * from './types';
export {
  parseDayOverrides, dayOverrideOf, routineDays, routineAppliesOn, effectiveRoutine, hasDayOverride,
  writeDayOverride, clearDayOverride, setRoutineDays, type DaysChange,
} from './ruleR';
export { effectiveMarginMin, marginSpans } from './margins';
export { occurrenceDeviations, shiftFor, countObservations, shiftApplies, LEARN_MIN_LENGTH_MIN } from './learn';
export {
  baselineBlock, findOccurrence, buildOccurrenceEvent, buildFinishNowEvent, buildEditedTimesEvent,
  buildSkipEvent, buildDayOnlyEvent, planVsAverage,
} from './occurrence';
export { buildLedger } from './ledger';
export { dayBounds, computeGaps } from './computeGaps';
export { buildDay, type DayResult } from './buildDay';
export { ALL_DAYS_MASK, DEFAULT_TRIP_MARGIN_MIN, LEARN_OUTLIER_MIN, LEARN_WINDOW, daysToMask, maskToDays, learnedShift } from '@/shared/constants/phase3';
