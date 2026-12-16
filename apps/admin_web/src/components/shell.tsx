'use client';

import * as Menu from '@radix-ui/react-dropdown-menu';
import {
  CaretUpDown,
  CloudArrowUp,
  FilmStrip,
  Key,
  ListBullets,
  MagnifyingGlass,
  Palette,
  SignOut,
  SquaresFour,
  Tree,
  UserCircle,
  Users,
  UserGear,
} from '@phosphor-icons/react';
import { usePathname } from 'next/navigation';
import { useEffect, useState, type ReactNode } from 'react';

import { isDirty, pendingChanges } from '@/lib/content/draft';
import { useDraftStore } from '@/state/draft-store';
import { useSession } from '@/state/session';
import { useUnsaved } from '@/state/unsaved';
import { useValidation } from '@/state/validation';

import { AppearanceDialog, ChangePasswordDialog } from './account';
import { CommandPalette } from './command-palette';
import { GuardedLink } from './guarded-link';
import { RestoreBanner } from './restore-banner';

const NAV = [
  { href: '/', label: 'Overview', icon: SquaresFour, match: (p: string) => p === '/' },
  { href: '/eras/', label: 'Content', icon: Tree, match: (p: string) => p.startsWith('/era') },
  { href: '/events/', label: 'Events', icon: ListBullets, match: (p: string) => p.startsWith('/events') },
  { href: '/people/', label: 'People', icon: Users, match: (p: string) => p.startsWith('/people') },
  { href: '/media/', label: 'Media', icon: FilmStrip, match: (p: string) => p.startsWith('/media') },
  { href: '/publish/', label: 'Publish', icon: CloudArrowUp, match: (p: string) => p.startsWith('/publish') },
];

export function Shell({ children }: { children: ReactNode }) {
  const pathname = usePathname() ?? '/';
  const { me, user, signOut } = useSession();
  const draft = useDraftStore((s) => s.draft);
  const { result, pending: validating } = useValidation();
  const [palette, setPalette] = useState(false);
  const [appearance, setAppearance] = useState(false);
  const [password, setPassword] = useState(false);
  const isSuper = me?.role === 'superadmin';

  // ⌘K / Ctrl+K anywhere.
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') {
        e.preventDefault();
        setPalette((o) => !o);
      }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, []);

  // Closing the tab with staged-but-uncommitted edits, or unstaged form edits.
  useEffect(() => {
    const onUnload = (e: BeforeUnloadEvent) => {
      const d = useDraftStore.getState().draft;
      if ((d && isDirty(d)) || useUnsaved.getState().anyDirty()) {
        e.preventDefault();
        e.returnValue = '';
      }
    };
    window.addEventListener('beforeunload', onUnload);
    return () => window.removeEventListener('beforeunload', onUnload);
  }, []);

  const pendingCount = draft ? Object.keys(pendingChanges(draft)).length : 0;
  const issueCount = result?.issues.length ?? 0;
  const tone = validating ? 'busy' : !result ? undefined : issueCount ? 'danger' : 'ok';

  const nav = isSuper ? [...NAV, { href: '/admins/', label: 'Admins', icon: UserGear, match: (p: string) => p.startsWith('/admins') }] : NAV;

  return (
    <div className="shell">
      <aside className="rail" aria-label="Main">
        <GuardedLink href="/" className="brand">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src="/long-ky-logo.png" alt="" width={36} height={36} />
          <span className="brand-text">
            <span className="brand-name">Long Ký</span>
            <br />
            <span className="brand-sub">Content desk</span>
          </span>
        </GuardedLink>
        <button type="button" className="jump" onClick={() => setPalette(true)} aria-label="Jump to (Ctrl+K)">
          <MagnifyingGlass size={16} aria-hidden /> <span className="jump-label">Jump to…</span>
          <kbd>⌘K</kbd>
        </button>
        <nav className="nav" aria-label="Sections">
          {nav.map(({ href, label, icon: Icon, match }) => (
            <GuardedLink key={href} href={href} aria-current={match(pathname) ? 'page' : undefined} aria-label={label}>
              <Icon size={18} aria-hidden /> <span>{label}</span>
            </GuardedLink>
          ))}
        </nav>
        <div className="tray" aria-label="Staged changes">
          <div className="tray-status" aria-live="polite">
            <span className="dot" data-tone={tone} aria-hidden />
            <span>
              {pendingCount === 0 ? 'Nothing staged' : `${pendingCount} file${pendingCount === 1 ? '' : 's'} staged`}
              {result && (
                <span className="muted">
                  {' · '}
                  {validating ? 'checking…' : issueCount ? `${issueCount} issue${issueCount === 1 ? '' : 's'}` : 'valid'}
                </span>
              )}
            </span>
          </div>
          {pendingCount > 0 && (
            <GuardedLink href="/publish/" className="btn btn-sm btn-primary">
              Review &amp; publish →
            </GuardedLink>
          )}
          <Menu.Root>
            <Menu.Trigger asChild>
              <button type="button" className="btn btn-ghost btn-sm" style={{ justifyContent: 'flex-start', minWidth: 0 }} aria-label="Account menu">
                <UserCircle size={18} aria-hidden className="account-icon" />
                <span className="account-email truncate">{user?.email ?? 'Account'}</span>
                <CaretUpDown size={14} aria-hidden style={{ marginLeft: 'auto', flex: 'none' }} />
              </button>
            </Menu.Trigger>
            <Menu.Portal>
              <Menu.Content className="menu" side="top" align="start" sideOffset={6}>
                <div className="menu-label">
                  {user?.email}
                  <br />
                  {me?.role === 'superadmin' ? 'Superadmin' : 'Admin'}
                </div>
                <Menu.Separator className="menu-sep" />
                <Menu.Item className="menu-item" onSelect={() => setAppearance(true)}>
                  <Palette size={16} /> Appearance
                </Menu.Item>
                {user?.provider === 'password' && (
                  <Menu.Item className="menu-item" onSelect={() => setPassword(true)}>
                    <Key size={16} /> Change password
                  </Menu.Item>
                )}
                <Menu.Item
                  className="menu-item"
                  onSelect={() => {
                    const d = useDraftStore.getState().draft;
                    if (d && isDirty(d) && !window.confirm('Signing out discards your staged changes. Sign out anyway?')) return;
                    void signOut();
                  }}
                >
                  <SignOut size={16} /> Sign out
                </Menu.Item>
              </Menu.Content>
            </Menu.Portal>
          </Menu.Root>
        </div>
      </aside>
      <main className="main" id="main">
        {user && <RestoreBanner uid={user.uid} />}
        {children}
      </main>
      <CommandPalette open={palette} onOpenChange={setPalette} isSuperadmin={isSuper} />
      <AppearanceDialog open={appearance} onOpenChange={setAppearance} />
      <ChangePasswordDialog open={password} onOpenChange={setPassword} />
    </div>
  );
}
