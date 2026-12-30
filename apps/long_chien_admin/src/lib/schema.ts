// What each content file holds, described as form fields. The editor is built
// from these; the server still checks everything with the game's own rules
// (battle_engine) before saving. Option lists that mirror engine enums come
// from the server's `meta`, so they never drift from the game.

export type Json = null | boolean | number | string | Json[] | { [key: string]: Json };
export type Obj = { [key: string]: Json };

export interface Opt {
  value: string;
  label: string;
}

export interface Meta {
  tiers: string[];
  classes: Opt[];
  binhChung: Opt[];
  gearSlots: Opt[];
  damageTypes: Opt[];
  fields: Opt[];
  statuses: (Opt & { buff: boolean })[];
  stagesPerChapter: number;
}

/** What option lists and templates can look at. */
export interface Ctx {
  files: Record<string, Json>;
  meta: Meta;
}

type Base = { key: string; label: string; help?: string };

export type Field =
  | (Base & { kind: 'text'; multiline?: boolean })
  | (Base & { kind: 'number'; integer?: boolean; optional?: boolean })
  | (Base & { kind: 'bool' })
  | (Base & { kind: 'choice'; options: (c: Ctx) => Opt[]; noneLabel?: string })
  | (Base & { kind: 'multi'; options: (c: Ctx) => Opt[] })
  | (Base & { kind: 'object'; fields: Field[]; optional?: boolean; template?: () => Obj })
  | (Base & { kind: 'list'; item: ItemShape; template: (c: Ctx) => Obj; addLabel: string });

/** A list item: a fixed object, or a union picked by `type`. */
export type ItemShape =
  | { kind: 'object'; label: string; fields: Field[] }
  | { kind: 'union'; label: string; variants: Variant[] };

export interface Variant {
  type: string;
  label: string;
  fields: Field[];
  template: Obj;
}

export function list(c: Ctx, file: string): Obj[] {
  const v = c.files[file];
  return Array.isArray(v) ? (v as Obj[]) : [];
}

const text = (key: string, label: string, more: { help?: string; multiline?: boolean } = {}): Field => ({ kind: 'text', key, label, ...more });
const num = (key: string, label: string, more: { help?: string; integer?: boolean; optional?: boolean } = {}): Field => ({ kind: 'number', key, label, ...more });
const bool = (key: string, label: string, help?: string): Field => ({ kind: 'bool', key, label, help });
const choice = (key: string, label: string, options: (c: Ctx) => Opt[], more: { help?: string; noneLabel?: string } = {}): Field => ({ kind: 'choice', key, label, options, ...more });
const fixed = (o: Opt[]) => () => o;

// ------------------------------------------------------------------ options

export const tierOpts = (c: Ctx): Opt[] => c.meta.tiers.map((t) => ({ value: t, label: t }));
const classOpts = (c: Ctx) => c.meta.classes;
const binhOpts = (c: Ctx) => c.meta.binhChung;
const gearSlotOpts = (c: Ctx) => c.meta.gearSlots;
const statusOpts = (c: Ctx): Opt[] =>
  c.meta.statuses.map((s) => ({ value: s.value, label: `${s.label} (${s.buff ? 'có lợi' : 'bất lợi'})` }));

const targetOpts: Opt[] = [
  { value: 'enemySingle', label: '1 địch (tự chọn)' },
  { value: 'enemyAll', label: 'Toàn bộ địch' },
  { value: 'enemyFrontRow', label: 'Hàng trước địch' },
  { value: 'enemyBackRow', label: 'Hàng sau địch' },
  { value: 'allySingle', label: '1 đồng đội (tự chọn)' },
  { value: 'allyLowest', label: 'Đồng đội ít máu nhất' },
  { value: 'allyAll', label: 'Toàn đội' },
  { value: 'self', label: 'Bản thân' },
];

