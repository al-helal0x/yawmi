// Member 3 (phase 4, round H) — name and colour of each band. A colour is always shown with its name.
import type { Band } from './strength';
import { strings as s } from './strings';

export const BAND_NAME: Record<Band, string> = { solid: s.solid, due: s.due, weak: s.weak };
export const BAND_STYLE: Record<Band, string> = {
  solid: 'bg-emerald-100 text-emerald-900',
  due: 'bg-amber-100 text-amber-900',
  weak: 'bg-orange-200 text-orange-950',
};
