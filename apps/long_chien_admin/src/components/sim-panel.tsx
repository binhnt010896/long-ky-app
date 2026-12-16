'use client';

import { Flask } from '@phosphor-icons/react';
import { useState } from 'react';

import type { Json } from '@/lib/schema';
import { useStore, type SimResult } from '@/lib/store';

/** Runs 300 auto battles of the starters on a stage, with unsaved changes. */
export function SimPanel({ stageId, drafts }: { stageId: string; drafts: () => Record<string, Json> }) {
  const simulate = useStore((s) => s.simulate);
  const game = useStore((s) => s.files.game) as { starterGearLevel?: number } | undefined;
  const [level, setLevel] = useState<number | undefined>();
  const [running, setRunning] = useState(false);
  const [result, setResult] = useState<{ stage: string; r: SimResult }>();
  const [error, setError] = useState<string>();

  const run = async () => {
    setRunning(true);
    setError(undefined);
    try {
      setResult({ stage: stageId, r: await simulate(stageId, drafts(), level) });
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    }
    setRunning(false);
  };

  const r = result?.stage === stageId ? result.r : undefined;
  const pct = (x: number) => `${(x * 100).toFixed(1)}%`;
  return (
    <div className="card sim">
      <div className="sim-head">
        <Flask size={20} />
        <h3>Mô phỏng: 5 tướng khởi đầu đánh 300 trận tự động</h3>
        <label className="sim-level">
          <span>Cấp trang bị</span>
          <select value={level ?? ''} onChange={(e) => setLevel(e.target.value === '' ? undefined : Number(e.target.value))}>
            <option value="">Khởi đầu ({game?.starterGearLevel ?? 10})</option>
            {[1, 10, 20, 30, 50, 100].map((l) => (
              <option key={l} value={l}>
                Cấp {l}
              </option>
            ))}
          </select>
        </label>
        <button className="btn btn-tonal" onClick={run} disabled={running}>
          {running ? 'Đang chạy…' : 'Chạy'}
        </button>
      </div>
      {error && error.length > 0 && <p className="error-text">{error}</p>}
      {r && (
        <>
          <div className="stats">
            <Stat label="Thắng" value={pct(r.winRate)} />
            <Stat label="Số hiệp mỗi trận thắng" value={r.wins ? r.roundsPerWin.toFixed(1) : '—'} />
            <Stat label="Hết 20 hiệp" value={pct(r.outOfRoundsRate)} />
          </div>
          <p className="help">
            {r.winRate < 0.55
              ? 'Khó: người chơi khó qua với trang bị này.'
              : r.winRate > 0.9
                ? 'Dễ: gần như luôn thắng.'
                : 'Vừa: trong khoảng 55–90% của một màn cân bằng.'}
          </p>
        </>
      )}
    </div>
  );
}

function Stat({ label, value }: { label: string; value: string }) {
  return (
    <div className="stat">
      <strong>{value}</strong>
      <span>{label}</span>
    </div>
  );
}