const passiveOpts: Opt[] = [
  { value: 'commander', label: 'Thống soái: đồng đội nhanh hơn 5%' },
  { value: 'energyOnAllyFall', label: '+25 nộ khi đồng đội ngã' },
  { value: 'shieldOnKill', label: 'Khiên 15% máu sau khi hạ địch' },
  { value: 'startEnergy20', label: 'Vào trận với 20 nộ' },
  { value: 'sharedMorale', label: 'Tăng sĩ khí lan ra cả đội' },
  { value: 'guardsHungDao', label: 'Chịu thay 20% sát thương nhắm vào Trần Hưng Đạo' },
  { value: 'unbowed', label: 'Không bị giảm sĩ khí; khi ngã, cả đội tăng sĩ khí' },
  { value: 'unfeltSpear', label: 'Không bị chảy máu' },
];

const scopeOpts: Opt[] = [
  { value: 'self', label: 'Bản thân' },
  { value: 'allies', label: 'Đồng đội' },
];

export const slotOpts: Opt[] = [
  { value: 'front0', label: 'Trước 1' },
  { value: 'front1', label: 'Trước 2' },
  { value: 'back0', label: 'Sau 1' },
  { value: 'back1', label: 'Sau 2' },
  { value: 'back2', label: 'Sau 3' },
];

const units = (c: Ctx): Opt[] =>
  [...list(c, 'enemies'), ...list(c, 'heroes')].map((u) => ({ value: String(u.id), label: `${u.name} (${u.id})` }));

const starters = (c: Ctx): Opt[] =>
  list(c, 'heroes')
    .filter((h) => h.starter === true)
    .map((h) => ({ value: String(h.id), label: String(h.name) }));

const recruits = (c: Ctx): Opt[] =>
  list(c, 'heroes')
    .filter((h) => h.starter !== true)
    .map((h) => ({ value: String(h.id), label: `${h.name} (${h.tier})` }));

const gearOf =
  (slot: string | null, starterOnly = false) =>
  (c: Ctx): Opt[] =>
    list(c, 'gear')
      .filter((g) => (slot === null || g.slot === slot) && (!starterOnly || g.droppedBy == null))
      .map((g) => ({ value: String(g.id), label: String(g.name) }));

// ------------------------------------------------------------------ effects

const scope = choice('scope', 'Áp lên', fixed(scopeOpts), { noneLabel: 'Mục tiêu của chiêu' });

export const effectUnion: ItemShape & { kind: 'union' } = {
  kind: 'union',
  label: 'Hiệu ứng',
  variants: [
    {
      type: 'damage',
      label: 'Sát thương',
      fields: [
        num('power', 'Hệ số'),
        choice('damageType', 'Loại', (c) => c.meta.damageTypes),
        choice(
          'scalesWith',
          'Tính theo',
          fixed([
            { value: 'attack', label: 'Sức đánh' },
            { value: 'spirit', label: 'Tinh thần' },
          ]),
          { noneLabel: 'Theo loại sát thương' },
        ),
        num('bonusPerDebuff', 'Thêm mỗi hiệu ứng xấu', { optional: true, help: 'Ví dụ 0.15 = +15% sát thương cho mỗi hiệu ứng bất lợi' }),
        scope,
      ],
      template: { type: 'damage', power: 1.0, damageType: 'physical' },
    },
    { type: 'heal', label: 'Hồi máu', fields: [num('power', 'Hệ số'), scope], template: { type: 'heal', power: 1.0 } },
    {
      type: 'shield',
      label: 'Khiên',
      fields: [num('power', 'Hệ số'), num('turns', 'Số lượt', { integer: true }), scope],
      template: { type: 'shield', power: 1.0, turns: 2 },
    },
    {
      type: 'status',
      label: 'Trạng thái',
      fields: [
        choice('status', 'Trạng thái', statusOpts),
        num('turns', 'Số lượt', { integer: true }),
        num('power', 'Hệ số chảy máu', { optional: true, help: 'Chỉ dùng cho Chảy máu' }),
        scope,
      ],
      template: { type: 'status', status: 'stun', turns: 1 },
    },
    {
      type: 'energy',
      label: 'Nộ',
      fields: [
        choice(
          'mode',
          'Cách',
          fixed([
            { value: 'burn', label: 'Đốt nộ địch' },
            { value: 'drain', label: 'Hút nộ về mình' },
            { value: 'give', label: 'Cho nộ' },
          ]),
        ),
        num('amount', 'Lượng', { integer: true }),
        scope,
      ],
      template: { type: 'energy', mode: 'burn', amount: 15 },
    },
    { type: 'energyLock', label: 'Khoá nộ', fields: [num('turns', 'Số lượt', { integer: true }), scope], template: { type: 'energyLock', turns: 2 } },
    {
      type: 'timeline',
      label: 'Đẩy lượt',
      fields: [num('push', 'Đẩy lùi', { optional: true, help: '0.3 = lùi 30% một lượt; số âm = tới lượt sớm hơn' }), bool('toFront', 'Đưa lên đánh ngay'), scope],
      template: { type: 'timeline', push: 0.3 },
    },
    { type: 'dispel', label: 'Xoá có lợi', fields: [scope], template: { type: 'dispel' } },
    { type: 'cleanse', label: 'Giải bất lợi', fields: [scope], template: { type: 'cleanse' } },
    { type: 'hpCost', label: 'Tự mất máu', fields: [num('share', 'Phần máu tối đa')], template: { type: 'hpCost', share: 0.1 } },
  ],
};

