// OWNER: Member 2 — simple accessible dialog (bottom sheet on phones, centered on larger screens).
import { useEffect, type ReactNode } from 'react';
import { X } from 'lucide-react';
import { strings } from './strings';

export default function Modal({ title, onClose, children }: { title: string; onClose: () => void; children: ReactNode }) {
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => { if (e.key === 'Escape') onClose(); };
    document.addEventListener('keydown', onKey);
    const prev = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
    return () => { document.removeEventListener('keydown', onKey); document.body.style.overflow = prev; };
  }, [onClose]);

  return (
    <div className="fixed inset-0 z-[60] flex items-end justify-center sm:items-center" role="dialog" aria-modal="true" aria-label={title}>
      <button className="absolute inset-0 bg-black/40" aria-label={strings.close} onClick={onClose} tabIndex={-1} />
      <div className="relative flex max-h-[92vh] w-full flex-col rounded-t-2xl bg-surface shadow-xl sm:max-w-lg sm:rounded-2xl">
        <div className="flex items-center justify-between border-b border-slate-100 px-4 py-3">
          <h2 className="font-bold">{title}</h2>
          <button onClick={onClose} aria-label={strings.close} className="rounded-lg p-1 text-muted hover:bg-slate-100"><X size={20} /></button>
        </div>
        <div className="overflow-y-auto p-4">{children}</div>
      </div>
    </div>
  );
}
