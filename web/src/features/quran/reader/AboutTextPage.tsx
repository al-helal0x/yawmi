// Member 3 (phase 4, round H) — /quran/read/about: source, link and the notice carried by the text file.
import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { Card, PageHeader } from '@/shared/ui';
import { loadQuranNotice } from './quranText';
import { strings as s } from './strings';

export default function AboutTextPage() {
  const [notice, setNotice] = useState<string | null>(null);
  const [failed, setFailed] = useState(false);
  useEffect(() => { loadQuranNotice().then(setNotice, () => setFailed(true)); }, []);
  return (
    <div className="mx-auto max-w-3xl space-y-4">
      <PageHeader title={s.about} actions={<Link to="/quran/read" className="inline-flex min-h-11 items-center text-sm text-brand">{s.back}</Link>} />
      <Card className="space-y-3">
        <p className="text-sm">{s.aboutBody}</p>
        <a href="https://tanzil.net" target="_blank" rel="noreferrer" dir="ltr" className="inline-flex min-h-11 items-center text-sm text-brand underline">{s.aboutLink}</a>
        <h2 className="font-medium">{s.notice}</h2>
        {notice !== null
          ? <pre dir="ltr" className="overflow-x-auto whitespace-pre-wrap text-left text-xs text-muted">{notice}</pre>
          : <p className="text-sm text-muted" role="status">{failed ? s.unavailable : s.loading}</p>}
      </Card>
    </div>
  );
}
