import '@testing-library/jest-dom/vitest';
import 'fake-indexeddb/auto';
import { cleanup } from '@testing-library/react';
import React, { useSyncExternalStore } from 'react';
import { afterEach, vi } from 'vitest';

import { router } from './router';

afterEach(() => cleanup());

vi.mock('next/navigation', () => {
  const subscribe = (l: () => void) => {
    router.listeners.add(l);
    return () => router.listeners.delete(l);
  };
  return {
    useRouter: () => router,
    usePathname: () => useSyncExternalStore(subscribe, () => router.pathname),
    useSearchParams: () => useSyncExternalStore(subscribe, () => router.search),
  };
});

type LinkProps = Omit<React.AnchorHTMLAttributes<HTMLAnchorElement>, 'href'> & { href: string };

vi.mock('next/link', () => ({
  default: React.forwardRef<HTMLAnchorElement, LinkProps>(function Link({ href, children, onClick, ...rest }, ref) {
    return React.createElement(
      'a',
      {
        ...rest,
        ref,
        href,
        onClick: (e: React.MouseEvent<HTMLAnchorElement>) => {
          onClick?.(e);
          if (!e.defaultPrevented) {
            e.preventDefault();
            router.push(href);
          }
        },
      },
      children,
    );
  }),
}));

vi.mock('@/lib/auth/auth-service', async (orig) => {
  const real = await orig<typeof import('@/lib/auth/auth-service')>();
  return {
    authErrorMessage: real.authErrorMessage,
    onSessionChange: vi.fn(() => () => {}),
    signInWithGoogle: vi.fn(async () => {}),
    signInWithPassword: vi.fn(async () => {}),
    signOut: vi.fn(async () => {}),
    changeOwnPassword: vi.fn(async () => {}),
    currentIdToken: vi.fn(async () => 'test-token'),
  };
});

// jsdom gaps that Radix / CodeMirror / media code touch.
const g = globalThis as Record<string, unknown>;
g.ResizeObserver ??= class {
  observe() {}
  unobserve() {}
  disconnect() {}
};
if (typeof window !== 'undefined') {
  window.HTMLElement.prototype.scrollIntoView ??= function () {};
  window.HTMLElement.prototype.hasPointerCapture ??= () => false;
  window.HTMLElement.prototype.releasePointerCapture ??= () => {};
  window.matchMedia ??= ((q: string) => ({
    matches: false,
    media: q,
    onchange: null,
    addListener() {},
    removeListener() {},
    addEventListener() {},
    removeEventListener() {},
    dispatchEvent: () => false,
  })) as unknown as typeof window.matchMedia;
  let n = 0;
  URL.createObjectURL = vi.fn(() => `blob:mock-${++n}`);
  URL.revokeObjectURL = vi.fn();
  g.createImageBitmap ??= vi.fn(async () => ({ width: 100, height: 100, close() {} }));
  document.createRange = () => {
    const range = new Range();
    range.getBoundingClientRect = () => ({ x: 0, y: 0, width: 0, height: 0, top: 0, left: 0, right: 0, bottom: 0, toJSON() {} }) as DOMRect;
    range.getClientRects = () => ({ item: () => null, length: 0, [Symbol.iterator]: [][Symbol.iterator] }) as unknown as DOMRectList;
    return range;
  };
}
