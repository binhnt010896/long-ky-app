/**
 * Lossless-enough JSON for `content/`: parses into plain JS values (so every
 * consumer, Ajv included, sees ordinary objects/numbers) while remembering
 * which numbers were written as *doubles* in the source (`"depth": 0.0`).
 *
 * Why: CI runs the Dart `ContentFormatter` (`JsonEncoder.withIndent('  ')`),
 * which prints an integral double as `0.0`. JavaScript has one number type,
 * so `JSON.stringify` prints `0` — every era file would then diff on lines
 * nobody touched. We record "was a double" per (container, key) in a WeakMap,
 * keyed by container identity, and print `N.0` for those positions.
 *
 * Rule for code that edits parsed documents: mutate in place, or copy with
 * {@link shallowCopy} — a bare `{...obj}` spread drops the marks (harmless to
 * the data, but it reintroduces the noisy `0.0` → `0` diff).
 */

type Key = string | number;

const doubleMarks = new WeakMap<object, Set<Key>>();

function mark(container: object, key: Key): void {
  let set = doubleMarks.get(container);
  if (!set) {
    set = new Set();
    doubleMarks.set(container, set);
  }
  set.add(key);
}

function isMarked(container: object, key: Key): boolean {
  return doubleMarks.get(container)?.has(key) ?? false;
}

/** Copies an object or array one level deep, carrying its double marks. */
export function shallowCopy<T extends object>(value: T): T {
  const copy = (Array.isArray(value) ? [...value] : { ...value }) as T;
  const marks = doubleMarks.get(value);
  if (marks) doubleMarks.set(copy, new Set(marks));
  return copy;
}

/** Whether `container[key]` was written as a double (Dart's `is int` is false for it). */
export function isDoubleAt(container: object, key: Key): boolean {
  return isMarked(container, key);
}

/** Marks `container[key]` as a double, so an integral value prints as `N.0`. */
export function markDouble(container: object, key: Key): void {
  mark(container, key);
}

export class JsonParseError extends SyntaxError {
  constructor(
    message: string,
    readonly offset: number,
    readonly line: number,
    readonly column: number,
  ) {
    super(`${message} at line ${line}, column ${column}`);
    this.name = 'JsonParseError';
  }
}

/** Parses JSON text. Throws {@link JsonParseError} (with line/column). */
export function parseJson(text: string): unknown {
  let i = 0;
  const n = text.length;

  const fail = (msg: string, at = i): never => {
    let line = 1;
    let col = 1;
    for (let k = 0; k < at && k < n; k++) {
      if (text.charCodeAt(k) === 10) {
        line++;
        col = 1;
      } else {
        col++;
      }
    }
    throw new JsonParseError(msg, at, line, col);
  };

  const ws = () => {
    while (i < n) {
      const c = text.charCodeAt(i);
      if (c === 32 || c === 9 || c === 10 || c === 13) i++;
      else break;
    }
  };

  const parseString = (): string => {
    // i is at the opening quote
    const start = i;
    i++;
    let out = '';
    let chunk = i;
    while (true) {
      if (i >= n) fail('Unterminated string', start);
      const c = text.charCodeAt(i);
      if (c === 34) {
        out += text.slice(chunk, i);
        i++;
        return out;
      }
      if (c === 92) {
        out += text.slice(chunk, i);
        const e = text[i + 1];
        switch (e) {
          case '"': out += '"'; break;
          case '\\': out += '\\'; break;
          case '/': out += '/'; break;
          case 'b': out += '\b'; break;
          case 'f': out += '\f'; break;
          case 'n': out += '\n'; break;
          case 'r': out += '\r'; break;
          case 't': out += '\t'; break;
          case 'u': {
            const hex = text.slice(i + 2, i + 6);
            if (!/^[0-9a-fA-F]{4}$/.test(hex)) fail('Bad unicode escape');
            out += String.fromCharCode(parseInt(hex, 16));
            i += 4;
            break;
          }
          default:
            fail('Bad escape');
        }
        i += 2;
        chunk = i;
        continue;
      }
      if (c < 32) fail('Control character in string');
      i++;
    }
  };

  const parseNumber = (container: object | null, key: Key | null): number => {
    const m = /^-?(0|[1-9]\d*)(\.\d+)?([eE][+-]?\d+)?/.exec(text.slice(i, i + 400));
    if (!m) return fail('Bad number');
    const lexeme = m[0];
    i += lexeme.length;
    const value = Number(lexeme);
    // Dart's jsonDecode makes a double out of anything with a fraction or an
    // exponent; only integral ones print differently from JS.
    if ((m[2] !== undefined || m[3] !== undefined) && container !== null && key !== null) {
      mark(container, key);
    }
    return value;
  };

  const parseValue = (container: object | null, key: Key | null): unknown => {
    ws();
    if (i >= n) fail('Unexpected end of input');
    const c = text[i];
    if (c === '{') {
      i++;
      const obj: Record<string, unknown> = {};
      ws();
      if (text[i] === '}') {
        i++;
        return obj;
      }
      while (true) {
        ws();
        if (text[i] !== '"') fail('Expected a property name');
        const k = parseString();
        ws();
        if (text[i] !== ':') fail('Expected ":"');
        i++;
        obj[k] = parseValue(obj, k);
        ws();
        if (text[i] === ',') {
          i++;
          continue;
        }
        if (text[i] === '}') {
          i++;
          return obj;
        }
        fail('Expected "," or "}"');
      }
    }
    if (c === '[') {
      i++;
      const arr: unknown[] = [];
      ws();
      if (text[i] === ']') {
        i++;
        return arr;
      }
      while (true) {
        arr.push(parseValue(arr, arr.length));
        ws();
        if (text[i] === ',') {
          i++;
          continue;
        }
        if (text[i] === ']') {
          i++;
          return arr;
        }
        fail('Expected "," or "]"');
      }
    }
    if (c === '"') return parseString();
    if (c === 't' && text.startsWith('true', i)) {
      i += 4;
      return true;
    }
    if (c === 'f' && text.startsWith('false', i)) {
      i += 5;
      return false;
    }
    if (c === 'n' && text.startsWith('null', i)) {
      i += 4;
      return null;
    }
    if (c === '-' || (c !== undefined && c >= '0' && c <= '9')) return parseNumber(container, key);
    return fail(`Unexpected character "${c}"`);
  };

  // The root can't carry a mark (no container) — content files are always
  // objects at the root anyway.
  const root = parseValue(null, null);
  ws();
  if (i < n) fail('Unexpected trailing content');
  return root;
}

