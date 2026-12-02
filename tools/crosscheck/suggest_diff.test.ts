// Manager tool: run suggestForGap (web) over cases.json and write ts_out.json next to this file.
// Usage (from web/): copy this file to src/features/goals/zz_diff.test.ts, then:  npx vitest run src/features/goals/zz_diff.test.ts   (TZ must equal the Dart run's TZ)
import { it } from 'vitest';
import fs from 'node:fs';
import path from 'node:path';
import { suggestForGap } from './suggest';
const DIR = process.env.CROSSCHECK_DIR ?? path.resolve(process.cwd(), '..', 'tools', 'crosscheck');
it('dump', () => {
  const cases = JSON.parse(fs.readFileSync(path.join(DIR, 'cases.json'), 'utf8'));
  const base = { user_id: 'u', created_at: '', updated_at: '', deleted_at: null };
  const out = cases.map((c: any) => suggestForGap({ gapMin: c.gap, weekStartISO: '2026-11-14',
    goals: c.goals.map((g: any) => ({ ...base, id: g.id, title: g.title, domain: g.domain, weekly_target_min: g.target, color: null, active: g.active, deleted_at: g.deleted ? '2026-11-20T00:00:00Z' : null })),
    activities: c.acts.map((a: any, i: number) => ({ ...base, id: `a${i}`, goal_id: a.goal, title: 't', domain: 'other', started_at: new Date(a.start).toISOString(), duration_min: a.min, status: a.status, event_id: null, notes: null, deleted_at: a.deleted ? '2026-11-20T00:00:00Z' : null })),
  }).map((s) => [s.goalId, s.minutes, s.reason]));
  fs.writeFileSync(path.join(DIR, 'ts_out.json'), JSON.stringify(out));
});
