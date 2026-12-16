'use client';

import { ArrowDown, ArrowUp, Plus, Trash, X } from '@phosphor-icons/react';
import { useState } from 'react';

import { clone, getIn, type Path } from '@/lib/json';
import type { Ctx, Field, ItemShape, Json, Obj } from '@/lib/schema';

import { Section } from './ui';

/**
 * Edits a JSON object, laid out from [fields]. Every edit calls [onChange]
 * with the path and new value; `undefined` removes the key. [generation]
 * resets the number inputs' typed text after structural changes (items added,
 * removed, moved or retyped) or a reload.
 */
export function JsonForm(props: { fields: Field[]; value: Obj; ctx: Ctx; generation: number; onChange: (path: Path, value: Json | undefined) => void }) {
  return <Fields {...props} path={[]} root={props.value} />;
}

interface Shared {
  ctx: Ctx;
  generation: number;
  root: Obj;
  onChange: (path: Path, value: Json | undefined) => void;
}

function Fields({ fields, path, ...s }: Shared & { fields: Field[]; path: Path }) {
  return (
    <div className="fields">
      {fields.map((f) => (
        <div key={f.key} className={`field field-${widthOf(f)}`}>
          <FieldInput field={f} path={[...path, f.key]} {...s} />
        </div>
      ))}
    </div>
  );
}

function widthOf(f: Field): 'full' | 'num' | 'mid' {
  if ((f.kind === 'text' && f.multiline) || f.kind === 'multi' || f.kind === 'object' || f.kind === 'list') return 'full';
  return f.kind === 'number' ? 'num' : 'mid';
}

function FieldInput({ field: f, path, ...s }: Shared & { field: Field; path: Path }) {
  const v = getIn(s.root, path);
  const set = (x: Json | undefined) => s.onChange(path, x);
  const id = path.join('.');

  switch (f.kind) {
    case 'text': {
      const props = {
        id,
        value: typeof v === 'string' ? v : '',
        // Empty optional text is left out of the file; id and name stay.
        onChange: (e: { target: { value: string } }) => set(e.target.value === '' && f.key !== 'id' && f.key !== 'name' ? undefined : e.target.value),
      };
      return (
        <Labelled id={id} label={f.label} help={f.help}>
          {f.multiline ? <textarea rows={3} {...props} /> : <input type="text" {...props} />}
        </Labelled>
      );
    }
    case 'number':
      return <NumberInput key={`${s.generation}:${id}`} id={id} field={f} value={typeof v === 'number' ? v : undefined} onChange={set} />;
    case 'bool':
      return (
        <label className="switch-row" htmlFor={id}>
          <input id={id} type="checkbox" role="switch" checked={v === true} onChange={(e) => set(e.target.checked)} />
          <span>
            {f.label}
            {f.help && <small>{f.help}</small>}
          </span>
        </label>
      );
    case 'choice': {
      const opts = f.options(s.ctx);
      const known = v == null || opts.some((o) => o.value === v);
      return (
        <Labelled id={id} label={f.label} help={f.help}>
          <select id={id} value={v == null ? '' : String(v)} onChange={(e) => set(e.target.value === '' ? undefined : e.target.value)}>
            {(f.noneLabel != null || v == null) && <option value="">{f.noneLabel ?? '— chọn —'}</option>}
            {!known && <option value={String(v)}>{String(v)} (không có)</option>}
            {opts.map((o) => (
              <option key={o.value} value={o.value}>
                {o.label}
              </option>
            ))}
          </select>
        </Labelled>
      );
    }
    case 'multi': {
      const picked = Array.isArray(v) ? v : [];
      return (
        <fieldset className="chips">
          <legend>{f.label}</legend>
          <div>
            {f.options(s.ctx).map((o) => {
              const on = picked.includes(o.value);
              return (
                <button
                  key={o.value}
                  type="button"
                  className={`chip${on ? ' on' : ''}`}
                  aria-pressed={on}
                  onClick={() => set(on ? picked.filter((x) => x !== o.value) : [...picked, o.value])}
                >
                  {o.label}
                  {on && picked[0] === o.value ? ' (mặc định)' : ''}
                </button>
              );
            })}
          </div>
          {f.help && <small className="help">{f.help}</small>}
        </fieldset>
      );
    }
    case 'object':
      if (v == null || typeof v !== 'object') {
        return (
          <button type="button" className="btn btn-ghost" onClick={() => set(clone(f.template?.() ?? {}))}>
            <Plus size={16} /> Thêm {f.label.toLowerCase()}
          </button>
        );
      }
      return (
        <Section
          title={f.label}
          help={f.help}
          action={
            f.optional && (
              <button type="button" className="icon-btn" title={`Bỏ ${f.label.toLowerCase()}`} aria-label={`Bỏ ${f.label.toLowerCase()}`} onClick={() => set(undefined)}>
                <Trash size={18} />
              </button>
            )
          }
        >
          <Fields fields={f.fields} path={path} {...s} />
        </Section>
      );
    case 'list': {
      const items = Array.isArray(v) ? v : [];
      const move = (from: number, to: number) => {
        const next = [...items];
        next.splice(to, 0, next.splice(from, 1)[0]!);
        set(next);
      };
      return (
        <Section title={f.label} help={f.help}>
          {items.map((item, i) => (
            <div className="list-item" key={`${s.generation}:${i}`}>
              <div className="list-item-head">
                {f.item.kind === 'union' ? (
                  <UnionPicker shape={f.item} item={item as Obj} id={`${id}.${i}.type`} onChange={(x) => set(items.map((y, j) => (j === i ? x : y)))} />
                ) : (
                  <span className="list-item-title">
                    {f.item.label} {i + 1}
                  </span>
                )}
                <span className="grow" />
                <button type="button" className="icon-btn" title="Lên" aria-label="Lên" disabled={i === 0} onClick={() => move(i, i - 1)}>
                  <ArrowUp size={16} />
                </button>
                <button type="button" className="icon-btn" title="Xuống" aria-label="Xuống" disabled={i === items.length - 1} onClick={() => move(i, i + 1)}>
                  <ArrowDown size={16} />
                </button>
                <button type="button" className="icon-btn" title="Xoá" aria-label="Xoá" onClick={() => set(items.filter((_, j) => j !== i))}>
                  <X size={16} />
                </button>
              </div>
              <Fields fields={itemFields(f.item, item as Obj)} path={[...path, i]} {...s} />
            </div>
          ))}
          <button type="button" className="btn btn-ghost" onClick={() => set([...items, clone(f.template(s.ctx))])}>
            <Plus size={16} /> {f.addLabel}
          </button>
        </Section>
      );
    }
  }
}

