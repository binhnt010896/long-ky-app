'use client';

import { DownloadSimple, ImageBroken, ImageSquare, Paperclip, PlayCircle, Warning } from '@phosphor-icons/react';
import { useEffect, useRef, useState } from 'react';

import { CmsApiError } from '@/lib/api/cms-api-client';
import { triggerDownload } from '@/lib/media/download';
import { formatKB, formatMB, mimeFor, probeImage, readFileBytes, replacementWarnings, type ImageDims } from '@/lib/media/image';
import { isVideoPath, type MediaManifest } from '@/lib/media/media-manifest';
import { usageLabel, type MediaUsage } from '@/lib/media/media-refs';
import { useMediaSession } from '@/state/media-session';
import { getApi } from '@/state/services';

import { Button, Chip, Dialog } from './ui';

type Bg = 'checker' | 'black' | 'white' | 'magenta';

/** Reads an image's size without CORS (an <img> needs none). */
function imageDims(url: string): Promise<{ width: number; height: number }> {
  return new Promise((resolve, reject) => {
    const img = new Image();
    img.onload = () => resolve({ width: img.naturalWidth, height: img.naturalHeight });
    img.onerror = () => reject(new Error('image failed to load'));
    img.src = url;
  });
}

/**
 * The one replace/upload flow every media-showing screen shares: preview on
 * several backgrounds with zoom, current dimensions, download the original
 * from R2, pick a replacement (same extension), warnings for aspect / size /
 * lost transparency, upload. A successful upload is recorded in the media
 * session so every screen showing this path updates at once.
 */
