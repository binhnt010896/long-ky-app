'use client';

import * as RDialog from '@radix-ui/react-dialog';
import { Command } from 'cmdk';
import { useRouter } from 'next/navigation';
import { useEffect, useMemo, useState } from 'react';

import { buildJumpIndex, matchJump, type JumpEntry } from '@/lib/search/jump-index';
import { useDraftStore } from '@/state/draft-store';
import { confirmDiscardUnstaged } from '@/state/unsaved';

/** ⌘K / Ctrl+K: jump to any era, period, person, event, media path or screen. */
export function CommandPalette({ open, onOpenChange, isSuperadmin }: { open: boolean; onOpenChange: (o: boolean) => void; isSuperadmin: boolean }) {
  const router = useRouter();
  const draft = useDraftStore((s) => s.draft);
  const reload = useDraftStore((s) => s.reload);
  const [q, setQ] = useState('');
  const index = useMemo(() => buildJumpIndex(draft, { isSuperadmin }), [draft, isSuperadmin]);
  const results = useMemo(() => matchJump(index, q, 60), [index, q]);

  useEffect(() => {
    if (!open) setQ('');
  }, [open]);

  const go = (e: JumpEntry) => {
    onOpenChange(false);
    if (e.action === 'reload') {
      if (confirmDiscardUnstaged()) void reload();
      return;
    }
    if (confirmDiscardUnstaged()) router.push(e.href);
  };

  const groups = new Map<string, JumpEntry[]>();
  for (const r of results) groups.set(r.group, [...(groups.get(r.group) ?? []), r]);

  return (
    <RDialog.Root open={open} onOpenChange={onOpenChange}>
      <RDialog.Portal>
        <RDialog.Overlay className="scrim" />
        <RDialog.Content className="dialog cmdk" style={{ top: '18%', transform: 'translate(-50%, 0)' }}>
          <RDialog.Title className="visually-hidden">Jump to</RDialog.Title>
          <RDialog.Description className="visually-hidden">Search eras, periods, people, events, media and screens.</RDialog.Description>
          <Command shouldFilter={false} label="Jump to">
            <Command.Input autoFocus value={q} onValueChange={setQ} placeholder="Jump to an era, person, event, path…" />
            <Command.List>
              <Command.Empty>Nothing matches.</Command.Empty>
              {[...groups].map(([group, items]) => (
                <Command.Group key={group} heading={group}>
                  {items.map((e) => (
                    <Command.Item key={e.key} value={e.key} onSelect={() => go(e)}>
                      <span className="truncate" style={{ flex: 1 }}>
                        {e.label}
                      </span>
                      {e.sub && <span className="xsmall muted mono truncate">{e.sub}</span>}
                    </Command.Item>
                  ))}
                </Command.Group>
              ))}
            </Command.List>
          </Command>
        </RDialog.Content>
      </RDialog.Portal>
    </RDialog.Root>
  );
}
