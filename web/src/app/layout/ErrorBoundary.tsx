// OWNER: Member 2 — catches render errors so one broken page never blanks the whole app.
import { Component, type ErrorInfo, type ReactNode } from 'react';
import { Button, Card } from '@/shared/ui';
import { strings } from './strings';

interface Props { children: ReactNode }
interface State { failed: boolean }

export default class ErrorBoundary extends Component<Props, State> {
  state: State = { failed: false };
  static getDerivedStateFromError(): State { return { failed: true }; }
  componentDidCatch(error: Error, info: ErrorInfo) { console.error('[yawmi] render error', error, info.componentStack); }
  render() {
    if (!this.state.failed) return this.props.children;
    return (
      <div className="flex h-full items-center justify-center p-6">
        <Card className="max-w-sm text-center">
          <div className="text-lg font-bold">{strings.errorTitle}</div>
          <p className="mt-1 text-sm text-muted">{strings.errorBody}</p>
          <div className="mt-4 flex justify-center gap-2">
            <Button onClick={() => this.setState({ failed: false })}>{strings.errorRetry}</Button>
            <Button variant="ghost" onClick={() => { window.location.assign('/today'); }}>{strings.errorHome}</Button>
          </div>
        </Card>
      </div>
    );
  }
}
