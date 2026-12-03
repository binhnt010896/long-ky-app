import { render, type RenderResult } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import type { ReactElement } from 'react';

import { Toaster, TooltipProvider } from '@/components/ui';
import { CmsApiClient, type Role } from '@/lib/api/cms-api-client';
import { FakeBackend } from '@/lib/api/fake-backend';
import { draftFromLoad } from '@/lib/content/draft';
import { useDraftStore } from '@/state/draft-store';
import { useMediaSession } from '@/state/media-session';
import { setApi } from '@/state/services';
import { StaticSession } from '@/state/session';
import { useUnsaved } from '@/state/unsaved';
import { resetValidation } from '@/state/validation';
import { useToasts } from '@/components/ui';

import { router } from './router';

export interface RenderOpts {
  files: Record<string, string>;
  route?: string;
  role?: Role;
  provider?: string;
  backend?: FakeBackend;
}

/** Renders a screen with a loaded draft, a fake Worker, and a fixed session. */
export function renderApp(ui: ReactElement, opts: RenderOpts): RenderResult & { backend: FakeBackend; user: ReturnType<typeof userEvent.setup> } {
  const backend = opts.backend ?? new FakeBackend({ files: opts.files, role: opts.role });
  setApi(new CmsApiClient({ baseUrl: 'https://api.test', idToken: async () => 't', fetch: backend.fetch }));
  router.reset(opts.route ?? '/');
  useDraftStore.setState({ status: 'ready', draft: draftFromLoad(backend.sha, { ...opts.files }), error: null, owner: 'test-uid' });
  useMediaSession.setState({ replaced: {} });
  useUnsaved.setState({ dirty: {} });
  useToasts.setState({ items: [] });
  resetValidation();
  const user = userEvent.setup();
  const r = render(
    <StaticSession
      value={{
        me: { email: 'binhnt.010896@gmail.com', role: opts.role ?? 'superadmin' },
        user: { uid: 'test-uid', email: opts.role === 'admin' ? 'ed@x.com' : 'binhnt.010896@gmail.com', provider: opts.provider ?? 'google.com' },
      }}
    >
      <TooltipProvider>
        {ui}
        <Toaster />
      </TooltipProvider>
    </StaticSession>,
  );
  return { ...r, backend, user };
}

export const currentDraft = () => useDraftStore.getState().draft!;
