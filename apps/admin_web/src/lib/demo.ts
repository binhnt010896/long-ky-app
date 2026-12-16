/**
 * Local demo mode (`npm run demo`): the real UI against an in-browser fake
 * Worker loaded with the repo's own content, and a fake sign-in. For seeing
 * and testing the CMS without credentials. `next build` refuses to build with
 * it on (next.config.ts), so it can never ship.
 */
import { FakeBackend } from './api/fake-backend';

export const DEMO = process.env.NEXT_PUBLIC_CMS_DEMO === '1';

let backend: Promise<FakeBackend> | null = null;

function load(): Promise<FakeBackend> {
  backend ??= fetch('/demo-content.json')
    .then((r) => r.json() as Promise<Record<string, string>>)
    .then((files) => new FakeBackend({ files, sha: 'demo-sha', runMs: 4000 }));
  return backend;
}

export const demoFetch: typeof fetch = async (input, init) => (await load()).fetch(input, init);