const skillTemplate = (name: string): Obj => ({
  name,
  target: 'enemySingle',
  effects: [{ type: 'damage', power: 1.0, damageType: 'physical' }],
});

const skill = (key: string, label: string, optional = true): Field => ({
  kind: 'object',
  key,
  label,
  optional,
  template: () => skillTemplate(label),
  fields: [
    text('name', 'Tên chiêu'),
    choice('target', 'Mục tiêu', fixed(targetOpts)),
    num('cooldown', 'Hồi chiêu (lượt)', { integer: true, optional: true }),
    bool('respectsReach', 'Chỉ với tới hàng trước', 'Bộ binh và Thương binh đánh thường chỉ tới hàng trước khi nó còn'),
    { kind: 'list', key: 'effects', label: 'Hiệu ứng', item: effectUnion, template: () => effectUnion.variants[0]!.template, addLabel: 'Thêm hiệu ứng' },
    text('note', 'Gốc tích', { multiline: true }),
  ],
});

const stats: Field = {
  kind: 'object',
  key: 'stats',
  label: 'Chỉ số (Bình Thường)',
  fields: [
    num('hp', 'Máu', { integer: true }),
    num('attack', 'Sức đánh', { integer: true }),
    num('spirit', 'Tinh thần', { integer: true }),
    num('armour', 'Giáp', { integer: true }),
    num('resist', 'Kháng', { integer: true }),
    num('speed', 'Tốc độ', { integer: true }),
    num('crit', 'Chí mạng (0–1)'),
  ],
};

const joins: Field = {
  kind: 'object',
  key: 'joins',
  label: 'Thưởng đủ mảnh một lần (ngoài mảnh rơi)',
  help: 'Người chơi nhận đủ mảnh để chiêu mộ tướng này. Điền một cách: chương và màn, hoặc tổng số sao, hoặc thử thách. Tướng khởi đầu thì bỏ trống',
  optional: true,
  template: () => ({ stars: 30 }),
  fields: [
    num('chapter', 'Chương', { integer: true, optional: true }),
    num('stage', 'Thắng màn số', { integer: true, optional: true }),
    num('stars', 'Tổng số sao', { integer: true, optional: true }),
    text('trial', 'Tên thử thách', { help: 'Thử thách chưa làm, nên tướng này chưa ai có được' }),
  ],
};

