'use client';

import { ArrowSquareOut, Headphones, Link as LinkIcon, Pause, Play } from '@phosphor-icons/react';
import { useEffect, useRef, useState } from 'react';

import { clipUrl, formatClock, isReady, type NarrationClip } from '@/lib/media/narration';

import { Chip, IconButton, Tip, toast } from './ui';

/** Test seam: the real player is an <audio> element. */
export interface ClipPlayer {
  playing: boolean;
  position: number;
  duration: number | null;
  error: string | null;
  toggle(): void;
  seek(seconds: number): void;
  dispose(): void;
}

export function createAudioPlayer(url: string, onChange: () => void): ClipPlayer {
  const audio = new Audio();
  audio.preload = 'metadata';
  audio.src = url;
  const player: ClipPlayer = {
    get playing() {
      return !audio.paused && !audio.ended;
    },
    get position() {
      return audio.currentTime || 0;
    },
    get duration() {
      return Number.isFinite(audio.duration) ? audio.duration : null;
    },
    error: null,
    toggle() {
      if (audio.paused) {
        audio.play().catch(() => {
          player.error = 'Playback was blocked or failed.';
          onChange();
        });
      } else audio.pause();
    },
    seek(s) {
      audio.currentTime = s;
    },
    dispose() {
      audio.pause();
      audio.removeAttribute('src');
      audio.load();
    },
  };
  for (const ev of ['loadedmetadata', 'timeupdate', 'play', 'pause', 'ended']) audio.addEventListener(ev, onChange);
  audio.addEventListener('error', () => {
    player.error = 'Could not load the clip — it may not be published to the CDN yet.';
    onChange();
  });
  return player;
}

/** The Vietnamese narration for one event or person. Read-only: clips are
 * generated and published by the repo's tool/ scripts. */
export function NarrationPanel({
  clip,
  playerFactory = createAudioPlayer,
}: {
  clip: NarrationClip | null;
  playerFactory?: (url: string, onChange: () => void) => ClipPlayer;
}) {
  const [, force] = useState(0);
  const player = useRef<ClipPlayer | null>(null);
  const url = clip ? clipUrl(clip) : null;

  // A regenerated clip has a new ?v= — drop the old player.
  useEffect(() => {
    return () => {
      player.current?.dispose();
      player.current = null;
    };
  }, [url]);

  const ensure = () => {
    if (!player.current && url) player.current = playerFactory(url, () => force((n) => n + 1));
    return player.current!;
  };

  const p = player.current;
  const total = p?.duration ?? clip?.durationSecs ?? 0;
  const pos = Math.min(p?.position ?? 0, total || Infinity);

  return (
    <section className="panel" aria-label="Narration">
      <div className="panel-title">
        <Headphones size={18} aria-hidden /> Narration (Vietnamese)
      </div>
      {!clip || !isReady(clip) ? (
        <p className="small muted">{!clip ? 'No narration for this item.' : 'Narration is queued but not generated yet.'}</p>
      ) : (
        <>
          <div className="player">
            <IconButton label={p?.playing ? 'Pause' : 'Play'} onClick={() => ensure().toggle()}>
              {p?.playing ? <Pause size={18} weight="fill" /> : <Play size={18} weight="fill" />}
            </IconButton>
            <input
              type="range"
              aria-label="Seek"
              min={0}
              max={total > 0 ? total : 1}
              step={0.1}
              value={pos}
              disabled={!p || total <= 0}
              onChange={(e) => p?.seek(Number(e.target.value))}
            />
            <span className="xsmall mono num">
              {formatClock(pos)} / {formatClock(total)}
            </span>
          </div>
          {p?.error && (
            <p className="small danger-text" role="alert">
              {p.error}
            </p>
          )}
          <div className="row">
            <Chip>{clip.chars} chars</Chip>
            <Chip>v {clip.hash}</Chip>
            <a className="btn btn-sm btn-ghost" href={url!} target="_blank" rel="noreferrer">
              <ArrowSquareOut size={14} /> Open mp3
            </a>
            <button
              type="button"
              className="btn btn-sm btn-ghost"
              onClick={async () => {
                try {
                  await navigator.clipboard.writeText(url!);
                  toast('Clip URL copied.');
                } catch {
                  toast('Couldn’t copy — select the link from Open mp3 instead.');
                }
              }}
            >
              <LinkIcon size={14} /> Copy link
            </button>
          </div>
          <details className="disclosure">
            <summary>Script read aloud</summary>
            <p className="hint">As spoken when the clip was generated. After editing the text, regenerate with tool/narration_jobs.mjs.</p>
            <p className="script">{clip.text}</p>
          </details>
        </>
      )}
    </section>
  );
}

/** Headphones mark for list rows — only when a clip is generated. */
export function NarrationBadge({ clip }: { clip: NarrationClip | null }) {
  if (!clip || !isReady(clip)) return null;
  const label = clip.durationSecs == null ? 'Has narration' : `Narration · ${formatClock(clip.durationSecs)}`;
  return (
    <Tip label={label}>
      <span className="muted" aria-label={label} role="img" tabIndex={0} style={{ display: 'inline-flex' }}>
        <Headphones size={16} aria-hidden />
      </span>
    </Tip>
  );
}
