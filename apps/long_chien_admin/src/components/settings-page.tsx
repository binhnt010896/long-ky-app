'use client';

import { FloppyDisk } from '@phosphor-icons/react';
import { useEffect, useMemo, useState } from 'react';

import { clone, setIn, type Path } from '@/lib/json';
import { gameFields, type Ctx, type Json, type Obj } from '@/lib/schema';
import { useStore, type Issue } from '@/lib/store';

import { JsonForm } from './form';
import { IssueList, toast, useUnsaved } from './ui';

/** game.json: starter gear and the starters' default line-up. */
export function SettingsPage() {
  const files = useStore((s) => s.files);
  const meta = useStore((s) => s.meta);
  const ctx: Ctx = useMemo(() => ({ files, meta }), [files, meta]);
  const fresh = () => clone((useStore.getState().files.game ?? {}) as Obj);
  const [draft, setDraft] = useState<Obj>(fresh);
  const [generation, setGeneration] = useState(0);
  const [dirty, setDirtyState] = useState(false);
  const [issues, setIssues] = useState<Issue[]>([]);

  const setDirty = (d: boolean) => {
    setDirtyState(d);
    useUnsaved.setState({ dirty: d });
  };
  useEffect(() => () => useUnsaved.setState({ dirty: false }), []);

  const reset = () => {
    setDraft(fresh());
    setGeneration((g) => g + 1);
    setDirty(false);
  };

  const onChange = (path: Path, value: Json | undefined) => {
    setDraft((d) => setIn(d, path, value));
    setDirty(true);
    if (value === undefined || (value !== null && typeof value === 'object')) setGeneration((g) => g + 1);
  };

  const save = async () => {
    const r = await useStore.getState().save('game', draft, 'content(long-chien): update the starter set (game)');
    setIssues(r.issues);
    if (r.ok) reset();
    toast(r.ok ? 'Đã lưu' : 'Chưa lưu: còn lỗi');
  };

  return (
    <main className="editor settings">
      <header className="editor-head">
        <div className="grow">
          <h2>Thiết lập khởi đầu</h2>
          <p className="help">game.json{dirty ? ' · chưa lưu' : ''}</p>
        </div>
        {dirty && (
          <button className="btn btn-ghost" onClick={() => (reset(), setIssues([]))}>
            Huỷ thay đổi
          </button>
        )}
        <button className="btn btn-primary" disabled={!dirty} onClick={save}>
          <FloppyDisk size={16} /> Lưu
        </button>
      </header>
      <div className="editor-body">
        <p className="help">
          Người chơi mới có 5 tướng khởi đầu (bật “Tướng khởi đầu” ở trang Tướng) và bộ trang bị dưới đây. Mô phỏng màn chơi dùng đội hình này.
        </p>
        {issues.length > 0 && <IssueList issues={issues} />}
        <JsonForm fields={gameFields(ctx)} value={draft} ctx={ctx} generation={generation} onChange={onChange} />
      </div>
    </main>
  );
}
