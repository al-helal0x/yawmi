// Member 3 (round N) — the ayat of one surah on the page, read (§3, §7) or recited (§6).
import { Fragment } from 'react';
import { splitBasmala } from './mushaf';
import { toArabicDigits } from './pages';
import { ayahKey, ayahUnits, unitKey, type AyahRef } from './recite';
import { strings as s } from './strings';
import type { Palette } from './themes';

interface Props {
  c: Palette;
  surah: number;
  from: number;
  texts: string[];
  fontSize: number;
  selected: string | null;
  /** null while reading */
  recite: { start: AyahRef; revealed: ReadonlySet<string> } | null;
  onReveal: (key: string) => void;
  onOptions: (ref: AyahRef) => void;
}

export default function AyahText({ c, surah, from, texts, fontSize, selected, recite, onReveal, onOptions }: Props) {
  return (
    <p lang="ar" className="px-[22px] text-justify leading-[2.25]" style={{ fontFamily: 'AmiriQuran, serif', fontSize }}>
      {texts.map((text, k) => {
        const ayah = from + k;
        const rest = splitBasmala(surah, ayah, text).rest;
        const units = recite ? ayahUnits({ surah, ayah }, rest, recite.start, recite.revealed) : null;
        const picked = selected === ayahKey(surah, ayah);
        const number = ` \u06DD${toArabicDigits(ayah)} `;
        return (
          <span key={ayah} data-ayah={ayahKey(surah, ayah)} className="rounded-md" style={picked ? { background: c.highlight } : undefined}>
            {units === null ? rest : units.map((u, i) => {
              // the space belongs to the hidden run when the next word is hidden too, so the dotted line is unbroken
              const space = i < units.length - 1 ? ' ' : '';
              const joined = u.hidden && units[i + 1]?.hidden;
              return (
                <Fragment key={i}>
                  {u.hidden ? (
                    <span data-hidden aria-hidden="true" className="cursor-pointer border-b-2 border-dotted"
                      style={{ color: 'transparent', borderColor: c.fill }} onClick={() => onReveal(unitKey(surah, ayah, i))}>
                      {joined ? u.text + space : u.text}
                    </span>
                  ) : u.text}
                  {joined ? '' : space}
                </Fragment>
              );
            })}
            {recite ? (
              <span style={{ color: c.mark }}>{number}</span>
            ) : (
              // keyboard and screen reader way to the ayah options; detail 0 = activated without a pointer
              <span role="button" tabIndex={0} aria-label={s.ayahOptions(toArabicDigits(ayah))} style={{ color: c.mark }}
                onKeyDown={(e) => {
                  if (e.key !== 'Enter' && e.key !== ' ') return;
                  e.preventDefault();
                  onOptions({ surah, ayah });
                }}
                onClick={(e) => { if (e.detail === 0) onOptions({ surah, ayah }); }}>{number}</span>
            )}
          </span>
        );
      })}
    </p>
  );
}
