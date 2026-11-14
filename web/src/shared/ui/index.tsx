// OWNER: Manager. Minimal shared UI kit (RTL-safe). Features may build richer components inside their own folders.
import type { ButtonHTMLAttributes, InputHTMLAttributes, ReactNode } from 'react';

export function Button({ variant = 'primary', className = '', ...p }: ButtonHTMLAttributes<HTMLButtonElement> & { variant?: 'primary' | 'ghost' | 'danger' }) {
  const v = { primary: 'bg-brand text-white hover:bg-brand-dark', ghost: 'bg-transparent text-brand hover:bg-brand-light', danger: 'bg-red-600 text-white' }[variant];
  return <button className={`rounded-xl px-4 py-2 text-sm font-medium transition disabled:opacity-50 ${v} ${className}`} {...p} />;
}
export function Card({ children, className = '' }: { children: ReactNode; className?: string }) {
  return <div className={`rounded-xl bg-surface p-4 shadow-sm border border-slate-100 ${className}`}>{children}</div>;
}
export function Input({ label, className = '', ...p }: InputHTMLAttributes<HTMLInputElement> & { label?: string }) {
  return (
    <label className="block text-sm">
      {label && <span className="mb-1 block text-muted">{label}</span>}
      <input className={`w-full rounded-xl border border-slate-200 bg-white px-3 py-2 outline-none focus:border-brand ${className}`} {...p} />
    </label>
  );
}
export function Spinner() { return <div className="p-6 text-center text-muted">…</div>; }
export function EmptyState({ title, hint }: { title: string; hint?: string }) {
  return <div className="p-8 text-center"><div className="font-medium">{title}</div>{hint && <div className="mt-1 text-sm text-muted">{hint}</div>}</div>;
}
export function PageHeader({ title, actions }: { title: string; actions?: ReactNode }) {
  return <div className="mb-4 flex items-center justify-between"><h1 className="text-xl font-bold">{title}</h1><div>{actions}</div></div>;
}
export function Placeholder({ name, owner }: { name: string; owner: string }) {
  return <Card className="m-4 text-center text-muted">«{name}» — قيد البناء ({owner})</Card>;
}
