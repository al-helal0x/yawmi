// OWNER: Member 2 — Settings ▸ «النسخ الاحتياطي والبيانات»: export JSON/CSV, import with preview → confirm → report.
import { useMemo, useRef, useState } from 'react';
import { Download, Upload } from 'lucide-react';
import { Button, Card } from '@/shared/ui';
import { isDemo } from '@/shared/lib/env';
import { TABLES, type TableName } from '@/shared/types/entities';
import { Select, Toggle } from '@/features/schedule/formControls';
import { applyImport, type ApplyReport } from './applyImport';
import { csvToIdeasBackup } from './csv';
import { downloadText } from './download';
import { backupFileName, csvFileName } from './exportBackup';
import { BACKUP_ERRORS, BackupError, MAX_BACKUP_BYTES, parseBackup, type ParsedBackup } from './parseBackup';
import { planImport, totalWrites, type Counts, type LocalState } from './planImport';
import { describeWarning, strings as S } from './strings';
import { TABLE_LABEL_AR } from './tableSpec';
import { tableToCsv } from './csv';
import { localStateOf, useBackupData } from './useBackupData';

type Stage =
  | { name: 'idle' }
  | { name: 'reading' }
  | { name: 'preview'; parsed: ParsedBackup; local: LocalState; csv: boolean; fileName: string; extraWarnings: string[] }
  | { name: 'applying'; done: number; total: number }
  | { name: 'report'; report: ApplyReport };

function CountsTable({ preview }: { preview: Partial<Record<TableName, Counts>> }) {
  // tables with nothing at all in the file are left out of the table (the export always lists all 11)
  const rows = TABLES.filter((t) => preview[t] && Object.values(preview[t] as Counts).some((n) => n > 0));
  if (!rows.length) return null;
  return (
    <div className="overflow-x-auto">
      <table className="w-full text-sm">
        <thead><tr className="text-muted"><th className="py-1 text-start font-normal">{S.cols.table}</th>{(['new', 'updated', 'skipped', 'invalid'] as const).map((k) => <th key={k} className="px-2 py-1 font-normal">{S.cols[k]}</th>)}</tr></thead>
        <tbody>
          {rows.map((t) => {
            const c = preview[t] as Counts;
            return (
              <tr key={t} className="border-t border-slate-100">
                <td className="py-1.5">{TABLE_LABEL_AR[t]}</td>
                {(['new', 'updated', 'skipped', 'invalid'] as const).map((k) => <td key={k} className={`px-2 py-1.5 text-center tabular-nums ${c[k] && k === 'invalid' ? 'text-red-600' : ''} ${c[k] && k === 'new' ? 'font-medium text-brand' : ''}`}>{c[k]}</td>)}
              </tr>
            );
          })}
        </tbody>
      </table>
    </div>
  );
}

function Warnings({ list, stripped }: { list: string[]; stripped?: string[] }) {
  if (!list.length && !stripped?.length) return null;
  return (
    <div className="rounded-lg bg-amber-50 px-3 py-2 text-xs text-amber-800">
      {list.length > 0 && <div className="mb-1 font-medium">{S.warningsTitle}</div>}
      <ul className="list-disc space-y-0.5 ps-4">{list.map((w) => <li key={w}>{describeWarning(w)}</li>)}</ul>
      {stripped && stripped.length > 0 && <div className="mt-1" dir="auto">{S.strippedColumns(stripped)}</div>}
    </div>
  );
}

