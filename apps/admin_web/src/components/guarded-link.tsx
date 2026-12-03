'use client';

import Link from 'next/link';
import type { ComponentProps } from 'react';

import { confirmDiscardUnstaged } from '@/state/unsaved';

/** next/link that asks before discarding unstaged form edits. */
export function GuardedLink(props: ComponentProps<typeof Link>) {
  return (
    <Link
      {...props}
      onClick={(e) => {
        if (!confirmDiscardUnstaged()) {
          e.preventDefault();
          return;
        }
        props.onClick?.(e);
      }}
    />
  );
}
