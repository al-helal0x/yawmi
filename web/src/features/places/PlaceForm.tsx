// Member 3 — place definition form. Coordinates come from the map click (or can be typed).
import { useOpenedRev } from '@/shared/lib/useOpenedRev';
import { useEffect, useState } from 'react';
import { PlaceKindLabelAr, PlaceKindValues, type PlaceKind } from '@/shared/types/enums';
import type { Place } from '@/shared/types/entities';
import { Button, Card, Input } from '@/shared/ui';
import { ErrorNote, Select, Textarea } from '../ideas/ui';
import { placePayload, useDeletePlace, useSavePlace } from './hooks';
import type { LatLng } from './PlacesMap';
import { strings as s } from './strings';
import { MOSQUE_OPTIONS, mosqueFromSelect, mosqueToSelect } from './mosqueMark';

export default function PlaceForm({ place, coords, onCoords, onRadius, onClose }: {
  place?: Place; coords: LatLng | null; onCoords: (c: LatLng | null) => void; onRadius: (r: number) => void; onClose: () => void;
}) {
  const save = useSavePlace();
  const del = useDeletePlace();
  const opened = useOpenedRev(place);
  const [name, setName] = useState(place?.name ?? '');
  const [kind, setKind] = useState<PlaceKind>(place?.kind ?? 'other');
  const [radius, setRadius] = useState(String(place?.radius_m ?? 150));
  const [mosque, setMosque] = useState(mosqueToSelect(place?.prayer_venue));
  const [note, setNote] = useState(place?.note ?? '');
  const [lat, setLat] = useState(coords ? String(coords.lat) : '');
  const [lng, setLng] = useState(coords ? String(coords.lng) : '');
  const [err, setErr] = useState('');

  // keep the typed fields in sync with map clicks
  useEffect(() => { if (coords) { setLat(String(coords.lat)); setLng(String(coords.lng)); } }, [coords?.lat, coords?.lng]); // eslint-disable-line react-hooks/exhaustive-deps
  useEffect(() => { const r = Number(radius); if (Number.isFinite(r) && r > 0) onRadius(r); }, [radius]); // eslint-disable-line react-hooks/exhaustive-deps

  const typed = (la: string, ln: string) => {
    const a = Number(la), b = Number(ln);
    if (la.trim() && ln.trim() && Number.isFinite(a) && Number.isFinite(b) && Math.abs(a) <= 90 && Math.abs(b) <= 180) onCoords({ lat: a, lng: b });
  };

  const submit = () => {
    const a = Number(lat), b = Number(lng), r = Number(radius);
    if (!name.trim()) return setErr(s.nameRequired);
    if (!coords || !Number.isFinite(a) || !Number.isFinite(b) || Math.abs(a) > 90 || Math.abs(b) > 180) return setErr(coords ? s.coordsInvalid : s.pickOnMap);
    if (!Number.isInteger(r) || r < 20 || r > 5000) return setErr(s.radiusInvalid);
    save.mutate({ ...opened, ...(place ? placePayload(place) : {}), name: name.trim(), kind, latitude: a, longitude: b, radius_m: r, note: note.trim() || null, prayer_venue: mosqueFromSelect(mosque) },
      { onSuccess: onClose, onError: (e) => setErr(e instanceof Error ? e.message : String(e)) });
  };

  return (
    <Card>
      <form className="space-y-3" onSubmit={(e) => { e.preventDefault(); submit(); }}>
        <h3 className="font-bold">{place ? s.formEdit : s.formNew}</h3>
        {!coords && <div className="rounded-xl bg-amber-50 p-2 text-sm text-amber-700">{s.pickOnMap}</div>}
        <Input label={s.fName} value={name} onChange={(e) => setName(e.target.value)} autoFocus />
        <div className="grid grid-cols-2 gap-3">
          <Select label={s.fKind} value={kind} onChange={(e) => setKind(e.target.value as PlaceKind)}>
            {PlaceKindValues.map((k) => <option key={k} value={k}>{PlaceKindLabelAr[k]}</option>)}
          </Select>
          <Input label={s.fRadius} type="number" min={20} max={5000} step={10} value={radius} onChange={(e) => setRadius(e.target.value)} />
          <Input label={s.fLat} dir="ltr" inputMode="decimal" value={lat} onChange={(e) => { setLat(e.target.value); typed(e.target.value, lng); }} />
          <Input label={s.fLng} dir="ltr" inputMode="decimal" value={lng} onChange={(e) => { setLng(e.target.value); typed(lat, e.target.value); }} />
        </div>
        <Select label={s.fMosque} value={mosque} onChange={(e) => setMosque(e.target.value)}>
          {MOSQUE_OPTIONS.map((o) => <option key={o.value} value={o.value}>{o.label}</option>)}
        </Select>
        <Textarea label={s.fNote} rows={2} value={note} onChange={(e) => setNote(e.target.value)} />
        <ErrorNote error={err || null} />
        <div className="flex items-center gap-2">
          <Button type="submit" disabled={save.isPending}>{s.save}</Button>
          <Button type="button" variant="ghost" onClick={onClose}>{s.cancel}</Button>
          {place && <Button type="button" variant="danger" className="ms-auto" onClick={() => { if (window.confirm(s.confirmDelete)) del.mutate(place.id, { onSuccess: onClose }); }}>{s.delete}</Button>}
        </div>
      </form>
    </Card>
  );
}
