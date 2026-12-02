import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';

import * as auth from '@/lib/auth/auth-service';

import { ChangePasswordDialog } from './account';
import { Toaster, TooltipProvider } from './ui';

const open = () => {
  const onOpenChange = vi.fn();
  render(
    <TooltipProvider>
      <ChangePasswordDialog open onOpenChange={onOpenChange} />
      <Toaster />
    </TooltipProvider>,
  );
  return onOpenChange;
};

describe('ChangePasswordDialog', () => {
  it('needs the current password, 8+ characters, and a matching repeat', async () => {
    const onOpenChange = open();
    const submit = screen.getByRole('button', { name: 'Change password' });
    await userEvent.type(screen.getByLabelText('Current password'), 'old-pass');
    await userEvent.type(screen.getByLabelText('New password'), 'short');
    expect(screen.getByRole('alert')).toHaveTextContent('At least 8 characters.');
    await userEvent.type(screen.getByLabelText('New password'), '-but-long');
    await userEvent.type(screen.getByLabelText('New password again'), 'different!');
    expect(screen.getByRole('alert')).toHaveTextContent('The two new passwords differ.');
    expect(submit).toBeDisabled();
    await userEvent.clear(screen.getByLabelText('New password again'));
    await userEvent.type(screen.getByLabelText('New password again'), 'short-but-long');
    await userEvent.click(submit);
    expect(auth.changeOwnPassword).toHaveBeenCalledWith('old-pass', 'short-but-long');
    expect(onOpenChange).toHaveBeenCalledWith(false);
    expect(await screen.findByText('Password changed.')).toBeInTheDocument();
  });

  it('shows a wrong current password as a sentence', async () => {
    vi.mocked(auth.changeOwnPassword).mockRejectedValueOnce(Object.assign(new Error('x'), { code: 'auth/invalid-credential' }));
    open();
    await userEvent.type(screen.getByLabelText('Current password'), 'wrong');
    await userEvent.type(screen.getByLabelText('New password'), 'long-enough');
    await userEvent.type(screen.getByLabelText('New password again'), 'long-enough{Enter}');
    expect(await screen.findByRole('alert')).toHaveTextContent('don’t match an admin account');
  });
});
