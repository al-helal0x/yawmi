// OWNER: Member 2 — the (+) sheet (contracts/navigation_ui.md §2). The target page opens its own form.
import { useEffect, useRef } from 'react';
import { useNavigate } from 'react-router-dom';
import { X } from 'lucide-react';
import { openQuickCapture } from '@/features/ideas/QuickCapture';
import { ADD_ITEMS, type AddItem } from './nav';
import { strings } from './strings';

export default function AddMenu({ onClose }: { onClose: () => void }) {
  const navigate = useNavigate();
  const firstRef = useRef<HTMLButtonElement>(null);

  useEffect(() => {
    firstRef.current?.focus();
    const onKey = (e: KeyboardEvent) => { if (e.key === 'Escape') onClose(); };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [onClose]);

  const choose = (item: AddItem) => {
    onClose();
    if (item.to) navigate(item.to);
    else openQuickCapture();
  };

  return (
    <div className="fixed inset-0 z-[55] flex items-end justify-center md:items-center" role="dialog" aria-modal="true" aria-label={strings.add.title}>
      <button type="button" className="absolute inset-0 bg-black/30" aria-label={strings.close} onClick={onClose} />
      <div className="relative w-full rounded-t-2xl bg-surface p-4 pb-[calc(1rem+env(safe-area-inset-bottom))] shadow-xl md:max-w-sm md:rounded-2xl">
        <div className="mb-2 flex items-center justify-between">
          <span className="font-bold">{strings.add.title}</span>
          <button type="button" aria-label={strings.close} onClick={onClose} className="flex h-11 w-11 items-center justify-center rounded-lg text-muted hover:bg-canvas"><X size={20} /></button>
        </div>
        <ul className="space-y-1">
          {ADD_ITEMS.map((item, i) => (
            <li key={item.id}>
              <button ref={i === 0 ? firstRef : undefined} type="button" onClick={() => choose(item)}
                className="flex min-h-11 w-full items-center gap-3 rounded-xl px-3 py-2 text-sm text-ink hover:bg-brand-light">
                <item.icon size={20} aria-hidden />
                <span>{item.label}</span>
              </button>
            </li>
          ))}
        </ul>
      </div>
    </div>
  );
}
