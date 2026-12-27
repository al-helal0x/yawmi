// Member 3 (round N) — the options of one ayah (contracts/mushaf.md §7, design/screens/quran/ayah-night.png).
import { useEffect, useRef } from 'react';
import { strings as s } from './strings';
import type { Palette } from './themes';

interface Props {
  c: Palette;
  title: string;
  marked: boolean;
  /** neutral line after copying; empty before */
  note: string;
  onMark: () => void;
  onRecite: () => void;
  onCopy: () => void;
  onClose: () => void;
}

export default function AyahSheet({ c, title, marked, note, onMark, onRecite, onCopy, onClose }: Props) {
  const first = useRef<HTMLButtonElement>(null);
  useEffect(() => first.current?.focus({ preventScroll: true }), [title]);
  const item = 'min-h-12 w-full shrink-0 rounded-xl px-4 text-start';
  const style = { background: c.item };

  return (
    <div data-tools role="dialog" aria-label={title} className="flex max-h-[70%] shrink-0 flex-col gap-2 overflow-y-auto rounded-t-[18px] p-4 text-sm" style={{ background: c.bar }}>
      <div className="flex items-center justify-between gap-2">
        <h2 className="font-semibold">{title}</h2>
        {/* not in the reference picture: §0 asks for a way back on every screen */}
        <button type="button" className="-my-2 min-h-11 min-w-11 rounded-xl" style={{ color: c.soft }} aria-label={s.close} onClick={onClose}>✕</button>
      </div>
      <button ref={first} type="button" className={item} style={style} onClick={onMark}>{marked ? s.unmarkHere : s.markHere}</button>
      <button type="button" className={item} style={style} onClick={onRecite}>{s.reciteFrom}</button>
      <button type="button" className={item} style={style} onClick={onCopy}>{s.copyAyah}</button>
      <p role="status" className="text-center text-xs" style={{ color: c.soft }}>{note}</p>
    </div>
  );
}
