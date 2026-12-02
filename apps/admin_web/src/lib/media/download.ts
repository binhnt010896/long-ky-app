/** Saves bytes through the browser's normal download flow. */
export function triggerDownload(bytes: Uint8Array | Blob, filename: string, mimeType?: string): void {
  const blob = bytes instanceof Blob ? bytes : new Blob([bytes as BlobPart], mimeType ? { type: mimeType } : undefined);
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  a.style.display = 'none';
  document.body.appendChild(a);
  a.click();
  a.remove();
  URL.revokeObjectURL(url);
}
