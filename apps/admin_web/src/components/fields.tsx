'use client';

import { X } from '@phosphor-icons/react';
import { useId, useMemo, useState } from 'react';

import { searchKey } from '@/lib/content/slugify';
import type { JsonObject, Localized } from '@/lib/content/types';

// ---------- bilingual text ----------

export function LocalizedField({
  label,
  value,
  onChange,
  rows,
  viRequired,
  hint,
}: {
  label: string;
  value: Localized;
  onChange: (v: Localized) => void;
  /** Multi-line when set. */
  rows?: number;
  viRequired?: boolean;
  hint?: string;
}) {
  const id = useId();
  const input = (lang: 'vi' | 'en') => {
    const props = {
      id: `${id}-${lang}`,
      value: value[lang],
      lang,
      'aria-label': `${label} (${lang})`,
      onChange: (e: { target: { value: string } }) => onChange({ ...value, [lang]: e.target.value }),
    };
    return (
      <div className="bi-lang" data-required={lang === 'vi' && viRequired ? '' : undefined}>
        {rows ? <textarea className="textarea" rows={rows} {...props} /> : <input className="input" {...props} />}
        <span className="tag" aria-hidden>
          {lang}
        </span>
      </div>
    );
  };
  return (
    <div className="bi">
      <div className="bi-label">
        {label}
        {hint && <div className="hint" style={{ fontWeight: 400 }}>{hint}</div>}
      </div>
      {input('vi')}
      {input('en')}
    </div>
  );
}

export const emptyLocalized = (): Localized => ({ vi: '', en: '' });
export const hasText = (l: Localized) => l.vi !== '' || l.en !== '';

// ---------- colour ----------

export const isHexColor = (v: string) => /^#[0-9a-fA-F]{6}$/.test(v.trim());

export function HexColorField({ label, value, onChange }: { label: string; value: string; onChange: (v: string) => void }) {
  const id = useId();
  const valid = isHexColor(value);
  return (
    <div className="bi" style={{ alignItems: 'center' }}>
      <label className="bi-label" htmlFor={id} style={{ paddingTop: 0 }}>
        {label}
      </label>
      <div className="row">
        <input
          id={id}
          className="input input-mono"
          style={{ width: 140 }}
          value={value}
          placeholder="#rrggbb"
          aria-invalid={!valid}
          aria-describedby={valid ? undefined : `${id}-err`}
          onChange={(e) => onChange(e.target.value)}
        />
        <span className="swatch" style={{ background: valid ? value : 'transparent' }} aria-hidden />
        {!valid && (
          <span id={`${id}-err`} className="small danger-text">
            Use #rrggbb
          </span>
        )}
      </div>
    </div>
  );
}

// ---------- years ----------

export interface YearRange {
  display: Localized;
  startYear: number;
  endYear: number;
}

/** Signed years in the file (negative = BCE); a magnitude + BCE box here,
 * because typing "-2879" is easy to get backwards. */
export function YearRangeField({ value, onChange }: { value: YearRange; onChange: (v: YearRange) => void }) {
  const id = useId();
  const part = (which: 'startYear' | 'endYear', label: string) => {
    const v = value[which];
    return (
      <div className="row">
        <input
          id={`${id}-${which}`}
          aria-label={`${label} year`}
          className="input num"
          style={{ width: 110 }}
          inputMode="numeric"
          value={String(Math.abs(v))}
          onChange={(e) => {
            const n = parseInt(e.target.value.replace(/\D/g, ''), 10) || 0;
            onChange({ ...value, [which]: v < 0 ? -n : n });
          }}
        />
        <label className="check">
          <input
            type="checkbox"
            aria-label={`${label} BCE`}
            checked={v < 0}
            onChange={(e) => onChange({ ...value, [which]: e.target.checked ? -Math.abs(v) : Math.abs(v) })}
          />
          <span className="small">BCE</span>
        </label>
      </div>
    );
  };
  return (
    <div className="stack">
      <LocalizedField label="Years shown" value={value.display} onChange={(display) => onChange({ ...value, display })} />
      <div className="bi" style={{ alignItems: 'center' }}>
        <span className="bi-label" style={{ paddingTop: 0 }}>Years</span>
        <div className="inline-fields">
          {part('startYear', 'Start')}
          <span className="muted">–</span>
          {part('endYear', 'End')}
        </div>
      </div>
    </div>
  );
}

export interface EventYear {
  display: Localized;
  value: number | null;
  approximate: boolean;
}

export function suggestYearDisplay(y: EventYear): Localized {
  if (y.value === null) return { vi: 'Huyền sử', en: 'Legend' };
  const n = Math.abs(y.value);
  const p = y.approximate ? '≈ ' : '';
  return y.value < 0 ? { vi: `${p}${n} TCN`, en: `${p}${n} BCE` } : { vi: `${p}${n}`, en: `${p}${n} CE` };
}

