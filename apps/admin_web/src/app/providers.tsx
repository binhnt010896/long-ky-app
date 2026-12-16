'use client';

import { useEffect, type ReactNode } from 'react';

import { Toaster, TooltipProvider } from '@/components/ui';
import { SessionProvider } from '@/state/session';
import { useTheme } from '@/state/theme';

export function Providers({ children }: { children: ReactNode }) {
  const hydrate = useTheme((s) => s.hydrate);
  useEffect(() => hydrate(), [hydrate]);
  return (
    <SessionProvider>
      <TooltipProvider delayDuration={700}>
        {children}
        <Toaster />
      </TooltipProvider>
    </SessionProvider>
  );
}
