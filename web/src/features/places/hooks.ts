// Member 3 — data access for places & trips.
import { useRows, useSoftDelete, useUpsertRow } from '@/shared/lib/useTable';
import { pick } from '../ideas/ui';
import type { Place } from '@/shared/types/entities';

export const PLACE_FIELDS = ['id', 'name', 'kind', 'latitude', 'longitude', 'radius_m', 'note', 'prayer_venue'] as const;
export const placePayload = (p: Place) => pick(p, PLACE_FIELDS);

export const usePlaces = () => useRows('places');
export const useSavePlace = () => useUpsertRow('places');
export const useDeletePlace = () => useSoftDelete('places');
export const useTrips = () => useRows('trips');
export const useSaveTrip = () => useUpsertRow('trips');
export const useDeleteTrip = () => useSoftDelete('trips');

/** fallback map centre when user_settings has no location (Riyadh) */
export const DEFAULT_CENTER: [number, number] = [24.7136, 46.6753];