export default function BackupSection() {
  const { load, upsertBatch } = useBackupData();
  const fileRef = useRef<HTMLInputElement>(null);
  const [stage, setStage] = useState<Stage>({ name: 'idle' });
  const [includeSettings, setIncludeSettings] = useState(false);
  const [csvTable, setCsvTable] = useState<TableName>('ideas');
  const [busy, setBusy] = useState(false);
  const [msg, setMsg] = useState<{ ok: boolean; text: string } | null>(null);

  const plan = useMemo(
    () => (stage.name === 'preview' ? planImport(stage.parsed, stage.local, { includeSettings, existingWins: stage.csv }) : null),
    [stage, includeSettings],
  );

  const doExport = async (kind: 'json' | 'csv') => {
    setBusy(true); setMsg(null);
    try {
      const file = await load();
      const now = new Date();
      if (kind === 'json') {
        const name = backupFileName(now);
        downloadText(JSON.stringify(file, null, 2), name, 'application/json;charset=utf-8');
        setMsg({ ok: true, text: S.exported(name) });
      } else {
        const name = csvFileName(csvTable, now);
        downloadText(tableToCsv(csvTable, file.tables[csvTable] ?? []), name, 'text/csv;charset=utf-8');
        setMsg({ ok: true, text: S.exported(name) });
      }
    } catch { setMsg({ ok: false, text: S.exportFailed }); }
    finally { setBusy(false); }
  };

  const onFile = async (f: File | undefined) => {
    if (!f) return;
    setMsg(null);
    if (f.size > MAX_BACKUP_BYTES) return setMsg({ ok: false, text: BACKUP_ERRORS.too_large });
    setStage({ name: 'reading' });
    try {
      const text = await f.text();
      const isCsv = /\.csv$/i.test(f.name) || f.type === 'text/csv';
      let parsed: ParsedBackup;
      let extra: string[] = [];
      if (isCsv) {
        const r = csvToIdeasBackup(text);
        if (r.warnings.includes('csv_no_title_column')) throw new BackupError('bad_format', S.csvNoTitle);
        if (r.warnings.includes('csv_empty')) throw new BackupError('bad_format', S.csvEmpty);
        parsed = r.backup; extra = r.warnings;
      } else parsed = parseBackup(text, f.size);
      let local: LocalState;
      try { local = localStateOf(await load()); } catch { throw new BackupError('bad_format', S.loadLocalFailed); }
      setStage({ name: 'preview', parsed, local, csv: isCsv, fileName: f.name, extraWarnings: extra });
    } catch (e) {
      setStage({ name: 'idle' });
      setMsg({ ok: false, text: e instanceof BackupError ? e.message : S.readFailed });
    }
  };

  const confirm = async () => {
    if (!plan) return;
    setStage({ name: 'applying', done: 0, total: totalWrites(plan) });
    const report = await applyImport(plan, { upsertBatch, onProgress: (done, total) => setStage({ name: 'applying', done, total }) });
    setStage({ name: 'report', report });
  };

  const reset = () => { setStage({ name: 'idle' }); setIncludeSettings(false); };

  return (
    <Card className="space-y-4">
      <div>
        <h2 className="font-bold">{S.title}</h2>
        <p className="mt-1 text-sm text-muted">{S.intro}</p>
        <p className="mt-1 text-xs text-amber-700">{S.privacyNote}</p>
        {isDemo && <p className="mt-1 text-xs text-muted">{S.demoNote}</p>}
      </div>

      <div className="space-y-2">
        <Button variant="ghost" className="border border-brand/30" onClick={() => void doExport('json')} disabled={busy}>
          <Download size={16} className="me-1 inline" />{busy ? S.exporting : S.exportJson}
        </Button>
        <div className="flex flex-wrap items-center gap-2">
          <Select aria-label={S.exportCsvPick} className="!w-auto" value={csvTable} onChange={(e) => setCsvTable(e.target.value as TableName)}>
            {TABLES.map((t) => <option key={t} value={t}>{TABLE_LABEL_AR[t]}</option>)}
          </Select>
          <Button variant="ghost" className="border border-brand/30" onClick={() => void doExport('csv')} disabled={busy}>{S.exportCsvBtn}</Button>
        </div>
        <p className="text-xs text-muted">{S.csvNote}</p>
      </div>

      <div className="space-y-2 border-t border-slate-100 pt-3">
        <h3 className="text-sm font-medium">{S.importTitle}</h3>
        <p className="text-xs text-muted">{S.importHint} <code dir="ltr" className="inline-block">{S.importCsvCols}</code></p>

        {(stage.name === 'idle' || stage.name === 'reading') && (
          <>
            <input ref={fileRef} type="file" accept=".json,.csv,application/json,text/csv" className="hidden" data-testid="backup-file"
              onChange={(e) => { void onFile(e.target.files?.[0]); e.target.value = ''; }} />
            <Button variant="ghost" className="border border-brand/30" onClick={() => fileRef.current?.click()} disabled={stage.name === 'reading'}>
              <Upload size={16} className="me-1 inline" />{stage.name === 'reading' ? S.reading : S.chooseFile}
            </Button>
          </>
        )}

        {stage.name === 'preview' && plan && (
          <div className="space-y-3 rounded-xl border border-slate-100 p-3">
            <div className="text-sm font-medium">{S.previewTitle} <span className="text-xs font-normal text-muted" dir="auto">· {stage.fileName}</span></div>
            {stage.csv && <p className="text-xs text-muted">{S.csvAsIdeas}</p>}
            {!stage.csv && <Toggle checked={includeSettings} onChange={setIncludeSettings} label={S.includeSettings} />}
            {!stage.csv && <p className="-mt-2 text-xs text-muted">{S.includeSettingsHint}</p>}
            <CountsTable preview={plan.preview} />
            <Warnings list={[...stage.extraWarnings, ...plan.warnings]} stripped={plan.stripped_columns} />
            <p className="text-sm">{totalWrites(plan) > 0 ? S.willWrite(totalWrites(plan)) : S.previewNothing}</p>
            {isDemo && <p className="text-xs text-muted">{S.demoMergeNote}</p>}
            <div className="flex gap-2">
              <Button onClick={() => void confirm()} disabled={totalWrites(plan) === 0}>{S.confirm}</Button>
              <Button variant="ghost" onClick={reset}>{S.cancel}</Button>
            </div>
          </div>
        )}

        {stage.name === 'applying' && (
          <div role="status" className="space-y-2 rounded-xl border border-slate-100 p-3 text-sm">
            <div>{S.applying(stage.done, stage.total)}</div>
            <div className="h-2 overflow-hidden rounded-full bg-slate-100"><div className="h-full bg-brand transition-all" style={{ width: `${stage.total ? (stage.done / stage.total) * 100 : 0}%` }} /></div>
          </div>
        )}

        {stage.name === 'report' && (
          <div className="space-y-3 rounded-xl border border-slate-100 p-3">
            <div className="text-sm font-medium">{S.reportTitle}</div>
            <p role={stage.report.completed ? 'status' : 'alert'} className={`text-sm ${stage.report.completed ? 'text-brand' : 'text-red-700'}`}>
              {stage.report.completed ? S.reportDone : S.reportPartial(TABLE_LABEL_AR[stage.report.failedTable as TableName], stage.report.written[stage.report.failedTable as TableName] ?? 0)}
            </p>
            {!stage.report.completed && stage.report.error && <p className="text-xs text-muted" dir="auto">{S.reportError(stage.report.error)}</p>}
            <CountsTable preview={stage.report.preview} />
            <Warnings list={stage.report.warnings} stripped={stage.report.stripped_columns} />
            <Button onClick={reset}>{S.close}</Button>
          </div>
        )}
      </div>

      {msg && <p role={msg.ok ? 'status' : 'alert'} className={`text-sm ${msg.ok ? 'text-brand' : 'text-red-600'}`}>{msg.text}</p>}
    </Card>
  );
}
