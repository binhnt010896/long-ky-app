import { describe, expect, it } from 'vitest';

import { realContentFiles } from '../../../test/content';
import * as D from './draft';
import { applyEraText, applyPeriodForm, applyPersonForm, eraTextForm, periodForm, personForm, setLoc, setOptionalLoc } from './forms';
import type { JsonObject } from './types';

describe('untouched guided forms write nothing (whole corpus)', () => {
  const d0 = D.draftFromLoad('s', realContentFiles());

  it('every period', () => {
    let d = d0;
    for (const p of D.periods(d0)) d = D.updatePeriod(d, String(p.id), (x) => applyPeriodForm(x, periodForm(x)));
    expect(D.pendingChanges(d)).toEqual({});
  });

  it('every era’s text tab', () => {
    let d = d0;
    for (const [slug] of D.eras(d0)) d = D.updateEra(d, slug, (x) => applyEraText(x, eraTextForm(x)));
    expect(D.pendingChanges(d)).toEqual({});
  });

  it('every person', () => {
    let d = d0;
    for (const p of D.people(d0)) d = D.updatePerson(d, String(p.id), (x) => applyPersonForm(x, personForm(x)));
    expect(D.pendingChanges(d)).toEqual({});
  });
});

describe('form writes', () => {
  it('setLoc skips an empty field the file never had, but clears one it had', () => {
    const o: JsonObject = { title: { vi: 'a', en: 'b' } };
    setLoc(o, 'overview', { vi: '', en: '' });
    expect(o).not.toHaveProperty('overview');
    setLoc(o, 'title', { vi: '', en: '' });
    expect(o.title).toEqual({ vi: '', en: '' });
    setOptionalLoc(o, 'title', { vi: '', en: '' });
    expect(o).not.toHaveProperty('title');
  });

  it('period: year range only when touched; accent only when changed', () => {
    const p: JsonObject = { id: 'x', yearRange: { display: { vi: 'y' } } };
    applyPeriodForm(p, { ...periodForm(p), accent: '#5f8f74' });
    expect(p).toEqual({ id: 'x', yearRange: { display: { vi: 'y' } } });
    applyPeriodForm(p, { ...periodForm(p), yearRange: { display: { vi: 'y', en: 'Y' }, startYear: -10, endYear: 5 }, accent: '#123456' });
    expect(p).toEqual({ id: 'x', yearRange: { display: { vi: 'y', en: 'Y' }, startYear: -10, endYear: 5 }, accent: '#123456' });
  });

  it('era: draft flag on/off', () => {
    const e: JsonObject = { slug: 'a' };
    applyEraText(e, { ...eraTextForm(e), draft: true });
    expect(e.draft).toBe(true);
    applyEraText(e, { ...eraTextForm(e), draft: false });
    expect(e).not.toHaveProperty('draft');
  });

  it('person: emptied epithet/bio are removed', () => {
    const p: JsonObject = { id: 'x', name: { vi: 'n' }, epithet: { vi: 'e' }, bio: { vi: 'b' } };
    applyPersonForm(p, { ...personForm(p), epithet: { vi: '', en: '' }, bio: { vi: '', en: '' } });
    expect(p).toEqual({ id: 'x', name: { vi: 'n' } });
  });
});
