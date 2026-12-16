import { act, screen, waitFor, within } from '@testing-library/react';
import { describe, expect, it, vi } from 'vitest';

import { useMediaSession } from '@/state/media-session';

import { screenFiles } from '../../test/fixtures';
import { renderApp } from '../../test/render';
import { MediaScreen } from './media';

const open = (route = '/media/') => renderApp(<MediaScreen />, { files: screenFiles(), route });
const tiles = () => within(screen.getByRole('list', { name: 'Media' })).getAllByRole('button');

function pngBytes(colorType: number): Uint8Array {
  const b = new Uint8Array(32);
  b.set([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  b[25] = colorType;
  return b;
}

describe('Media library', () => {
  it('lists every referenced path with missing / published state', () => {
    open();
    expect(tiles()).toHaveLength(8);
    expect(screen.getByText('4 missing')).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'eras/era-a/l1.mp4 (missing)' })).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'eras/era-a/cover.png' })).toBeInTheDocument();
  });

  it('searches path or usage; Missing only uses the same rule as the count (B7)', async () => {
    const { user } = open();
    await user.type(screen.getByRole('searchbox', { name: 'Search media' }), 'Person: Đinh');
    expect(tiles()).toHaveLength(2);
    await user.clear(screen.getByRole('searchbox', { name: 'Search media' }));
    act(() => useMediaSession.getState().markReplaced('events/rieng/hero.png', pngBytes(6), 'image/png'));
    await user.click(screen.getByRole('button', { name: 'Missing only' }));
    expect(tiles()).toHaveLength(3);
    expect(screen.getByText('3 missing')).toBeInTheDocument();
  });

  it('?focus= opens that file', async () => {
    open('/media/?focus=eras%2Fera-a%2Fcover.png');
    expect(await screen.findByRole('dialog', { name: 'eras/era-a/cover.png' })).toBeInTheDocument();
  });

  it('upload: same-extension picker, warnings, upload, then Replaced everywhere', async () => {
    const { user, backend } = open();
    await user.click(screen.getByRole('button', { name: 'events/rieng/hero.png (missing)' }));
    const dialog = await screen.findByRole('dialog', { name: 'events/rieng/hero.png' });
    expect(within(dialog).getByText('Not published yet — no preview to show.')).toBeInTheDocument();
    const input = within(dialog).getByLabelText('Choose a .png file') as HTMLInputElement;
    expect(input.accept).toBe('.png');
    const file = new File([pngBytes(2) as BlobPart], 'new.png', { type: 'image/png' });
    await user.upload(input, file);
    expect(await within(dialog).findByText(/New: 100×100/)).toBeInTheDocument();
    await user.click(within(dialog).getByRole('button', { name: 'Upload' }));
    await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
    expect(backend.media['events/rieng/hero.png']).toEqual(pngBytes(2));
    expect(screen.getByRole('button', { name: 'events/rieng/hero.png (replaced)' })).toBeInTheDocument();
  });

  it('an upload error is shown and nothing is marked replaced', async () => {
    const { user, backend } = open();
    backend.failNext['PUT /media'] = { status: 415, error: 'Unsupported type' };
    await user.click(screen.getByRole('button', { name: 'events/rieng/hero.png (missing)' }));
    const dialog = await screen.findByRole('dialog');
    await user.upload(within(dialog).getByLabelText('Choose a .png file'), new File([pngBytes(6) as BlobPart], 'x.png'));
    await user.click(within(dialog).getByRole('button', { name: 'Upload' }));
    expect(await within(dialog).findByText('Upload failed: Unsupported type')).toBeInTheDocument();
    expect(useMediaSession.getState().replaced['events/rieng/hero.png']).toBeUndefined();
  });

  it('warns when a transparent image would be replaced by an opaque one', async () => {
    const { user } = open();
    act(() => useMediaSession.getState().markReplaced('people/person-3-full.png', pngBytes(6), 'image/png'));
    await user.click(screen.getByRole('button', { name: 'people/person-3-full.png (replaced)' }));
    const dialog = await screen.findByRole('dialog');
    await user.upload(within(dialog).getByLabelText('Choose a .png file'), new File([pngBytes(2) as BlobPart], 'flat.png'));
    expect(await within(dialog).findByText(/this will flatten it opaque/)).toBeInTheDocument();
  });

  it('download original saves the R2 bytes', async () => {
    const files = screenFiles();
    const { user, backend } = renderApp(<MediaScreen />, { files, route: '/media/' });
    backend.media['events/rieng/hero.png'] = new Uint8Array(2 * 1024 * 1024);
    const click = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => {});
    await user.click(screen.getByRole('button', { name: 'events/rieng/hero.png (missing)' }));
    const dialog = await screen.findByRole('dialog');
    await user.click(within(dialog).getByRole('button', { name: /Download original/ }));
    expect(await within(dialog).findByText(/Downloaded original: 2.0 MB/)).toBeInTheDocument();
    expect(click).toHaveBeenCalled();
    click.mockRestore();
  });

  it('download failure is reported', async () => {
    const { user } = open();
    await user.click(screen.getByRole('button', { name: 'events/rieng/hero.png (missing)' }));
    const dialog = await screen.findByRole('dialog');
    await user.click(within(dialog).getByRole('button', { name: /Download original/ }));
    expect(await within(dialog).findByText('Download failed: not found')).toBeInTheDocument();
  });
});
