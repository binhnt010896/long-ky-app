import { describe, expect, it } from 'vitest';

import * as D from '@/lib/content/draft';
import { EVENT_FORM_KEYS, mergeManaged } from '@/lib/content/edit';
import { formatContent } from '@/lib/content/formatter';
import { parseJson } from '@/lib/content/json';
import type { JsonObject } from '@/lib/content/types';

import { realContentFiles } from '../../test/content';
import { eventFieldsFromForm, eventFormFromJson } from './events';

describe('event sheet over the real corpus', () => {
  const text = realContentFiles()['content/events.json']!;

  it('opening and staging every real event without edits writes the file back byte-for-byte', () => {
    // One pass over all events (what updateEvent does per event, minus 249
    // re-serialisations of a 1 MB file).
    const doc = parseJson(text) as { events: JsonObject[] };
    expect(doc.events.length).toBeGreaterThan(200);
    doc.events = doc.events.map((e) => mergeManaged(e, eventFieldsFromForm(e, eventFormFromJson(e), e.hero != null ? (e.hero as JsonObject) : null), EVENT_FORM_KEYS));
    expect(formatContent(doc)).toBe(text);
  });

  it('and through the draft operation, for a sample', () => {
    const d0 = D.draftFromLoad('s', realContentFiles());
    let d = d0;
    for (const e of D.events(d0).slice(0, 8)) {
      const fields = eventFieldsFromForm(e, eventFormFromJson(e), e.hero != null ? (e.hero as JsonObject) : null);
      d = D.updateEvent(d, String(e.id), (x) => mergeManaged(x, fields, EVENT_FORM_KEYS));
    }
    expect(D.pendingChanges(d)).toEqual({});
  });
});
