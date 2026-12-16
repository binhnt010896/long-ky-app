/** PNG IHDR color type 4 or 6 declares an alpha channel. JPG never has one. */
export function pngHasAlphaChannel(bytes: Uint8Array): boolean {
  const sig = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
  if (bytes.length < 26) return false;
  for (let i = 0; i < 8; i++) if (bytes[i] !== sig[i]) return false;
  return bytes[25] === 4 || bytes[25] === 6;
}

export interface ImageDims {
  width: number;
  height: number;
  bytes: number;
}

export const aspectOf = (d: ImageDims) => (d.height === 0 ? 0 : d.width / d.height);

/** Decodes just enough of an image to read its size. */
export async function probeImage(bytes: Uint8Array, type = 'image/png'): Promise<ImageDims> {
  const bitmap = await createImageBitmap(new Blob([bytes as BlobPart], { type }));
  const dims = { width: bitmap.width, height: bitmap.height, bytes: bytes.length };
  bitmap.close();
  return dims;
}

/** Warnings shown before replacing [current] with [picked]. */
export function replacementWarnings(opts: {
  current: ImageDims | null;
  picked: ImageDims | null;
  currentBytes: Uint8Array | null;
  pickedBytes: Uint8Array | null;
  pickedName: string | null;
}): string[] {
  const { current, picked } = opts;
  const out: string[] = [];
  if (!picked) return out;
  if (current) {
    const ca = aspectOf(current);
    if (Math.abs(aspectOf(picked) - ca) / (ca === 0 ? 1 : ca) > 0.01) {
      out.push(`Aspect ratio differs: ${current.width}×${current.height} → ${picked.width}×${picked.height}`);
    }
    if (picked.width < current.width || picked.height < current.height) out.push('New image is smaller than the current one.');
  }
  if (opts.pickedName?.toLowerCase().endsWith('.png') && opts.pickedBytes) {
    const had = opts.currentBytes !== null && pngHasAlphaChannel(opts.currentBytes);
    if (had && !pngHasAlphaChannel(opts.pickedBytes)) {
      out.push('Current image has transparency; the new one does not — this will flatten it opaque.');
    }
  }
  return out;
}

const MIME: Record<string, string> = { png: 'image/png', jpg: 'image/jpeg', jpeg: 'image/jpeg', mp4: 'video/mp4', webp: 'image/webp' };
export const mimeFor = (name: string) => MIME[name.split('.').pop()?.toLowerCase() ?? ''] ?? 'application/octet-stream';

export const formatKB = (n: number) => `${(n / 1024).toFixed(0)} KB`;
export const formatMB = (n: number) => `${(n / 1024 / 1024).toFixed(1)} MB`;

/** A picked file's bytes (FileReader fallback for engines without Blob.arrayBuffer). */
export function readFileBytes(file: Blob): Promise<Uint8Array> {
  if (typeof file.arrayBuffer === 'function') return file.arrayBuffer().then((b) => new Uint8Array(b));
  return new Promise((resolve, reject) => {
    const r = new FileReader();
    r.onload = () => resolve(new Uint8Array(r.result as ArrayBuffer));
    r.onerror = () => reject(r.error);
    r.readAsArrayBuffer(file);
  });
}
