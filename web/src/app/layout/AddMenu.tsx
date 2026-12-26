// OWNER: Member 2 — the (+) sheet (contracts/navigation_ui.md §2). The target page opens its own form.
import { useEffect, useRef } from 'react';
import { useNavigate } from 'react-router-dom';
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
      <button type="button" className="absolute inset-0 bg-ink/70" aria-label={strings.close} onClick={onClose} />
      <div className="relative flex max-h-full w-full flex-col gap-2.5 overflow-y-auto rounded-t-[24px] bg-surface px-4 pt-5 pb-[calc(24px+env(safe-area-inset-bottom))] md:max-w-sm md:rounded-[24px]">
        <h2 className="text-[19px] font-bold">{strings.add.title}</h2>
        <ul className="flex flex-col gap-2.5">
          {ADD_ITEMS.map((item, i) => (
            <li key={item.id}>
              <button ref={i === 0 ? firstRef : undefined} type="button" onClick={() => choose(item)}
                className="flex min-h-[60px] w-full flex-col gap-0.5 rounded-[14px] bg-canvas px-3.5 py-2 text-start hover:bg-brand-light">
                <span className="text-[15px] font-bold text-ink">{item.label}</span>
                <span className="text-[13px] text-muted">{strings.addHints[item.id]}</span>
              </button>
            </li>
          ))}
        </ul>
        <button type="button" onClick={onClose} className="min-h-11 shrink-0 rounded-xl text-muted hover:bg-canvas">{strings.close}</button>
      </div>
    </div>
  );
}