const unitFields = (hero: boolean): Field[] => [
  text('id', 'Mã', { help: 'chữ thường, số, gạch nối; ví dụ son-tinh' }),
  text('name', 'Tên'),
  text('origin', 'Xuất thân', { help: 'Chỉ để hiển thị, ví dụ "Trần"' }),
  ...(hero
    ? [choice('tier', 'Bậc', tierOpts, { help: 'D < C < B < A < S < SS. SS hiếm nhất' }), bool('starter', 'Tướng khởi đầu', 'Người chơi mới có sẵn'), joins, choice('mount', 'Thú cưỡi khi gia nhập', gearOf('mount'), { noneLabel: 'Theo bộ khởi đầu', help: 'Chỉ cho tướng chiêu mộ' })]
    : [bool('named', 'Tướng có tên', 'Tắt cho lính vô danh')]),
  choice('class', 'Lớp', classOpts),
  { kind: 'multi', key: 'binhChung', label: 'Binh chủng', options: binhOpts, help: '1 hoặc 2; cái đầu là mặc định' },
  stats,
  skill('basic', 'Đánh thường', false),
  skill('skill', 'Chiêu'),
  skill('ultimate', 'Tuyệt kỹ'),
  choice('passive', 'Nội tại', fixed(passiveOpts), { noneLabel: 'Không có' }),
  text('passiveText', 'Mô tả nội tại', { multiline: true }),
];

const unitTemplate = (id: string, name: string, hero: boolean): Obj => ({
  id,
  name,
  ...(hero ? { tier: 'C', starter: false } : { named: false }),
  class: 'tuongQuan',
  binhChung: ['boBinh'],
  stats: { hp: 600, attack: 110, spirit: 60, armour: 55, resist: 35, speed: 100, crit: 0.1 },
  basic: { ...skillTemplate('Đánh thường'), respectsReach: true },
  ...(hero ? { ultimate: skillTemplate('Tuyệt kỹ') } : {}),
});

const gearStatFields: Field[] = [
  num('hp', 'Máu', { optional: true }),
  num('attack', 'Sức đánh', { optional: true }),
  num('spirit', 'Tinh thần', { optional: true }),
  num('armour', 'Giáp', { optional: true }),
  num('resist', 'Kháng', { optional: true }),
  num('speed', 'Tốc độ', { optional: true }),
  num('crit', 'Chí mạng', { optional: true }),
  num('energyGain', 'Tích nộ', { optional: true, help: '0.05 = +5%' }),
];

// ------------------------------------------------------------- collections

/** One content file shown as a list of items. */
export interface Collection {
  file: 'heroes' | 'enemies' | 'gear' | 'stages';
  path: string;
  title: string;
  singular: string;
  fields: Field[];
  template: (c: Ctx) => Obj;
  subtitle: (item: Obj, c: Ctx) => string;
  sort?: (a: Obj, b: Obj, c: Ctx) => number;
}

export function labelOf(opts: Opt[], v: Json | undefined): string {
  return opts.find((o) => o.value === v)?.label ?? String(v);
}

export const tierRank = (c: Ctx, t: Json | undefined) => c.meta.tiers.indexOf(String(t));
const isBoss = (number: Json | undefined) => typeof number === 'number' && number % 5 === 0;
const asList = (v: Json | undefined): Json[] => (Array.isArray(v) ? v : []);

export const heroes: Collection = {
  file: 'heroes',
  path: '/heroes',
  title: 'Tướng',
  singular: 'tướng',
  fields: unitFields(true),
  template: () => unitTemplate('tuong-moi', 'Tướng mới', true),
  subtitle: (h, c) =>
    [labelOf(c.meta.classes, h.class), ...asList(h.binhChung).map((b) => labelOf(c.meta.binhChung, b)), ...(h.origin ? [String(h.origin)] : [])].join(' · '),
  sort: (a, b, c) => tierRank(c, b.tier) - tierRank(c, a.tier) || String(a.name).localeCompare(String(b.name), 'vi'),
};

export const enemies: Collection = {
  file: 'enemies',
  path: '/enemies',
  title: 'Quân địch',
  singular: 'quân địch',
  fields: unitFields(false),
  template: () => unitTemplate('quan-dich-moi', 'Quân địch mới', false),
  subtitle: (u, c) =>
    [u.named === true ? 'Tướng có tên' : 'Lính', labelOf(c.meta.classes, u.class), ...asList(u.binhChung).map((b) => labelOf(c.meta.binhChung, b))].join(' · '),
};

