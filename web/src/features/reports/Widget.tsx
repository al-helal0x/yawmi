// Member 3 — common frame for every dashboard widget: small title + main value + short description + empty state.
import type { ReactNode } from 'react';
import { Card } from '@/shared/ui';

export default function Widget({ title, value, desc, empty, className = '', children }: { title: string; value?: ReactNode; desc?: string; empty?: string | null; className?: string; children?: ReactNode }) {
  return (
    <Card className={`flex min-w-0 flex-col ${className}`}>
      <div className="flex items-baseline justify-between gap-2">
        <h2 className="text-sm font-medium text-muted">{title}</h2>
        {value != null && <div className="text-lg font-bold">{value}</div>}
      </div>
      {desc && <p className="mb-2 text-xs text-muted">{desc}</p>}
      {empty ? <div className="flex flex-1 items-center justify-center p-6 text-center text-sm text-muted">{empty}</div> : children}
    </Card>
  );
}
