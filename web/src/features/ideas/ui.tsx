// Member 3 — small shared UI helpers for the M3 features (built on top of shared/ui, which is not modified).
import { useEffect, useRef, type ReactNode, type SelectHTMLAttributes, type TextareaHTMLAttributes } from 'react';
import { X } from 'lucide-react';

export function Modal({ title, onClose, children, wide = false }: { title: string; onClose: () => void; children: ReactNode; wide?: boolean }) {
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => { if (e.key === 'Escape') onClose(); };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [onClose]);
  return (
    <div className="fixed inset-0 z-[60] !m-0 flex items-end justify-center bg-black/40 p-0 sm:items-center sm:p-4" onMouseDown={(e) => { if (e.target === e.currentTarget) onClose(); }}>
      <div ref={ref} role="dialog" aria-modal="true" aria-label={title} dir="rtl"
        className={`max-h-[92vh] w-full overflow-auto rounded-t-2xl bg-surface p-4 shadow-xl sm:rounded-2xl ${wide ? 'sm:max-w-2xl' : 'sm:max-w-md'}`}>
        <div className="mb-3 flex items-center justify-between">
          <h2 className="text-[15px] font-bold">{title}</h2>
          <button type="button" aria-label="إغلاق" onClick={onClose} className="flex h-11 w-11 items-center justify-center rounded-xl text-muted hover:bg-fill"><X size={18} /></button>
        </div>
        {children}
      </div>
    </div>
  );
}

const fieldCls = 'min-h-11 w-full rounded-xl border border-line bg-surface px-3 py-2 text-sm outline-none focus:border-brand';
/** the notebook card: white, 16px corners, no shadow and no border (contracts/visual_style.md) */
export const cardClass = 'rounded-2xl bg-surface';
export function Select({ label, children, className = '', ...p }: SelectHTMLAttributes<HTMLSelectElement> & { label?: string }) {
  return (
    <label className="block text-sm">
      {label && <span className="mb-1 block text-muted">{label}</span>}
      <select className={`${fieldCls} ${className}`} {...p}>{children}</select>
    </label>
  );
}
export function Textarea({ label, className = '', ...p }: TextareaHTMLAttributes<HTMLTextAreaElement> & { label?: string }) {
  return (
    <label className="block text-sm">
      {label && <span className="mb-1 block text-muted">{label}</span>}
      <textarea className={`${fieldCls} ${className}`} {...p} />
    </label>
  );
}
export const fieldClass = fieldCls;

export function Chip({ active, onClick, children }: { active?: boolean; onClick?: () => void; children: ReactNode }) {
  return (
    <button type="button" onClick={onClick}
      className={`min-h-11 min-w-11 whitespace-nowrap rounded-xl border px-3 py-1 text-sm transition ${active ? 'border-brand bg-brand text-white' : 'border-line bg-surface text-ink hover:bg-brand-light'}`}>
      {children}
    </button>
  );
}

export function ErrorNote({ error }: { error: unknown }) {
  if (!error) return null;
  const msg = error instanceof Error ? error.message : String(error);
  return <div role="alert" className="rounded-xl bg-red-50 p-3 text-sm text-red-700">{msg}</div>;
}

export function ProgressBar({ value, max, color }: { value: number; max: number; color?: string }) {
  const pct = max > 0 ? Math.min(100, Math.round((value / max) * 100)) : 0;
  return (
    <div className="h-2 w-full overflow-hidden rounded-full bg-track" role="progressbar" aria-valuenow={pct} aria-valuemin={0} aria-valuemax={100}>
      <div className="h-full rounded-full bg-brand transition-all" style={{ width: `${pct}%`, background: color }} />
    </div>
  );
}

// ---- helpers ----
/** keep only the listed keys (avoids sending generated/server columns such as ideas.search back to Postgres) */
export function pick<T extends object, K extends keyof T>(row: T, keys: readonly K[]): Pick<T, K> {
  const out = {} as Pick<T, K>;
  for (const k of keys) if (k in row) out[k] = row[k];
  return out;
}

const p2 = (n: number) => String(n).padStart(2, '0');
/** ISO instant -> value for <input type="datetime-local"> in local time */
export function toLocalInput(iso: string | null | undefined): string {
  if (!iso) return '';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '';
  return `${d.getFullYear()}-${p2(d.getMonth() + 1)}-${p2(d.getDate())}T${p2(d.getHours())}:${p2(d.getMinutes())}`;
}
/** datetime-local value -> ISO instant (null when empty/invalid) */
export function fromLocalInput(v: string): string | null {
  if (!v) return null;
  const d = new Date(v);
  return Number.isNaN(d.getTime()) ? null : d.toISOString();
}
export const fmtDate = (iso: string) => new Date(iso).toLocaleDateString('ar', { weekday: 'long', day: 'numeric', month: 'long' });
export const fmtTime = (iso: string) => new Date(iso).toLocaleTimeString('ar', { hour: '2-digit', minute: '2-digit' });
export function fmtMinutes(min: number): string {
  const m = Math.max(0, Math.round(min));
  const h = Math.floor(m / 60);
  const r = m % 60;
  if (h === 0) return `${r} د`;
  return r === 0 ? `${h} س` : `${h} س ${r} د`;
}
