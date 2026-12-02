/** A minimal, internally-consistent content set (from apps/admin's tests). */
export function fixtureFiles(): Record<string, string> {
  const j = (v: unknown) => JSON.stringify(v);
  return {
    'content/era.schema.json': '{"type":"object"}',
    'content/people.schema.json': '{"type":"object"}',
    'content/period.schema.json': '{"type":"object"}',
    'content/event.schema.json': '{"type":"object"}',
    'content/events.json': j({ schemaVersion: 1, events: [] }),
    'content/streets/hcm.json': j({
      schemaVersion: 1,
      city: 'hcm',
      zoom: 13.0,
      streets: [
        { id: 'only-e1', name: 'Only E1', status: 'approved', targets: [{ type: 'event', id: 'e1', era: 'era-a' }] },
        {
          id: 'e1-and-person',
          name: 'E1 and person',
          status: 'approved',
          targets: [
            { type: 'event', id: 'e1', era: 'era-a' },
            { type: 'person', id: 'person-1', era: 'era-a' },
          ],
        },
      ],
    }),
    // (JSON.stringify can't write 13.0 — patched below)
    'content/streets/aliases.json': j({ aliases: [{ type: 'event', id: 'e1' }] }),
    'content/index.json': j({ schemaVersion: 1, eras: ['era-a', 'era-b'] }),
    'content/people.json': j({ schemaVersion: 1, people: [{ id: 'person-1', name: { vi: 'Người Một' } }] }),
    'content/periods.json': j({
      schemaVersion: 1,
      periods: [
        { id: 'period-1', order: 0, title: { vi: 'Kỳ Một' }, kicker: { vi: 'K1' }, yearRange: { display: { vi: 'x' } }, accent: '#111111' },
        { id: 'period-2', order: 1, title: { vi: 'Kỳ Hai' }, kicker: { vi: 'K2' }, yearRange: { display: { vi: 'y' } }, accent: '#222222' },
      ],
    }),
    'content/eras/era-a.json': j({
      id: 'era-a',
      slug: 'era-a',
      order: 0,
      period: 'period-1',
      title: { vi: 'Era A' },
      characters: [{ ref: 'person-1' }],
      events: [],
    }),
    'content/eras/era-b.json': j({
      id: 'era-b',
      slug: 'era-b',
      order: 1,
      period: 'period-1',
      title: { vi: 'Era B' },
      characters: [],
      events: [],
    }),
  };
}

/** fixtureFiles() with some events, a manifest, narration, and media refs —
 * enough for every screen. Validates clean. */
export function screenFiles(): Record<string, string> {
  const f = fixtureFiles();
  const j = (v: unknown) => JSON.stringify(v, null, 2) + '\n';
  const asset = (p: string) => ({ id: p, type: 'image', flagship: p, reduced: p });
  f['content/people.json'] = j({
    schemaVersion: 1,
    people: [
      { id: 'person-1', name: { vi: 'Ngô Quyền', en: 'Ngo Quyen' }, portrait: asset('eras/era-a/characters/person-1.png') },
      { id: 'person-2', name: { vi: 'Lê Hoàn', en: 'Le Hoan' } },
      { id: 'person-3', name: { vi: 'Đinh Bộ Lĩnh', en: 'Dinh Bo Linh' }, avatar: asset('people/person-3-avatar.png'), fullBody: asset('people/person-3-full.png') },
    ],
  });
  f['content/eras/era-a.json'] = j({
    id: 'era-a', slug: 'era-a', order: 0, period: 'period-1',
    title: { vi: 'Thời A', en: 'Era A' },
    cover: asset('eras/era-a/cover.png'),
    scene: { layers: [{ ...asset('eras/era-a/l1.png'), role: 'back', video: 'eras/era-a/l1.mp4' }, { id: 'p', type: 'particles' }] },
    characters: [{ ref: 'person-1' }, { ref: 'person-2' }],
    events: [{ ref: 'bach-dang' }, { ref: 'co-loa' }],
  });
  f['content/eras/era-b.json'] = j({
    id: 'era-b', slug: 'era-b', order: 1, period: 'period-1', title: { vi: 'Thời B', en: 'Era B' },
    characters: [], events: [{ ref: 'hoa-lu' }],
  });
  f['content/events.json'] = j({
    schemaVersion: 1,
    events: [
      { id: 'bach-dang', slug: 'bach-dang', figureIds: ['person-1'], kind: 'historical', year: { display: { vi: '938', en: '938 CE' }, value: 938 }, title: { vi: 'Trận Bạch Đằng', en: 'Battle of Bach Dang' }, summary: { vi: 'Thắng quân Nam Hán', en: 'Victory' }, citation: { work: 'Toàn thư' }, hero: asset('eras/era-a/events/bach-dang.png') },
      { id: 'co-loa', slug: 'co-loa', kind: 'legend', year: { display: { vi: 'Huyền sử' }, value: null }, title: { vi: 'Thành Cổ Loa' }, summary: { vi: 's' }, citation: { work: 'Toàn thư' }, relatedEventIds: ['bach-dang'] },
      { id: 'hoa-lu', slug: 'hoa-lu', kind: 'historical', year: { display: { vi: '968' }, value: 968 }, title: { vi: 'Định đô Hoa Lư' }, summary: { vi: 's' }, citation: { work: 'Toàn thư' } },
      { id: 'rieng', slug: 'rieng', kind: 'historical', year: { display: { vi: '1010' }, value: 1010 }, title: { vi: 'Sự kiện riêng' }, summary: { vi: 's' }, citation: { work: 'Toàn thư' }, hero: asset('events/rieng/hero.png'), figureIds: ['person-1'] },
    ],
  });
  f['content/streets/hcm.json'] = j({ schemaVersion: 1, city: 'hcm', streets: [{ id: 'ngo-quyen-st', name: 'Ngô Quyền', status: 'approved', targets: [{ type: 'event', id: 'bach-dang', era: 'era-a' }] }] });
  f['content/media-manifest.json'] = j({ schemaVersion: 2, files: { 'eras/era-a/cover.png': { key: 'era-a/cover.webp', v: '1' }, 'eras/era-a/l1.png': { key: 'era-a/l1.webp', v: '1' }, 'eras/era-a/events/bach-dang.png': { key: 'bd.webp', v: '2' }, 'people/person-3-avatar.png': { key: 'p3a.webp', v: '1' } } });
  f['content/audio/narration-jobs.json'] = j({ jobs: [
    { id: 'events/bach-dang', text: 'Năm 938, Ngô Quyền…', chars: 18, hash: 'h1', status: 'done', durationSecs: 75 },
    { id: 'people/person-1', text: 'Ngô Quyền…', chars: 9, hash: 'h2', status: 'pending' },
  ] });
  return f;
}