export function MediaReplaceDialog({
  path,
  usages = [],
  manifest,
  open,
  onOpenChange,
  saveFile = triggerDownload,
}: {
  path: string;
  usages?: MediaUsage[];
  manifest: MediaManifest;
  open: boolean;
  onOpenChange: (o: boolean) => void;
  saveFile?: (bytes: Uint8Array, filename: string, mime?: string) => void;
}) {
  const isVideo = isVideoPath(path);
  const ext = path.split('.').pop() ?? '';
  const replaced = useMediaSession((s) => s.replaced[path]);
  const markReplaced = useMediaSession((s) => s.markReplaced);
  const published = manifest.isPublished(path);
  const url = manifest.urlFor(path);

  const [bg, setBg] = useState<Bg>('checker');
  const [zoom, setZoom] = useState(1);
  const [loading, setLoading] = useState(true);
  const [current, setCurrent] = useState<(ImageDims & { known: boolean }) | null>(null);
  const [currentBytes, setCurrentBytes] = useState<Uint8Array | null>(null);
  const [video, setVideo] = useState<{ w: number; h: number; secs: number } | null>(null);
  const [picked, setPicked] = useState<{ name: string; bytes: Uint8Array; size: number; url: string } | null>(null);
  const [pickedDims, setPickedDims] = useState<ImageDims | null>(null);
  const [busy, setBusy] = useState<'upload' | 'download' | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [downloadedBytes, setDownloadedBytes] = useState<number | null>(null);
  const fileInput = useRef<HTMLInputElement>(null);

  // Load what's there now (session replacement first, else the published copy).
  useEffect(() => {
    if (!open) return;
    let cancelled = false;
    setLoading(true);
    setCurrent(null);
    setCurrentBytes(null);
    (async () => {
      try {
        if (replaced && !isVideo) {
          const d = await probeImage(replaced.bytes, mimeFor(path)).catch(() => null);
          if (!cancelled) {
            setCurrentBytes(replaced.bytes);
            setCurrent(d ? { ...d, known: true } : null);
          }
        } else if (url && !isVideo) {
          const dims = await imageDims(url);
          let bytes: Uint8Array | null = null;
          try {
            const res = await fetch(url);
            if (res.ok) bytes = new Uint8Array(await res.arrayBuffer());
          } catch {
            // CDN without CORS: dimensions still known, size/alpha unknown
          }
          if (!cancelled) {
            setCurrentBytes(bytes);
            setCurrent({ ...dims, bytes: bytes?.length ?? 0, known: bytes !== null });
          }
        }
      } catch {
        // leave unknown — the dialog still shows path and usages
      } finally {
        if (!cancelled) setLoading(false);
      }
    })();
    return () => {
      cancelled = true;
    };
  }, [open, url, replaced, isVideo, path]);

  useEffect(() => () => {
    if (picked) URL.revokeObjectURL(picked.url);
  }, [picked]);

  const reset = () => {
    setPicked(null);
    setPickedDims(null);
    setError(null);
    setDownloadedBytes(null);
    setZoom(1);
  };

  const onPick = async (file: File) => {
    const bytes = await readFileBytes(file);
    setError(null);
    setPicked({ name: file.name, bytes, size: file.size, url: URL.createObjectURL(file) });
    setPickedDims(null);
    if (!isVideo) setPickedDims(await probeImage(bytes, mimeFor(file.name)).catch(() => null));
  };

  const upload = async () => {
    if (!picked) return;
    setBusy('upload');
    setError(null);
    try {
      const type = mimeFor(picked.name);
      await getApi().putMedia(path, picked.bytes, type);
      markReplaced(path, picked.bytes, type);
      reset();
      onOpenChange(false);
    } catch (e) {
      setError(`Upload failed: ${e instanceof CmsApiError ? e.message : String(e)}`);
    } finally {
      setBusy(null);
    }
  };

  const download = async () => {
    setBusy('download');
    setError(null);
    try {
      const bytes = await getApi().getMedia(path);
      const filename = path.split('/').pop() ?? path;
      saveFile(bytes, filename, mimeFor(filename));
      setDownloadedBytes(bytes.length);
    } catch (e) {
      setError(`Download failed: ${e instanceof CmsApiError ? e.message : String(e)}`);
    } finally {
      setBusy(null);
    }
  };

  const warnings = replacementWarnings({
    current: current,
    picked: pickedDims,
    currentBytes,
    pickedBytes: picked?.bytes ?? null,
    pickedName: picked?.name ?? null,
  });

  const previewSrc = picked?.url ?? replaced?.url ?? url;

  return (
    <Dialog
      open={open}
      onOpenChange={(o) => {
        if (!o) reset();
        onOpenChange(o);
      }}
      size="lg"
      title={<span className="mono wrap-any" style={{ fontSize: 'var(--text-md)' }}>{path}</span>}
    >
      {usages.length > 0 && (
        <div className="row" aria-label="Used in">
          {usages.map((u, i) => (
            <Chip key={i}>{usageLabel(u)}</Chip>
          ))}
        </div>
      )}
      <div className="replace-grid">
        <div className="stack" style={{ minHeight: 0 }}>
          {!isVideo && (
            <div className="row">
              <div className="seg" role="radiogroup" aria-label="Preview background">
                {(['checker', 'black', 'white', 'magenta'] as const).map((b) => (
                  <button key={b} type="button" role="radio" aria-checked={bg === b} onClick={() => setBg(b)}>
                    {b}
                  </button>
                ))}
              </div>
              <label className="row small" style={{ marginLeft: 'auto' }}>
                Zoom
                <input type="range" min={1} max={8} step={0.25} value={zoom} onChange={(e) => setZoom(Number(e.target.value))} aria-label="Zoom" />
                <span className="num mono xsmall">{zoom.toFixed(2)}×</span>
              </label>
            </div>
          )}
          <div className="preview-stage" data-bg={isVideo ? 'black' : bg} style={{ overflow: zoom > 1 ? 'auto' : 'hidden' }}>
            {isVideo ? (
              url ? (
                <video
                  src={url}
                  autoPlay
                  loop
                  muted
                  playsInline
                  onLoadedMetadata={(e) => {
                    const v = e.currentTarget;
                    setVideo({ w: v.videoWidth, h: v.videoHeight, secs: Math.round(v.duration) });
                    setLoading(false);
                  }}
                  onError={() => setLoading(false)}
                />
              ) : (
                <span className="muted">Not published yet — no preview to show.</span>
              )
            ) : previewSrc ? (
              // eslint-disable-next-line @next/next/no-img-element
              <img src={previewSrc} alt={`Preview of ${path}`} style={{ transform: `scale(${zoom})` }} />
            ) : (
              <ImageBroken size={48} aria-label="No preview" />
            )}
          </div>
          <p className="small muted num" aria-live="polite">
            {loading && !isVideo
              ? 'Loading…'
              : isVideo && video
                ? `${video.w}×${video.h} · ${video.secs}s`
                : current
                  ? `${current.width}×${current.height}${current.known ? ` · served WebP ${formatKB(current.bytes)}` : ''}`
                  : !published && !replaced
                    ? 'Not published yet — no preview to show.'
                    : isVideo
                      ? ''
                      : 'Could not load a preview.'}
            {downloadedBytes !== null && ` · Downloaded original: ${formatMB(downloadedBytes)}`}
          </p>
        </div>

        <div className="stack">
          <Button onClick={download} loading={busy === 'download'}>
            <DownloadSimple size={16} /> Download original
          </Button>
          <div className="form-section" style={{ paddingTop: 'var(--space-4)' }}>
            <h3>{published || replaced ? 'Replace' : 'Upload'}</h3>
            <input
              ref={fileInput}
              type="file"
              accept={`.${ext}`}
              className="visually-hidden"
              aria-label={`Choose a .${ext} file`}
              onChange={(e) => {
                const f = e.target.files?.[0];
                if (f) void onPick(f);
                e.target.value = '';
              }}
            />
            <Button onClick={() => fileInput.current?.click()} disabled={busy === 'upload'}>
              <Paperclip size={16} /> <span className="truncate">{picked?.name ?? `Choose file (.${ext})`}</span>
            </Button>
            {picked && isVideo && <p className="small">New: {formatMB(picked.size)} — duration and dimensions aren’t checked here.</p>}
            {picked && pickedDims && (
              <p className="small num">
                New: {pickedDims.width}×{pickedDims.height} · {formatKB(pickedDims.bytes)}
              </p>
            )}
            {warnings.map((w) => (
              <p key={w} className="row small" role="alert" style={{ alignItems: 'flex-start', flexWrap: 'nowrap' }}>
                <Warning size={16} className="danger-text" style={{ flex: 'none' }} aria-hidden /> <span>{w}</span>
              </p>
            ))}
            {error && (
              <p className="small danger-text" role="alert">
                {error}
              </p>
            )}
            <Button variant="primary" onClick={upload} disabled={!picked} loading={busy === 'upload'}>
              {published || replaced ? 'Upload replacement' : 'Upload'}
            </Button>
            <p className="hint">
              The old original is backed up in long-ky-sources before it’s overwritten. Nothing changes on the public site until the next publish.
            </p>
          </div>
        </div>
      </div>
    </Dialog>
  );
}