function itemFields(shape: ItemShape, item: Obj): Field[] {
  if (shape.kind === 'object') return shape.fields;
  return shape.variants.find((v) => v.type === item.type)?.fields ?? [];
}

/** Changing the type resets the item to that type's template, keeping its scope. */
function UnionPicker({ shape, item, id, onChange }: { shape: ItemShape & { kind: 'union' }; item: Obj; id: string; onChange: (x: Obj) => void }) {
  return (
    <label className="union-picker" htmlFor={id}>
      <span className="sr-only">{shape.label}</span>
      <select
        id={id}
        value={String(item.type)}
        onChange={(e) => {
          const variant = shape.variants.find((x) => x.type === e.target.value)!;
          const next = clone(variant.template);
          if (item.scope != null && variant.fields.some((f) => f.key === 'scope')) next.scope = item.scope;
          onChange(next);
        }}
      >
        {shape.variants.map((v) => (
          <option key={v.type} value={v.type}>
            {v.label}
          </option>
        ))}
      </select>
    </label>
  );
}

/** Keeps what was typed (e.g. "0.") while only valid numbers reach the JSON. */
function NumberInput({ id, field: f, value, onChange }: { id: string; field: Field & { kind: 'number' }; value?: number; onChange: (v: Json | undefined) => void }) {
  const [text, setText] = useState(value == null ? '' : String(value));
  const t = text.trim().replace(',', '.');
  const n = Number(t);
  const error = t === '' ? (f.optional ? undefined : 'Cần một số') : Number.isNaN(n) ? 'Không phải số' : f.integer && !Number.isInteger(n) ? 'Cần số nguyên' : undefined;
  return (
    <Labelled id={id} label={f.label} help={error ?? f.help} error={!!error}>
      <input
        id={id}
        type="text"
        inputMode="decimal"
        value={text}
        placeholder={f.optional ? 'mặc định' : undefined}
        aria-invalid={!!error}
        onChange={(e) => {
          setText(e.target.value);
          const s = e.target.value.trim().replace(',', '.');
          if (s === '') {
            if (f.optional) onChange(undefined);
            return;
          }
          const x = Number(s);
          if (!Number.isNaN(x)) onChange(f.integer ? Math.round(x) : x);
        }}
      />
    </Labelled>
  );
}

function Labelled({ id, label, help, error, children }: { id: string; label: string; help?: string; error?: boolean; children: React.ReactNode }) {
  return (
    <div className="labelled">
      <label htmlFor={id}>{label}</label>
      {children}
      {help && <small className={error ? 'help error' : 'help'}>{help}</small>}
    </div>
  );
}