/** Dart `double.toString()`: JS shortest form, plus `.0` when it would
 * otherwise read as an int. */
function dartDouble(v: number): string {
  if (Object.is(v, -0)) return '-0.0';
  const s = String(v);
  return /[.eE]|Infinity|NaN/.test(s) ? s : `${s}.0`;
}

function printNumber(v: number, asDouble: boolean): string {
  if (!Number.isFinite(v)) throw new TypeError(`Cannot encode ${v} as JSON`);
  if (asDouble || !Number.isInteger(v)) return dartDouble(v);
  return String(v);
}

/** Byte-identical to Dart's `JsonEncoder.withIndent('  ').convert(value)`. */
export function stringifyJson(value: unknown): string {
  const out: string[] = [];
  const write = (v: unknown, indent: string, asDouble: boolean): void => {
    if (v === null || v === undefined) {
      out.push('null');
      return;
    }
    switch (typeof v) {
      case 'string':
        // JSON.stringify escapes exactly what Dart does: ", \, control chars
        // (\b \t \n \f \r short forms, the rest \u00xx lowercase) and lone
        // surrogates.
        out.push(JSON.stringify(v));
        return;
      case 'number':
        out.push(printNumber(v, asDouble));
        return;
      case 'boolean':
        out.push(v ? 'true' : 'false');
        return;
      case 'object': {
        const inner = `${indent}  `;
        if (Array.isArray(v)) {
          if (v.length === 0) {
            out.push('[]');
            return;
          }
          out.push('[\n');
          v.forEach((item, idx) => {
            out.push(inner);
            write(item, inner, isMarked(v, idx));
            out.push(idx === v.length - 1 ? '\n' : ',\n');
          });
          out.push(`${indent}]`);
          return;
        }
        const obj = v as Record<string, unknown>;
        // Dart's encoder writes undefined-free maps; JS objects may carry
        // `undefined` from optional fields — skip those like JSON.stringify.
        const keys = Object.keys(obj).filter((k) => obj[k] !== undefined);
        if (keys.length === 0) {
          out.push('{}');
          return;
        }
        out.push('{\n');
        keys.forEach((k, idx) => {
          out.push(inner, JSON.stringify(k), ': ');
          write(obj[k], inner, isMarked(obj, k));
          out.push(idx === keys.length - 1 ? '\n' : ',\n');
        });
        out.push(`${indent}}`);
        return;
      }
      default:
        throw new TypeError(`Cannot encode a ${typeof v} as JSON`);
    }
  };
  write(value, '', false);
  return out.join('');
}
