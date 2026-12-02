import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';

import { useDraftStore } from '@/state/draft-store';
import { StaticSession } from '@/state/session';

import { router } from '../../test/router';
import { AuthGate, DraftGate } from './gate';

describe('AuthGate', () => {
  it('signed out → /sign-in', () => {
    router.reset('/');
    render(
      <StaticSession value={{ status: 'signed-out' }}>
        <AuthGate>secret</AuthGate>
      </StaticSession>,
    );
    expect(router.replace).toHaveBeenCalledWith('/sign-in/');
    expect(screen.queryByText('secret')).toBeNull();
  });

  it('forbidden → explains and offers sign out', async () => {
    const signOut = vi.fn(async () => {});
    render(
      <StaticSession value={{ status: 'forbidden', error: 'friend@gmail.com is not allowed to use the CMS', signOut }}>
        <AuthGate>secret</AuthGate>
      </StaticSession>,
    );
    expect(screen.getByRole('heading', { name: 'No access' })).toBeInTheDocument();
    expect(screen.getByText(/not allowed to use the CMS/)).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Sign out' }));
    expect(signOut).toHaveBeenCalled();
  });

  it('network error → Try again', async () => {
    const retry = vi.fn();
    render(
      <StaticSession value={{ status: 'error', error: 'Failed to fetch', retry }}>
        <AuthGate>secret</AuthGate>
      </StaticSession>,
    );
    await userEvent.click(screen.getByRole('button', { name: 'Try again' }));
    expect(retry).toHaveBeenCalled();
  });

  it('checking → spinner', () => {
    render(
      <StaticSession value={{ status: 'authorising' }}>
        <AuthGate>secret</AuthGate>
      </StaticSession>,
    );
    expect(screen.getByRole('status')).toHaveTextContent('Checking access');
  });
});

describe('DraftGate', () => {
  it('loading, error with Retry, then content', async () => {
    useDraftStore.setState({ status: 'loading', draft: null, error: null });
    const { rerender } = render(<DraftGate>content</DraftGate>);
    expect(screen.getByRole('status')).toHaveTextContent('Loading content from main');
    const reload = vi.fn(async () => {});
    useDraftStore.setState({ status: 'error', error: 'GitHub API GET → 502', reload });
    rerender(<DraftGate>content</DraftGate>);
    expect(screen.getByRole('alert')).toHaveTextContent('GitHub API GET → 502');
    await userEvent.click(screen.getByRole('button', { name: 'Retry' }));
    expect(reload).toHaveBeenCalled();
  });
});