export const gear: Collection = {
  file: 'gear',
  path: '/gear',
  title: 'Trang bị',
  singular: 'trang bị',
  fields: [
    text('id', 'Mã'),
    text('name', 'Tên'),
    choice('slot', 'Ô', gearSlotOpts),
    choice('droppedBy', 'Boss rơi ra', units, { noneLabel: 'Đồ khởi đầu', help: 'Tỉ lệ rơi đặt ở Màn chơi' }),
    { kind: 'object', key: 'base', label: 'Ở cấp 1', fields: gearStatFields },
    { kind: 'object', key: 'perLevel', label: 'Mỗi cấp thêm', fields: gearStatFields },
    text('note', 'Ghi chú'),
  ],
  template: () => ({ id: 'trang-bi-moi', name: 'Trang bị mới', slot: 'weapon', base: { attack: 8 }, perLevel: { attack: 0.5 } }),
  subtitle: (g, c) => [labelOf(c.meta.gearSlots, g.slot), g.droppedBy != null ? `Boss: ${g.droppedBy}` : 'Khởi đầu'].join(' · '),
  sort: (a, b, c) => {
    const slot = (x: Obj) => c.meta.gearSlots.findIndex((o) => o.value === x.slot);
    return slot(a) - slot(b) || (a.droppedBy == null ? 0 : 1) - (b.droppedBy == null ? 0 : 1);
  },
};

export const stages: Collection = {
  file: 'stages',
  path: '/stages',
  title: 'Màn chơi',
  singular: 'màn',
  fields: [
    text('id', 'Mã'),
    num('chapter', 'Chương', { integer: true }),
    num('number', 'Màn số', { integer: true, help: '1–20. Màn 5, 10, 15, 20 là màn boss' }),
    text('name', 'Tên'),
    text('intro', 'Lời dẫn', { multiline: true }),
    {
      kind: 'object',
      key: 'history',
      label: 'Thẻ sử thật (hiện sau khi thắng)',
      help: 'Chuyện thật đã xảy ra, đọc trong khoảng 20 giây. Chỉ ghi điều đã đọc trong nguồn; không chắc thì ghi "không rõ" hoặc bỏ qua',
      optional: true,
      template: () => ({ title: '', result: '', text: '', source: '' }),
      fields: [
        text('title', 'Ở đâu, khi nào'),
        text('result', 'Thực tế ai thắng'),
        text('text', 'Diễn biến', { multiline: true }),
        text('source', 'Nguồn', { help: 'Bắt buộc: tên sách, quyển' }),
      ],
    },
    choice('field', 'Chiến trường', (c) => c.meta.fields.filter((f) => f.value !== 'plain'), { noneLabel: 'Trên bộ' }),
    num('enemyPower', 'Sức mạnh địch', { help: 'Nhân mọi chỉ số địch. Dùng Mô phỏng để chỉnh' }),
    num('level', 'Cấp nên có', { integer: true, help: 'Cấp trang bị và kỹ năng mà màn này được cân theo; người chơi thấy số này. Mô phỏng dùng cấp này' }),
    num('promoted', 'Số tướng Chiến Tướng nên có', { integer: true, optional: true, help: '0–5, bỏ trống là 0. Người chơi và Mô phỏng đều dùng số này' }),
    {
      kind: 'list',
      key: 'enemies',
      label: 'Đội hình địch',
      item: {
        kind: 'object',
        label: 'Quân',
        fields: [choice('unit', 'Quân', units), choice('slot', 'Vị trí', fixed(slotOpts)), choice('binhChung', 'Binh chủng', binhOpts, { noneLabel: 'Mặc định' })],
      },
      template: (c) => ({ unit: list(c, 'enemies')[0]?.id ?? null, slot: 'front0' }),
      addLabel: 'Thêm quân',
    },
    {
      kind: 'list',
      key: 'drops',
      label: 'Đồ boss rơi (mỗi trận thắng rơi tối đa 1 món)',
      item: { kind: 'object', label: 'Món', fields: [choice('gear', 'Trang bị', gearOf(null)), num('chance', 'Tỉ lệ (0–1)', { help: '0.15 = 15%' })] },
      template: (c) => ({ gear: list(c, 'gear')[0]?.id ?? null, chance: 0.1 }),
      addLabel: 'Thêm đồ rơi',
    },
    {
      kind: 'list',
      key: 'shards',
      label: 'Mảnh tướng boss rơi (mỗi trận thắng rơi của tối đa 1 tướng)',
      item: {
        kind: 'object',
        label: 'Mảnh',
        fields: [
          choice('hero', 'Tướng', recruits),
          num('chance', 'Tỉ lệ (0–1)', { help: 'Sau 3 trận thắng liền không có mảnh nào thì trận kế chắc chắn rơi' }),
          num('count', 'Số mảnh', { integer: true }),
        ],
      },
      template: (c) => ({ hero: recruits(c)[0]?.value ?? null, chance: 0.2, count: 2 }),
      addLabel: 'Thêm mảnh tướng',
    },
  ],
  template: (c) => {
    const all = list(c, 'stages');
    const chapter = all.length ? Math.max(...all.map((s) => Number(s.chapter))) : 1;
    const used = new Set(all.filter((s) => s.chapter === chapter).map((s) => s.number));
    let n = 1;
    while (used.has(n) && n < c.meta.stagesPerChapter) n++;
    return {
      id: `chuong-${chapter}-man-${n}`,
      chapter,
      number: n,
      name: `Màn ${n}`,
      intro: '',
      enemyPower: 1.0,
      level: 10,
      enemies: [{ unit: list(c, 'enemies')[0]?.id ?? null, slot: 'front0' }],
    };
  },
  subtitle: (s) => `Chương ${s.chapter} · Màn ${s.number}${isBoss(s.number) ? ' · Boss' : ''} · sức mạnh ${s.enemyPower}`,
  sort: (a, b) => Number(a.chapter) - Number(b.chapter) || Number(a.number) - Number(b.number),
};

