import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';

import { Button, ConfirmDialog } from './ui';

describe('ui', () => {
  it('Button loading is disabled and busy', () => {
    render(<Button loading>Save</Button>);
    expect(screen.getByRole('button', { name: 'Save' })).toBeDisabled();
    expect(screen.getByRole('button', { name: 'Save' })).toHaveAttribute('aria-busy', 'true');
  });

  it('ConfirmDialog with typeToConfirm only enables on the exact text, and resets on close', async () => {
    const onConfirm = vi.fn();
    const onOpenChange = vi.fn();
    const { rerender } = render(<ConfirmDialog open onOpenChange={onOpenChange} title="Delete era" typeToConfirm="au-lac" onConfirm={onConfirm} />);
    const del = screen.getByRole('button', { name: 'Delete' });
    expect(del).toBeDisabled();
    await userEvent.type(screen.getByRole('textbox'), 'au-la');
    expect(del).toBeDisabled();
    await userEvent.type(screen.getByRole('textbox'), 'c');
    await userEvent.click(del);
    expect(onConfirm).toHaveBeenCalledTimes(1);
    expect(onOpenChange).toHaveBeenCalledWith(false);
    rerender(<ConfirmDialog open onOpenChange={onOpenChange} title="Delete era" typeToConfirm="au-lac" onConfirm={onConfirm} />);
    expect(screen.getByRole('textbox')).toHaveValue('');
  });
});
