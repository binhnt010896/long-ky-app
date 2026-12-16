import { screen, waitFor, within } from '@testing-library/react';
import { describe, expect, it } from 'vitest';

import { FakeBackend } from '@/lib/api/fake-backend';

import { screenFiles } from '../../test/fixtures';
import { renderApp } from '../../test/render';
import { AdminsScreen } from './admins';

describe('Admins (superadmin only)', () => {
  it('an admin sees a refusal, not the list', () => {
    renderApp(<AdminsScreen />, { files: screenFiles(), role: 'admin' });
    expect(screen.getByText('Only the superadmin can manage admins.')).toBeInTheDocument();
  });

  it('add → list → set password → remove', async () => {
    const backend = new FakeBackend({ files: screenFiles() });
    const { user } = renderApp(<AdminsScreen />, { files: screenFiles(), backend });
    expect(await screen.findByText(/No admins yet/)).toBeInTheDocument();

    await user.click(screen.getByRole('button', { name: /Add admin/ }));
    let dialog = screen.getByRole('dialog', { name: 'Add admin' });
    const submit = within(dialog).getByRole('button', { name: 'Add admin' });
    await user.type(within(dialog).getByLabelText('Email'), 'Editor@Example.com');
    await user.type(within(dialog).getByLabelText('Password'), 'short');
    expect(submit).toBeDisabled();
    await user.type(within(dialog).getByLabelText('Password'), '-enough');
    await user.click(within(dialog).getByRole('button', { name: 'Show' }));
    expect(within(dialog).getByLabelText('Password')).toHaveAttribute('type', 'text');
    await user.click(submit);
    expect(await screen.findByRole('cell', { name: 'editor@example.com' })).toBeInTheDocument();
    expect(backend.admins[0]).toMatchObject({ email: 'editor@example.com', createdBy: 'binhnt.010896@gmail.com' });

    await user.click(screen.getByRole('button', { name: 'Set a new password for editor@example.com' }));
    dialog = screen.getByRole('dialog', { name: /New password for editor@example.com/ });
    expect(dialog).toHaveTextContent('signed out everywhere');
    await user.type(within(dialog).getByLabelText('Password'), 'brand-new-pass');
    await user.click(within(dialog).getByRole('button', { name: 'Set password' }));
    expect(await screen.findByText('New password set for editor@example.com.')).toBeInTheDocument();

    await user.click(screen.getByRole('button', { name: 'Remove editor@example.com' }));
    await user.click(within(screen.getByRole('dialog', { name: 'Remove admin' })).getByRole('button', { name: 'Remove' }));
    await waitFor(() => expect(backend.admins).toEqual([]));
    expect(await screen.findByText(/No admins yet/)).toBeInTheDocument();
  });

  it('shows the Worker’s error in the dialog (e.g. duplicate)', async () => {
    const backend = new FakeBackend({ files: screenFiles() });
    backend.admins.push({ email: 'a@b.co', uid: 'u', createdAt: '2026-12-01T00:00:00Z', createdBy: 'x' });
    const { user } = renderApp(<AdminsScreen />, { files: screenFiles(), backend });
    await screen.findByRole('cell', { name: 'a@b.co' });
    await user.click(screen.getByRole('button', { name: /Add admin/ }));
    const dialog = screen.getByRole('dialog', { name: 'Add admin' });
    await user.type(within(dialog).getByLabelText('Email'), 'a@b.co');
    await user.type(within(dialog).getByLabelText('Password'), 'long-enough');
    await user.click(within(dialog).getByRole('button', { name: 'Add admin' }));
    expect(await within(dialog).findByRole('alert')).toHaveTextContent('That email is already an admin');
  });

  it('a load failure offers Retry', async () => {
    const backend = new FakeBackend({ files: screenFiles() });
    backend.failNext['GET /admins'] = { status: 501, error: 'Managing admins needs the FIREBASE_SA_KEY secret' };
    const { user } = renderApp(<AdminsScreen />, { files: screenFiles(), backend });
    expect(await screen.findByText(/needs the FIREBASE_SA_KEY secret/)).toBeInTheDocument();
    await user.click(screen.getByRole('button', { name: 'Retry' }));
    expect(await screen.findByText(/No admins yet/)).toBeInTheDocument();
  });
});
