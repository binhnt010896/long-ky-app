import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';

import type { NarrationClip } from '@/lib/media/narration';

import { NarrationBadge, NarrationPanel, type ClipPlayer } from './narration';
import { TooltipProvider } from './ui';

const clip: NarrationClip = { kind: 'events', slug: 'bach-dang', text: 'Năm 938…', chars: 120, hash: 'abc', status: 'done', durationSecs: 75 };

function fakePlayer() {
  let onChange = () => {};
  const p: ClipPlayer & { emit: () => void } = {
    playing: false,
    position: 0,
    duration: 75,
    error: null,
    toggle: vi.fn(() => {
      p.playing = !p.playing;
      onChange();
    }),
    seek: vi.fn((s: number) => {
      p.position = s;
      onChange();
    }),
    dispose: vi.fn(),
    emit: () => onChange(),
  };
  const factory = vi.fn((_url: string, cb: () => void) => {
    onChange = cb;
    return p;
  });
  return { p, factory };
}

const wrap = (ui: React.ReactNode) => render(<TooltipProvider>{ui}</TooltipProvider>);

describe('NarrationPanel', () => {
  it('empty and queued states', () => {
    const { rerender } = wrap(<NarrationPanel clip={null} />);
    expect(screen.getByText('No narration for this item.')).toBeInTheDocument();
    rerender(
      <TooltipProvider>
        <NarrationPanel clip={{ ...clip, status: 'pending' }} />
      </TooltipProvider>,
    );
    expect(screen.getByText('Narration is queued but not generated yet.')).toBeInTheDocument();
  });

  it('creates the player on first play, toggles, seeks, and shows errors', async () => {
    const { p, factory } = fakePlayer();
    wrap(<NarrationPanel clip={clip} playerFactory={factory} />);
    expect(factory).not.toHaveBeenCalled();
    expect(screen.getByText('0:00 / 1:15')).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Play' }));
    expect(factory).toHaveBeenCalledWith('https://media.binh-nt.dev/audio/vi/events/bach-dang.mp3?v=abc', expect.any(Function));
    expect(screen.getByRole('button', { name: 'Pause' })).toBeInTheDocument();
    p.seek(61);
    expect(await screen.findByText('1:01 / 1:15')).toBeInTheDocument();
    p.error = 'Could not load the clip — it may not be published to the CDN yet.';
    p.emit();
    expect(await screen.findByRole('alert')).toHaveTextContent('Could not load the clip');
    expect(screen.getByText('120 chars')).toBeInTheDocument();
    expect(screen.getByText('v abc')).toBeInTheDocument();
    expect(screen.getByRole('link', { name: /Open mp3/ })).toHaveAttribute('href', expect.stringContaining('bach-dang.mp3?v=abc'));
  });

  it('copies the clip link', async () => {
    const writeText = vi.fn(async () => {});
    Object.defineProperty(navigator, 'clipboard', { value: { writeText }, configurable: true });
    wrap(<NarrationPanel clip={clip} />);
    await userEvent.click(screen.getByRole('button', { name: /Copy link/ }));
    expect(writeText).toHaveBeenCalledWith(expect.stringContaining('bach-dang.mp3'));
  });

  it('a regenerated clip (new hash) drops the old player', async () => {
    const { p, factory } = fakePlayer();
    const { rerender } = wrap(<NarrationPanel clip={clip} playerFactory={factory} />);
    await userEvent.click(screen.getByRole('button', { name: 'Play' }));
    rerender(
      <TooltipProvider>
        <NarrationPanel clip={{ ...clip, hash: 'def' }} playerFactory={factory} />
      </TooltipProvider>,
    );
    expect(p.dispose).toHaveBeenCalled();
  });
});

describe('NarrationBadge', () => {
  it('only for a generated clip, labelled with its length', () => {
    const { rerender } = wrap(<NarrationBadge clip={{ ...clip, status: 'pending' }} />);
    expect(screen.queryByRole('img')).toBeNull();
    rerender(
      <TooltipProvider>
        <NarrationBadge clip={clip} />
      </TooltipProvider>,
    );
    expect(screen.getByRole('img', { name: 'Narration · 1:15' })).toBeInTheDocument();
    rerender(
      <TooltipProvider>
        <NarrationBadge clip={{ ...clip, durationSecs: null }} />
      </TooltipProvider>,
    );
    expect(screen.getByRole('img', { name: 'Has narration' })).toBeInTheDocument();
  });
});

describe('createAudioPlayer', () => {
  it('wraps an <audio> element', async () => {
    const { createAudioPlayer } = await import('./narration');
    const listeners: Record<string, () => void> = {};
    const audio = {
      preload: '',
      src: '',
      paused: true,
      ended: false,
      currentTime: 0,
      duration: NaN,
      play: vi.fn(() => Promise.reject(new Error('blocked'))),
      pause: vi.fn(),
      load: vi.fn(),
      removeAttribute: vi.fn(),
      addEventListener: (ev: string, f: () => void) => (listeners[ev] = f),
    };
    vi.stubGlobal('Audio', vi.fn(() => audio));
    const onChange = vi.fn();
    const p = createAudioPlayer('https://x/a.mp3', onChange);
    expect(audio.src).toBe('https://x/a.mp3');
    expect(p.duration).toBeNull();
    expect(p.playing).toBe(false);
    p.toggle();
    await Promise.resolve();
    await Promise.resolve();
    expect(p.error).toBe('Playback was blocked or failed.');
    audio.paused = false;
    p.toggle();
    expect(audio.pause).toHaveBeenCalled();
    p.seek(12);
    expect(audio.currentTime).toBe(12);
    expect(p.position).toBe(12);
    audio.duration = 30;
    expect(p.duration).toBe(30);
    listeners.error!();
    expect(p.error).toMatch(/Could not load the clip/);
    p.dispose();
    expect(audio.removeAttribute).toHaveBeenCalledWith('src');
    vi.unstubAllGlobals();
  });
});
