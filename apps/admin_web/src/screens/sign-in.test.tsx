import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';

import * as auth from '@/lib/auth/auth-service';
import { StaticSession } from '@/state/session';

import { router } from '../../test/router';
import { SignInScreen } from './sign-in';

const renderSignIn = (status: 'signed-out' | 'ready' = 'signed-out') =>
  render(
    <StaticSession value={{ status, user: null, me: null }}>
      <SignInScreen />
    </StaticSession>,
  );

describe('Sign in', () => {
  it('Google for the superadmin', async () => {
    router.reset('/sign-in/');
    renderSignIn();
    await userEvent.click(screen.getByRole('button', { name: /Sign in with Google/ }));
    expect(auth.signInWithGoogle).toHaveBeenCalled();
  });

  it('email + password for admins', async () => {
    renderSignIn();
    const signIn = screen.getByRole('button', { name: 'Sign in' });
    expect(signIn).toBeDisabled();
    await userEvent.type(screen.getByLabelText('Email'), 'ed@x.com');
    await userEvent.type(screen.getByLabelText('Password'), 'secret-123');
    await userEvent.click(signIn);
    expect(auth.signInWithPassword).toHaveBeenCalledWith('ed@x.com', 'secret-123');
  });

  it.each([
    ['auth/invalid-credential', 'That email and password don’t match an admin account.'],
    ['auth/popup-blocked', 'The browser blocked the Google window. Allow pop-ups for this site and try again.'],
    ['auth/too-many-requests', 'Too many attempts. Wait a few minutes, then try again.'],
  ])('maps %s to a sentence', async (code, text) => {
    vi.mocked(auth.signInWithGoogle).mockRejectedValueOnce(Object.assign(new Error('x'), { code }));
    renderSignIn();
    await userEvent.click(screen.getByRole('button', { name: /Sign in with Google/ }));
    expect(await screen.findByRole('alert')).toHaveTextContent(text);
  });

  it('a signed-in visitor is sent to the overview', () => {
    router.reset('/sign-in/');
    renderSignIn('ready');
    expect(router.replace).toHaveBeenCalledWith('/');
  });
});

describe('authErrorMessage', () => {
  it.each([
    ['auth/wrong-password', /don’t match/],
    ['auth/user-not-found', /don’t match/],
    ['auth/popup-closed-by-user', /closed before/],
    ['auth/network-request-failed', /No connection/],
    ['auth/weak-password', /at least 8/],
    ['auth/requires-recent-login', /Sign in again/],
    ['auth/user-disabled', /turned off/],
  ])('%s', (code, re) => {
    expect(auth.authErrorMessage({ code })).toMatch(re);
  });
  it('falls back to the message, then a default', () => {
    expect(auth.authErrorMessage({ message: 'boom' })).toBe('boom');
    expect(auth.authErrorMessage(null)).toBe('Sign-in failed.');
  });
});
