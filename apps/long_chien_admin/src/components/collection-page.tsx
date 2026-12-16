'use client';

import { BookOpen, Copy, FloppyDisk, Horse, MagnifyingGlass, Plus, Shield, Star, Sword, Trash, User, UsersThree, Warning, WarningCircle, Crown } from '@phosphor-icons/react';
import { useCallback, useEffect, useMemo, useRef, useState } from 'react';

import { clone, setIn, type Path } from '@/lib/json';
import { summary, type Collection, type Ctx, type Json, type Obj, list } from '@/lib/schema';
import { isAbout, useStore, type Issue } from '@/lib/store';

import { JsonForm } from './form';
import { SimPanel } from './sim-panel';
import { IssueList, TierBadge, confirm, confirmDiscard, toast, useUnsaved } from './ui';

/** A collection's items on the left and an editor on the right. */
export function CollectionPage({ col }: { col: Collection }) {
  const files = useStore((s) => s.files);
  const meta = useStore((s) => s.meta);
  const allIssues = useStore((s) => s.issues);
  const { check, save } = useStore.getState();
  const ctx: Ctx = useMemo(() => ({ files, meta }), [files, meta]);
  const items = list(ctx, col.file);

  const sorted = useMemo(() => {
    const indexed = list(ctx, col.file).map((x, i) => [i, x] as const);
    return col.sort ? [...indexed].sort((a, b) => col.sort!(a[1], b[1], ctx)) : indexed;
  }, [ctx, col]);

  /** Index in the saved list, or null for a new item. */
  const [index, setIndex] = useState<number | null>(null);
  const [draft, setDraft] = useState<Obj | null>(null);
  const [generation, setGeneration] = useState(0);
  const [dirty, setDirtyState] = useState(false);
  const [saving, setSaving] = useState(false);
  const [draftIssues, setDraftIssues] = useState<Issue[]>([]);
  const [query, setQuery] = useState('');
  const [tier, setTier] = useState<string | null>(null);
  const timer = useRef<ReturnType<typeof setTimeout>>(undefined);

  const setDirty = (d: boolean) => {
    setDirtyState(d);
    useUnsaved.setState({ dirty: d });
  };

  const listWith = useCallback(
    (d: Obj | null, i: number | null): Json[] => {
      const all: Json[] = [...list({ files: useStore.getState().files, meta }, col.file)];
      if (d == null) return all;
      if (i == null) all.push(d);
      else all[i] = d;
      return all;
    },
    [col.file, meta],
  );

  const runCheck = useCallback(
    async (d: Obj | null, i: number | null) => setDraftIssues(await check({ [col.file]: listWith(d, i) })),
    [check, col.file, listWith],
  );

  const open = useCallback(
    (i: number | null, item?: Obj) => {
      clearTimeout(timer.current);
      const d = item ?? (i == null ? null : clone(list({ files: useStore.getState().files, meta }, col.file)[i] ?? null));
      setIndex(i);
      setDraft(d);
      setGeneration((g) => g + 1);
      setDraftIssues([]);
      setDirty(!!item);
      if (item) void runCheck(item, i);
    },
    [col.file, meta, runCheck],
  );

  // Open the first item once content is there.
  const opened = useRef(false);
  useEffect(() => {
    if (opened.current || sorted.length === 0) return;
    opened.current = true;
    open(sorted[0]![0]);
  }, [sorted, open]);
  useEffect(() => () => useUnsaved.setState({ dirty: false }), []);

  const onChange = (path: Path, value: Json | undefined) => {
    const next = setIn(draft!, path, value);
    setDraft(next);
    setDirty(true);
    if (value === undefined || (value !== null && typeof value === 'object')) setGeneration((g) => g + 1);
    clearTimeout(timer.current);
    timer.current = setTimeout(() => void runCheck(next, index), 450);
  };

  const doSave = async () => {
    if (!draft) return;
    clearTimeout(timer.current);
    setSaving(true);
    const r = await save(col.file, listWith(draft, index), `content(long-chien): ${index == null ? 'add' : 'update'} ${draft.name} (${col.file})`);
    setSaving(false);
    setDraftIssues(r.issues);
    if (!r.ok) {
      toast(r.stale ? 'Chưa lưu: nội dung trên GitHub vừa thay đổi' : `Chưa lưu: còn ${r.issues.filter((i) => i.error).length} lỗi`);
      return;
    }
    setDirty(false);
    const i = list({ files: useStore.getState().files, meta }, col.file).findIndex((x) => x.id === draft.id);
    open(i < 0 ? null : i);
    toast(`Đã lưu ${draft.name}`);
  };

  const doDelete = async () => {
    if (index == null || !draft) return;
    const ok = await confirm(`Xoá ${draft.name}?`, {
      body: `Xoá khỏi ${col.file}.json. Nếu màn chơi hay đội hình còn dùng ${col.singular} này, việc xoá sẽ bị từ chối và báo lỗi.`,
      ok: 'Xoá',
      danger: true,
    });
    if (!ok) return;
    const r = await save(
      col.file,
      items.filter((_, i) => i !== index),
      `content(long-chien): remove ${draft.name} (${col.file})`,
    );
    if (!r.ok) {
      setDraftIssues(r.issues);
      toast(`Không xoá được: ${r.issues.find((i) => i.error)?.message ?? 'lỗi'}`);
      return;
    }
    toast(`Đã xoá ${draft.name}`);
    const rest = list({ files: useStore.getState().files, meta }, col.file);
    const first = col.sort ? rest.map((x, i) => [i, x] as const).sort((a, b) => col.sort!(a[1], b[1], { files: useStore.getState().files, meta }))[0] : ([0, rest[0]] as const);
    open(rest.length ? first![0] : null);
  };

  const pick = async (i: number | null, item?: Obj) => {
    if (i != null && i === index && !item) return;
    if (await confirmDiscard()) open(i, item);
  };

  const q = query.trim().toLowerCase();
  const shown = sorted.filter(([, x]) => (!q || `${x.name} ${x.id}`.toLowerCase().includes(q)) && (tier == null || x.tier === tier));
  const isHeroes = col.file === 'heroes';
  const isNew = index == null;
  const relevant = draft ? draftIssues.filter((i) => i.error || isAbout(i, col.file, draft.id)) : [];

  return (
    <div className="collection">
      <aside className="list-pane">
        <div className="list-head">
          <h1>{col.title}</h1>
          <button className="btn btn-tonal" onClick={() => pick(null, clone(col.template(ctx)))}>
            <Plus size={16} /> Thêm
          </button>
        </div>
        <p className="help list-summary">{summary(col, items, ctx)}</p>
        <label className="search">
          <MagnifyingGlass size={16} />
          <input type="search" placeholder="Tìm theo tên hoặc mã" value={query} onChange={(e) => setQuery(e.target.value)} aria-label="Tìm" />
        </label>
        {isHeroes && (
          <div className="tier-filter" role="group" aria-label="Lọc theo bậc">
            {[...meta.tiers].reverse().map((t) => (
              <button key={t} className={`chip${tier === t ? ' on' : ''}`} aria-pressed={tier === t} onClick={() => setTier(tier === t ? null : t)}>
                {t}
              </button>
            ))}
          </div>
        )}
        <ul className="items">
          {shown.map(([i, x]) => {
            const mine = allIssues.filter((issue) => isAbout(issue, col.file, x.id));
            const bad = mine.some((m) => m.error);
            return (
              <li key={String(x.id) + i}>
                <button className={`item${i === index ? ' selected' : ''}`} onClick={() => pick(i)}>
                  <span className="item-lead">{isHeroes ? <TierBadge tier={String(x.tier)} /> : <ItemIcon file={col.file} item={x} />}</span>
                  <span className="item-text">
                    <span className="item-name">{String(x.name)}</span>
                    <span className="item-sub">{col.subtitle(x, ctx)}</span>
                  </span>
                  {x.starter === true && (
                    <span title="Tướng khởi đầu" className="star">
                      <Star size={16} weight="fill" />
                    </span>
                  )}
                  {mine.length > 0 && (
                    <span title={mine.map((m) => m.message).join('\n')} className={bad ? 'mark-error' : 'mark-warn'}>
                      {bad ? <WarningCircle size={16} weight="fill" /> : <Warning size={16} weight="fill" />}
                    </span>
                  )}
                </button>
              </li>
            );
          })}
          {shown.length === 0 && <li className="help empty">Không có kết quả.</li>}
        </ul>
      </aside>

      <main className="editor">
        {!draft ? (
          <div className="empty-editor">Chưa có {col.singular} nào.</div>
        ) : (
          <>
            <header className="editor-head">
              {isHeroes && <TierBadge tier={String(draft.tier)} large />}
              <div className="grow">
                <h2>
                  {String(draft.name ?? '')}
                  {isNew ? ' (mới)' : ''}
                </h2>
                <p className="help">
                  {col.file}.json · {String(draft.id ?? '')}
                  {dirty ? ' · chưa lưu' : ''}
                </p>
              </div>
              {dirty && (
                <button
                  className="btn btn-ghost"
                  onClick={() => {
                    setDirty(false);
                    if (isNew) open(sorted[0]?.[0] ?? null);
                    else open(index);
                  }}
                >
                  Huỷ thay đổi
                </button>
              )}
              {!isNew && (
                <>
                  <button
                    className="icon-btn"
                    title="Nhân bản"
                    aria-label="Nhân bản"
                    onClick={() => {
                      const copy = clone(items[index]!);
                      copy.id = `${copy.id}-ban-sao`;
                      copy.name = `${copy.name} (bản sao)`;
                      void pick(null, copy);
                    }}
                  >
                    <Copy size={20} />
                  </button>
                  <button className="icon-btn" title={dirty ? 'Lưu hoặc huỷ thay đổi trước khi xoá' : 'Xoá'} aria-label="Xoá" disabled={dirty} onClick={doDelete}>
                    <Trash size={20} />
                  </button>
                </>
              )}
              <button className="btn btn-primary" disabled={!dirty || saving} onClick={doSave}>
                <FloppyDisk size={16} /> {saving ? 'Đang lưu…' : 'Lưu'}
              </button>
            </header>
            <div className="editor-body">
              {relevant.length > 0 && <IssueList issues={relevant} />}
              {col.file === 'stages' && !isNew && <SimPanel stageId={String(draft.id)} drafts={() => ({ [col.file]: listWith(draft, index) })} />}
              <JsonForm fields={col.fields} value={draft} ctx={ctx} generation={generation} onChange={onChange} />
            </div>
          </>
        )}
      </main>
    </div>
  );
}

function ItemIcon({ file, item }: { file: string; item: Obj }) {
  if (file === 'stages') return <span className="stage-no">{String(item.number)}</span>;
  if (file === 'gear') {
    const Icon = { helm: Crown, armour: Shield, weapon: Sword, mount: Horse }[String(item.slot)] ?? BookOpen;
    return <Icon size={22} />;
  }
  return item.named === true ? <User size={22} /> : <UsersThree size={22} />;
}
