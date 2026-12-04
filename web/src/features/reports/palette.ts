// Member 3 — dashboard colours. Every hex comes from contracts/design_tokens.md (brand, accent, block-kind palette).
import type { GoalDomain, IdeaStatus } from '@/shared/types/enums';
export const DOMAIN_COLORS: Record<GoalDomain, string> = { reading: '#2563eb', skill: '#7c3aed', quran: '#0f766e', study: '#ea580c', course: '#f59e0b', other: '#94a3b8' };
export const IDEA_STATUS_COLORS: Record<IdeaStatus, string> = { inbox: '#f59e0b', active: '#0f766e', done: '#16a34a', archived: '#94a3b8' };
export const GOOD = '#16a34a';
export const BAD = '#dc2626';
export const GRID = '#e2e8f0';
