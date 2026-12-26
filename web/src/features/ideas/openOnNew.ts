// Member 3 (phase 4, round H) — the «+» doors (contracts/navigation_ui.md §2): `?new=1` opens the page's existing form once.
import { useEffect, useRef } from 'react';
import { useSearchParams } from 'react-router-dom';

/** the address without `new`, or null when there is nothing to open */
export function withoutNew(params: URLSearchParams): URLSearchParams | null {
  if (params.get('new') !== '1') return null;
  const rest = new URLSearchParams(params);
  rest.delete('new');
  return rest;
}

/** `open` must be safe to call twice in a row (React StrictMode runs effects twice in development). */
export function useOpenOnNew(open: () => void): void {
  const [params, setParams] = useSearchParams();
  const latest = useRef(open);
  latest.current = open;
  useEffect(() => {
    const rest = withoutNew(params);
    if (!rest) return;
    latest.current();
    setParams(rest, { replace: true });
  }, [params, setParams]);
}
