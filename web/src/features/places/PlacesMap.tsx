// Member 3 — Leaflet map (OpenStreetMap tiles). Click = pick coordinates. Uses vector markers (no image assets).
import { useEffect } from 'react';
import { Circle, CircleMarker, MapContainer, TileLayer, Tooltip, useMap, useMapEvents } from 'react-leaflet';
import 'leaflet/dist/leaflet.css';
import type { Place } from '@/shared/types/entities';
import { strings as s } from './strings';

export interface LatLng { lat: number; lng: number }

function ClickPicker({ onPick }: { onPick: (p: LatLng) => void }) {
  useMapEvents({ click: (e) => onPick({ lat: +e.latlng.lat.toFixed(6), lng: +e.latlng.lng.toFixed(6) }) });
  return null;
}
function FlyTo({ target }: { target: LatLng | null }) {
  const map = useMap();
  useEffect(() => { if (target) map.flyTo([target.lat, target.lng], Math.max(map.getZoom(), 15), { duration: 0.6 }); }, [target?.lat, target?.lng]); // eslint-disable-line react-hooks/exhaustive-deps
  return null;
}

export default function PlacesMap({ places, center, picked, pickedRadius, selectedId, onPick, onSelect }: {
  places: Place[]; center: [number, number]; picked: LatLng | null; pickedRadius: number; selectedId?: string | null;
  onPick: (p: LatLng) => void; onSelect: (p: Place) => void;
}) {
  return (
    // Leaflet is direction-agnostic; keep the map itself LTR so controls/tiles behave
    <div dir="ltr" className="overflow-hidden rounded-xl border border-slate-200" role="application" aria-label={s.mapHint}>
      <MapContainer center={picked ? [picked.lat, picked.lng] : center} zoom={12} style={{ height: 380, width: '100%' }} scrollWheelZoom>
        <TileLayer attribution="&copy; OpenStreetMap contributors" url="https://tile.openstreetmap.org/{z}/{x}/{y}.png" />
        <ClickPicker onPick={onPick} />
        <FlyTo target={picked} />
        {places.filter((p) => p.id !== selectedId).map((p) => (
          <span key={p.id}>
            <Circle center={[p.latitude, p.longitude]} radius={p.radius_m} pathOptions={{ color: '#0f766e', weight: 1, fillOpacity: 0.12 }} />
            <CircleMarker center={[p.latitude, p.longitude]} radius={8} pathOptions={{ color: '#fff', weight: 2, fillColor: '#0f766e', fillOpacity: 1 }} eventHandlers={{ click: () => onSelect(p) }}>
              <Tooltip direction="top">{p.name}</Tooltip>
            </CircleMarker>
          </span>
        ))}
        {picked && (
          <>
            <Circle center={[picked.lat, picked.lng]} radius={pickedRadius} pathOptions={{ color: '#f59e0b', weight: 2, fillOpacity: 0.15 }} />
            <CircleMarker center={[picked.lat, picked.lng]} radius={9} pathOptions={{ color: '#fff', weight: 2, fillColor: '#f59e0b', fillOpacity: 1 }} />
          </>
        )}
      </MapContainer>
    </div>
  );
}
