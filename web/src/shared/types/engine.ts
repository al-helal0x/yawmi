// OWNER: Manager. Types exchanged between feature modules (seams). Do not change.
import type { BlockKind, GoalDomain } from './enums';

export interface ResolvedBlock {
  routineId: string | null;
  eventId: string | null;
  title: string;
  kind: BlockKind;
  start: string;           // ISO datetime
  end: string;             // ISO datetime
  placeId: string | null;
  companionGoalId: string | null;
}

export interface Gap {
  start: string;           // ISO
  end: string;             // ISO
  minutes: number;         // raw length
  usableMinutes: number;   // minutes after applying safety margin
}

export interface Suggestion {
  goalId: string | null;
  title: string;
  domain: GoalDomain;
  minutes: number;
  reason: string;          // Arabic, short
}
