// OWNER: Member 2 — executes an ImportPlan (rule 8): tables in FK order, batches of ≤ 500 rows.
import type { TableName } from '@/shared/types/entities';
import type { ImportPlan, Row } from './planImport';

export const BATCH_SIZE = 500;

export interface ApplyDeps {
  /** Writes up to BATCH_SIZE rows of one table (the UI wires this to `useUpsertRow(table)`). Rejects on failure. */
  upsertBatch: (table: TableName, rows: Row[]) => Promise<void>;
  onProgress?: (done: number, total: number) => void;
}
export interface ApplyReport {
  /** Final numbers per table, as previewed (`{new, updated, skipped, invalid}`) + warnings. */
  preview: ImportPlan['preview'];
  warnings: string[];
  stripped_columns: string[];
  completed: boolean;
  /** Rows actually written per table. */
  written: Partial<Record<TableName, number>>;
  failedTable?: TableName;
  error?: string;
}

export const chunk = <T,>(xs: T[], n: number): T[][] => Array.from({ length: Math.ceil(xs.length / n) }, (_, i) => xs.slice(i * n, (i + 1) * n));

/** Stops at the first failing batch (later tables may reference rows that were not written) and says exactly where. */
export async function applyImport(plan: ImportPlan, deps: ApplyDeps): Promise<ApplyReport> {
  const total = plan.writes.reduce((s, w) => s + w.rows.length, 0);
  const written: ApplyReport['written'] = {};
  let done = 0;
  deps.onProgress?.(0, total);
  const base = { preview: plan.preview, warnings: plan.warnings, stripped_columns: plan.stripped_columns };
  for (const { table, rows } of plan.writes) {
    for (const batch of chunk(rows, BATCH_SIZE)) {
      try {
        await deps.upsertBatch(table, batch);
      } catch (e) {
        return { ...base, completed: false, written, failedTable: table, error: e instanceof Error ? e.message : String(e) };
      }
      written[table] = (written[table] ?? 0) + batch.length;
      done += batch.length;
      deps.onProgress?.(done, total);
    }
  }
  return { ...base, completed: true, written };
}