/** One asset path inline wherever it's used: thumbnail, state, Replace…. */
export function MediaSlot({
  label,
  path,
  manifest,
  usages = [],
  size = 144,
  caption,
}: {
  label: string;
  path: string | null | undefined;
  manifest: MediaManifest;
  usages?: MediaUsage[];
  size?: number;
  caption?: string;
}) {
  const [open, setOpen] = useState(false);
  const replaced = useMediaSession((s) => (path ? s.replaced[path] : undefined));
  const published = Boolean(path && manifest.isPublished(path));
  return (
    <div className="stack" style={{ gap: 'var(--space-2)' }}>
      <div>
        <div className="label">{label}</div>
        {caption && <div className="hint">{caption}</div>}
      </div>
      <div className="slot">
        <button
          type="button"
          className="thumb"
          style={{ width: size, height: size }}
          disabled={!path}
          aria-label={path ? `Open ${label} (${path})` : `${label}: not set`}
          onClick={() => setOpen(true)}
        >
          <Thumbnail path={path ?? null} manifest={manifest} replacedUrl={replaced?.url} />
          {replaced ? (
            <span className="badge" data-tone="info">Replaced</span>
          ) : path && !published ? (
            <span className="badge" data-tone="danger">Missing</span>
          ) : null}
        </button>
        <div className="stack" style={{ gap: 'var(--space-1)' }}>
          <span className="small mono wrap-any">{path ?? 'not set'}</span>
          {path && !published && !replaced && <span className="small danger-text">Not published yet</span>}
          {path && (
            <div>
              <Button size="sm" onClick={() => setOpen(true)}>
                {published || replaced ? 'Replace…' : 'Upload…'}
              </Button>
            </div>
          )}
        </div>
      </div>
      {path && <MediaReplaceDialog path={path} usages={usages} manifest={manifest} open={open} onOpenChange={setOpen} />}
    </div>
  );
}

export function Thumbnail({ path, manifest, replacedUrl }: { path: string | null; manifest: MediaManifest; replacedUrl?: string }) {
  const [failed, setFailed] = useState(false);
  if (!path) return <ImageSquare size={28} aria-hidden />;
  if (isVideoPath(path)) return <PlayCircle size={32} aria-hidden />;
  const src = replacedUrl ?? manifest.urlFor(path);
  if (!src) return <ImageBroken size={28} aria-hidden />;
  if (failed) return <Warning size={28} aria-hidden />;
  // eslint-disable-next-line @next/next/no-img-element
  return <img src={src} alt="" loading="lazy" onError={() => setFailed(true)} />;
}
