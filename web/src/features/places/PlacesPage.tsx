// Member 3 — places (Leaflet map + form) and trips tabs.
import { useMemo, useState } from 'react';
import { PlaceKindLabelAr } from '@/shared/types/enums';
import type { Place } from '@/shared/types/entities';
import { Button, Card, EmptyState, PageHeader, Spinner } from '@/shared/ui';
import { useRows } from '@/shared/lib/useTable';
import { Chip, ErrorNote } from '../ideas/ui';
import PlaceForm from './PlaceForm';
import PlacesMap, { type LatLng } from './PlacesMap';
import TripsList from './TripsList';
import { DEFAULT_CENTER, usePlaces } from './hooks';
import { strings as s } from './strings';

export default function PlacesPage() {
  const [tab, setTab] = useState<'places' | 'trips'>('places');
  return (
    <div className="mx-auto max-w-4xl space-y-4">
      <PageHeader title={s.title} />
      <div className="flex gap-2" role="tablist">
        <Chip active={tab === 'places'} onClick={() => setTab('places')}>{s.tabPlaces}</Chip>
        <Chip active={tab === 'trips'} onClick={() => setTab('trips')}>{s.tabTrips}</Chip>
      </div>
      {tab === 'places' ? <PlacesTab /> : <TripsList />}
    </div>
  );
}

function PlacesTab() {
  const { data: places = [], isLoading, error } = usePlaces();
  const { data: settings = [] } = useRows('user_settings');
  const live = useMemo(() => places.filter((p) => !p.deleted_at), [places]);
  const [form, setForm] = useState<{ place?: Place } | null>(null);
  const [coords, setCoords] = useState<LatLng | null>(null);
  const [radius, setRadius] = useState(150);

  const u = settings[0];
  const center: [number, number] = u?.latitude != null && u?.longitude != null ? [u.latitude, u.longitude] : live[0] ? [live[0].latitude, live[0].longitude] : DEFAULT_CENTER;

  const openNew = () => { setForm({}); setCoords(null); setRadius(150); };
  const openEdit = (p: Place) => { setForm({ place: p }); setCoords({ lat: p.latitude, lng: p.longitude }); setRadius(p.radius_m); };
  const close = () => { setForm(null); setCoords(null); };
  const onPick = (c: LatLng) => { if (!form) setForm({}); setCoords(c); };

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between gap-2"><p className="text-sm text-muted">{s.mapHint}</p><Button onClick={openNew}>{s.add}</Button></div>
      <ErrorNote error={error} />
      <PlacesMap places={live} center={center} picked={form ? coords : null} pickedRadius={radius} selectedId={form?.place?.id} onPick={onPick} onSelect={openEdit} />
      {form && <PlaceForm key={form.place?.id ?? 'new'} place={form.place} coords={coords} onCoords={setCoords} onRadius={setRadius} onClose={close} />}
      {isLoading ? <Spinner /> : live.length === 0 ? <EmptyState title={s.empty} hint={s.emptyHint} /> : (
        <ul className="grid gap-2 sm:grid-cols-2">
          {live.map((p) => (
            <li key={p.id}>
              <Card className="!p-3">
                <button type="button" onClick={() => openEdit(p)} className="w-full text-start">
                  <div className="font-medium">{p.name}</div>
                  <div className="text-xs text-muted">{PlaceKindLabelAr[p.kind]} · {s.radiusM(p.radius_m)}{p.note ? ` · ${p.note}` : ''}</div>
                </button>
              </Card>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}