/** An event's single point in time, possibly undated (a legend). The display
 * text follows the number until it's typed by hand. (apps/admin never
 * auto-suggested it: its "edited" flag started true — bug B10.) */
export function EventYearField({ value, onChange }: { value: EventYear; onChange: (v: EventYear) => void }) {
  const [displayEdited, setDisplayEdited] = useState(() => hasText(value.display));
  const set = (next: Omit<EventYear, 'display'>) =>
    onChange({ ...next, display: displayEdited ? value.display : suggestYearDisplay({ ...next, display: value.display }) });
  const n = value.value === null ? 0 : Math.abs(value.value);
  const bce = (value.value ?? 0) < 0;
  return (
    <div className="stack">
      <label className="check">
        <input
          type="checkbox"
          checked={value.value !== null}
          onChange={(e) => set({ value: e.target.checked ? 0 : null, approximate: value.approximate })}
        />
        <span className="check-text">
          <span>Has a numeric year</span>
          <span className="hint">Off for a pure legend with no fixed date.</span>
        </span>
      </label>
      {value.value !== null && (
        <div className="inline-fields">
          <input
            aria-label="Year"
            className="input num"
            style={{ width: 120 }}
            inputMode="numeric"
            value={String(n)}
            onChange={(e) => {
              const v = parseInt(e.target.value.replace(/\D/g, ''), 10) || 0;
              set({ value: bce ? -v : v, approximate: value.approximate });
            }}
          />
          <label className="check">
            <input type="checkbox" checked={bce} onChange={(e) => set({ value: e.target.checked ? -n : n, approximate: value.approximate })} />
            <span className="small">BCE</span>
          </label>
          <label className="check">
            <input type="checkbox" checked={value.approximate} onChange={(e) => set({ value: value.value, approximate: e.target.checked })} />
            <span className="small">≈ approximate</span>
          </label>
        </div>
      )}
      <LocalizedField
        label="Year shown"
        value={value.display}
        onChange={(display) => {
          setDisplayEdited(true);
          onChange({ ...value, display });
        }}
      />
    </div>
  );
}

// ---------- anniversary ----------

export interface Anniversary {
  month: number;
  day: number;
  calendar: 'solar' | 'lunar';
}

/** The day of the year "Hôm nay" shows an event on. Lunar = Vietnamese lunar
 * calendar (regular months only). A blank or bad day goes out as 0 so
 * validation flags it instead of the anniversary quietly vanishing. */
export function AnniversaryField({ value, onChange }: { value: Anniversary | null; onChange: (v: Anniversary | null) => void }) {
  const [dayText, setDayText] = useState(value ? String(value.day) : '');
  const [last, setLast] = useState<Anniversary>(value ?? { month: 1, day: 0, calendar: 'solar' });
  const on = value !== null;
  const emit = (a: Anniversary) => {
    setLast(a);
    onChange(a);
  };
  return (
    <div className="stack">
      <label className="check">
        <input
          type="checkbox"
          checked={on}
          onChange={(e) => onChange(e.target.checked ? { ...last, day: parseInt(dayText, 10) || 0 } : null)}
        />
        <span className="check-text">
          <span>Remembered on a day of the year (Hôm nay)</span>
          <span className="hint">The app shows this event on that day. Leave off if it has no anniversary.</span>
        </span>
      </label>
      {on && (
        <div className="inline-fields">
          <input
            aria-label="Anniversary day"
            className="input num"
            style={{ width: 80 }}
            inputMode="numeric"
            value={dayText}
            onChange={(e) => {
              setDayText(e.target.value);
              emit({ ...value, day: /^\s*\d+\s*$/.test(e.target.value) ? parseInt(e.target.value, 10) : 0 });
            }}
          />
          <select aria-label="Anniversary month" className="select" style={{ width: 110 }} value={value.month} onChange={(e) => emit({ ...value, month: Number(e.target.value) })}>
            {Array.from({ length: 12 }, (_, i) => (
              <option key={i + 1} value={i + 1}>
                Month {i + 1}
              </option>
            ))}
          </select>
          <div className="seg" role="radiogroup" aria-label="Calendar">
            {(['solar', 'lunar'] as const).map((c) => (
              <button key={c} type="button" role="radio" aria-checked={value.calendar === c} onClick={() => emit({ ...value, calendar: c })}>
                {c === 'solar' ? 'Solar' : 'Lunar'}
              </button>
            ))}
          </div>
        </div>
      )}
    </div>
  );
}

// ---------- citation ----------

export interface CitationValue {
  work: string;
  author: string;
  section: Localized;
}

