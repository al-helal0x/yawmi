// OWNER: Member 2 — neutral notice about an empty location or a timezone other than the device's.
import type { LocationNotice } from './groups';
import { strings } from './strings';

export default function LocationNoticeBox({ notice }: { notice: LocationNotice }) {
  if (!notice.empty && !notice.otherTimezone) return null;
  return (
    <div role="note" className="rounded-xl bg-amber-50 px-3 py-2 text-sm text-amber-800">
      {notice.empty && <p>{strings.notice.noLocation}</p>}
      {notice.otherTimezone && <p>{strings.notice.otherTimezone}</p>}
    </div>
  );
}
