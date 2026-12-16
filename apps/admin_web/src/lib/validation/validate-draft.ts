import { PATHS, eraFiles, hasEventRegistry, type Draft } from '../content/draft';
import { validateAll, type ValidationInput, type ValidationResult } from './validator';

/** The validator's input for a whole draft (`ContentDraft.validate()`). */
export function validationInput(d: Draft): ValidationInput {
  const f = d.files;
  const registry = hasEventRegistry(d);
  const eventSchema = f[PATHS.eventSchema] ?? null;
  return {
    eraSchemaJson: f[PATHS.eraSchema] ?? '{}',
    peopleSchemaJson: f[PATHS.peopleSchema] ?? '{}',
    periodSchemaJson: f[PATHS.periodSchema] ?? '{}',
    eraFiles: eraFiles(d),
    peopleJson: f[PATHS.people] ?? '{"people":[]}',
    periodsJson: f[PATHS.periods] ?? '{"periods":[]}',
    indexJson: f[PATHS.index] ?? null,
    eventSchemaJson: registry ? eventSchema : null,
    eventsJson: registry && eventSchema !== null ? f[PATHS.events]! : null,
  };
}

export function validateDraft(d: Draft): ValidationResult {
  return validateAll(validationInput(d));
}

/** Issue count per file (era filename or registry name). */
export function issuesByFile(result: ValidationResult): Record<string, number> {
  const out: Record<string, number> = {};
  for (const i of result.issues) out[i.file] = (out[i.file] ?? 0) + 1;
  return out;
}

/** Where to fix an issue: the editor route for its file (and event id, when the message names one). */
export function issueHref(issue: { file: string; message: string }): string {
  if (issue.file === 'people.json') {
    const m = /person "([^"]+)"/.exec(issue.message);
    return m ? `/people/?id=${encodeURIComponent(m[1]!)}` : '/people/';
  }
  if (issue.file === 'events.json') {
    const m = /event "([^"]+)"/.exec(issue.message);
    return m ? `/events/?id=${encodeURIComponent(m[1]!)}` : '/events/';
  }
  if (issue.file === 'periods.json' || issue.file === 'index.json') return '/eras/';
  return `/era/?slug=${encodeURIComponent(issue.file.replace(/\.json$/, ''))}`;
}
