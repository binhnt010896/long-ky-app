'use client';

import type { ReactNode } from 'react';

import { AuthGate } from '@/screens/gate';

export default function ShellLayout({ children }: { children: ReactNode }) {
  return <AuthGate>{children}</AuthGate>;
}
