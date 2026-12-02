/// <reference lib="webworker" />
import { validateAll, type ValidationInput } from './validator';

// Validation of the whole ~2 MB corpus takes long enough to jank typing, so
// it runs here, off the main thread.
self.onmessage = (e: MessageEvent<{ id: number; input: ValidationInput }>) => {
  const result = validateAll(e.data.input);
  (self as unknown as Worker).postMessage({ id: e.data.id, result });
};