export const collections = [heroes, enemies, gear, stages];

/** game.json: one object, not a list. */
export const gameFields = (c: Ctx): Field[] => [
  num('starterGearLevel', 'Cấp trang bị khởi đầu', { integer: true, help: 'Cấp trang bị của người chơi mới' }),
  {
    kind: 'object',
    key: 'starterSet',
    label: 'Bộ trang bị khởi đầu',
    fields: c.meta.gearSlots.map((s) => choice(s.value, s.label, gearOf(s.value, true))),
  },
  {
    kind: 'list',
    key: 'lineup',
    label: 'Đội hình mặc định của 5 tướng khởi đầu',
    item: {
      kind: 'object',
      label: 'Tướng',
      fields: [choice('unit', 'Tướng', starters), choice('slot', 'Vị trí', fixed(slotOpts)), choice('mount', 'Thú cưỡi', gearOf('mount'), { noneLabel: 'Theo bộ khởi đầu' })],
    },
    template: (cx) => ({ unit: starters(cx)[0]?.value ?? null, slot: 'back0' }),
    addLabel: 'Thêm tướng',
  },
];

export function summary(col: Collection, items: Obj[], c: Ctx): string {
  const n = items.length;
  if (col.file === 'heroes') {
    const starterCount = items.filter((h) => h.starter === true).length;
    const byTier = [...c.meta.tiers].reverse().map((t) => `${t} ${items.filter((h) => h.tier === t).length}`);
    return [`${n} tướng`, `${starterCount} khởi đầu`, ...byTier].join(' · ');
  }
  if (col.file === 'stages') {
    const chapters = new Set(items.map((s) => s.chapter)).size;
    const bosses = items.filter((s) => isBoss(s.number)).length;
    return `${n} màn · ${chapters} chương · ${bosses} màn boss`;
  }
  return `${n} ${col.singular}`;
}