export function citationFromJson(o: unknown): CitationValue {
  const c = (o && typeof o === 'object' ? o : {}) as JsonObject;
  const s = (c.section && typeof c.section === 'object' ? c.section : {}) as JsonObject;
  return {
    work: typeof c.work === 'string' ? c.work : '',
    author: typeof c.author === 'string' ? c.author : '',
    section: { vi: typeof s.vi === 'string' ? s.vi : '', en: typeof s.en === 'string' ? s.en : '' },
  };
}

/** `{work, section?, author?}` — only work is required; empty optionals are omitted. */
export function citationToJson(c: CitationValue): JsonObject {
  return {
    work: c.work,
    ...(c.author ? { author: c.author } : {}),
    ...(hasText(c.section) ? { section: c.section } : {}),
  };
}

export function CitationField({ label, value, onChange }: { label: string; value: CitationValue; onChange: (v: CitationValue) => void }) {
  const id = useId();
  return (
    <div className="stack">
      <span className="label">{label}</span>
      <div className="field">
        <label htmlFor={`${id}-work`} className="small">
          Work <span className="muted">(required)</span>
        </label>
        <input
          id={`${id}-work`}
          className="input"
          placeholder="e.g. Đại Việt sử ký toàn thư"
          aria-invalid={value.work.trim() === ''}
          value={value.work}
          onChange={(e) => onChange({ ...value, work: e.target.value })}
        />
      </div>
      <LocalizedField label="Section" value={value.section} onChange={(section) => onChange({ ...value, section })} />
      <div className="field">
        <label htmlFor={`${id}-author`} className="small">
          Author
        </label>
        <input id={`${id}-author`} className="input" value={value.author} onChange={(e) => onChange({ ...value, author: e.target.value })} />
      </div>
    </div>
  );
}

// ---------- multi-select picker ----------

export interface PickOption {
  id: string;
  label: string;
  sub?: string;
}

/** Searchable multi-select: chosen items always show first as removable
 * chips (so none can be hidden by a result cap — bug B4); suggestions show
 * when the search is empty, search results otherwise. */
export function MultiPicker({
  label,
  hint,
  options,
  selected,
  onChange,
  suggestions = [],
  limit = 40,
  placeholder = 'Search…',
}: {
  label: string;
  hint?: string;
  options: PickOption[];
  selected: string[];
  onChange: (ids: string[]) => void;
  suggestions?: string[];
  limit?: number;
  placeholder?: string;
}) {
  const id = useId();
  const [q, setQ] = useState('');
  const byId = useMemo(() => new Map(options.map((o) => [o.id, o])), [options]);
  const key = searchKey(q.trim());
  const shown = useMemo(() => {
    const pool = key
      ? options.filter((o) => searchKey(`${o.label} ${o.id} ${o.sub ?? ''}`).includes(key))
      : suggestions.map((s) => byId.get(s)).filter((o): o is PickOption => Boolean(o));
    return pool.filter((o) => !selected.includes(o.id)).slice(0, limit);
  }, [key, options, suggestions, byId, selected, limit]);
  const toggle = (oid: string) => onChange(selected.includes(oid) ? selected.filter((s) => s !== oid) : [...selected, oid]);

  return (
    <div className="stack" role="group" aria-labelledby={`${id}-label`}>
      <div>
        <div id={`${id}-label`} className="label">
          {label} <span className="muted num">({selected.length})</span>
        </div>
        {hint && <div className="hint">{hint}</div>}
      </div>
      {selected.length > 0 && (
        <div className="row" aria-label={`Selected ${label.toLowerCase()}`}>
          {selected.map((s) => (
            <span key={s} className="chip" data-tone="accent">
              <span className="truncate" style={{ maxWidth: 260 }}>
                {byId.get(s)?.label ?? s}
              </span>
              <button type="button" aria-label={`Remove ${byId.get(s)?.label ?? s}`} onClick={() => toggle(s)}>
                <X size={10} weight="bold" />
              </button>
            </span>
          ))}
        </div>
      )}
      <input className="input" type="search" aria-label={`Search ${label.toLowerCase()}`} placeholder={placeholder} value={q} onChange={(e) => setQ(e.target.value)} />
      {shown.length > 0 ? (
        <div className="combo-list" role="listbox" aria-label={`${label} options`} aria-multiselectable>
          {shown.map((o) => (
            <button key={o.id} type="button" role="option" aria-selected={false} className="combo-option" onClick={() => toggle(o.id)}>
              <span className="truncate" style={{ flex: 1 }}>
                {o.label}
              </span>
              {o.sub && <span className="xsmall muted truncate mono">{o.sub}</span>}
            </button>
          ))}
        </div>
      ) : (
        key && <p className="small muted">Nothing matches “{q}”.</p>
      )}
    </div>
  );
}
