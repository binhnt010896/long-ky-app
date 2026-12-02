import { vi } from 'vitest';

/** A controllable stand-in for next/navigation. */
export const router = {
  pathname: '/',
  search: new URLSearchParams(),
  push: vi.fn((href: string) => router.go(href)),
  replace: vi.fn((href: string) => router.go(href)),
  back: vi.fn(),
  prefetch: vi.fn(),
  refresh: vi.fn(),
  listeners: new Set<() => void>(),
  go(href: string) {
    const u = new URL(href, 'http://cms.test');
    router.pathname = u.pathname;
    router.search = u.searchParams;
    router.listeners.forEach((l) => l());
  },
  reset(href = '/') {
    router.push.mockClear();
    router.replace.mockClear();
    const u = new URL(href, 'http://cms.test');
    router.pathname = u.pathname;
    router.search = u.searchParams;
  },
};
