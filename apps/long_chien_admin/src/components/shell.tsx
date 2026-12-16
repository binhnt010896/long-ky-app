'use client';

import { Gear, MapTrifold, Medal, Shield, UsersThree } from '@phosphor-icons/react';
import Link from 'next/link';
import { usePathname, useRouter } from 'next/navigation';
import { useEffect, type ReactNode } from 'react';

import { useStore } from '@/lib/store';

import { ConfirmHost, ToastHost, confirmDiscard, useUnsaved } from './ui';

const nav = [
  { href: '/heroes', label: 'Tướng', Icon: Medal },
  { href: '/enemies', label: 'Quân địch', Icon: UsersThree },
  { href: '/gear', label: 'Trang bị', Icon: Shield },
  { href: '/stages', label: 'Màn chơi', Icon: MapTrifold },
  { href: '/settings', label: 'Khởi đầu', Icon: Gear },
];

export function Shell({ children }: { children: ReactNode }) {
  const { loaded, loadError, issues, load } = useStore();
  const path = usePathname();
  const router = useRouter();

  useEffect(() => {
    void load();
  }, [load]);

  // Warn before closing the tab with unsaved changes.
  useEffect(() => {
    const warn = (e: BeforeUnloadEvent) => {
      if (useUnsaved.getState().dirty) e.preventDefault();
    };
    addEventListener('beforeunload', warn);
    return () => removeEventListener('beforeunload', warn);
  }, []);

  const errors = issues.filter((i) => i.error).length;
  const warns = issues.length - errors;

  return (
    <div className="shell">
      <nav className="rail" aria-label="Mục">
        <div className="brand">
          <strong>
            Long
            <br />
            Chiến
          </strong>
          <span>quản trị</span>
        </div>
        {nav.map(({ href, label, Icon }) => {
          const active = path.startsWith(href);
          return (
            <Link
              key={href}
              href={href}
              className={`rail-link${active ? ' active' : ''}`}
              aria-current={active ? 'page' : undefined}
              onClick={async (e) => {
                if (!useUnsaved.getState().dirty) return;
                e.preventDefault();
                if (await confirmDiscard()) router.push(href);
              }}
            >
              <Icon size={24} weight={active ? 'fill' : 'regular'} />
              <span>{label}</span>
            </Link>
          );
        })}
        <div hidden={!loaded || !!loadError} className={`health ${errors ? 'bad' : warns ? 'warn' : 'good'}`} title={issues.map((i) => `${i.where}: ${i.message}`).join('\n')}>
          {errors ? `${errors} lỗi` : warns ? `${warns} lưu ý` : 'Không lỗi'}
        </div>
      </nav>
      <div className="page">
        {!loaded ? (
          <div className="center">Đang tải…</div>
        ) : loadError ? (
          <div className="center error-text">
            Không đọc được nội dung: {loadError}
            <br />
            Chạy <code>npm run dev</code> trong apps/long_chien_admin rồi mở lại trang.
          </div>
        ) : (
          children
        )}
      </div>
      <ConfirmHost />
      <ToastHost />
    </div>
  );
}
