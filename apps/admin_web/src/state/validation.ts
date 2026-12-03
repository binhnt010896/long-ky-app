import { useSyncExternalStore } from 'react';

import type { Draft } from '@/lib/content/draft';
import { validateDraft, validationInput } from '@/lib/validation/validate-draft';
import type { ValidationResult } from '@/lib/validation/validator';

import { useDraftStore } from './draft-store';

/**
 * One validation per draft revision, shared by every screen (apps/admin
 * re-validated the whole corpus in every screen's build — bug B6). Runs in a
 * Web Worker, debounced, when the browser has one; synchronously otherwise
 * (tests).
 */
interface Snapshot {
  result: ValidationResult | null;
  /** The draft the result belongs to. */
  forDraft: Draft | null;
  pending: boolean;
}

let snapshot: Snapshot = { result: null, forDraft: null, pending: false };
const listeners = new Set<() => void>();
const cache = new WeakMap<Draft, ValidationResult>();
let worker: Worker | null = null;
let seq = 0;
let timer: ReturnType<typeof setTimeout> | null = null;
export const VALIDATION_DEBOUNCE_MS = 250;

function emit(next: Snapshot) {
  snapshot = next;
  listeners.forEach((l) => l());
}

function canUseWorker(): boolean {
  return typeof Worker !== 'undefined' && process.env.NODE_ENV !== 'test';
}

function runNow(draft: Draft) {
  const hit = cache.get(draft);
  if (hit) return emit({ result: hit, forDraft: draft, pending: false });
  if (!canUseWorker()) {
    const result = validateDraft(draft);
    cache.set(draft, result);
    return emit({ result, forDraft: draft, pending: false });
  }
  worker ??= new Worker(new URL('../lib/validation/validator.worker.ts', import.meta.url));
  const id = ++seq;
  worker.onmessage = (e: MessageEvent<{ id: number; result: ValidationResult }>) => {
    if (e.data.id !== seq) return; // a newer draft is already queued
    const current = useDraftStore.getState().draft;
    cache.set(draft, e.data.result);
    if (current === draft) emit({ result: e.data.result, forDraft: draft, pending: false });
  };
  worker.postMessage({ id, input: validationInput(draft) });
}

function schedule(draft: Draft | null) {
  if (timer) clearTimeout(timer);
  if (!draft) return emit({ result: null, forDraft: null, pending: false });
  if (cache.has(draft) || !canUseWorker() || snapshot.forDraft === null) return runNow(draft);
  emit({ ...snapshot, pending: true });
  timer = setTimeout(() => runNow(draft), VALIDATION_DEBOUNCE_MS);
}

let subscribed = false;
function ensureSubscribed() {
  if (subscribed) return;
  subscribed = true;
  useDraftStore.subscribe((s, prev) => {
    if (s.draft !== prev.draft) schedule(s.draft);
  });
  schedule(useDraftStore.getState().draft);
}

function subscribe(l: () => void) {
  ensureSubscribed();
  listeners.add(l);
  return () => listeners.delete(l);
}

export function useValidation(): Snapshot {
  return useSyncExternalStore(subscribe, () => snapshot, () => snapshot);
}

/** Test helper: forget cached results and state. */
export function resetValidation() {
  snapshot = { result: null, forDraft: null, pending: false };
  if (subscribed) schedule(useDraftStore.getState().draft);
}
