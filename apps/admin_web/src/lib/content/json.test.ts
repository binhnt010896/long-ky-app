import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { describe, expect, it } from 'vitest';

import { formatContent, isCanonical, reformatContent } from './formatter';
import { JsonParseError, markDouble, parseJson, shallowCopy, stringifyJson } from './json';

const CONTENT = join(__dirname, '../../../../../content');

function walk(dir: string): string[] {
  // withFileTypes doesn't follow symlinks (content/ has a dangling one).
  return readdirSync(dir, { withFileTypes: true }).flatMap((e) => {
    const p = join(dir, e.name);
    if (e.isDirectory()) return walk(p);
    return e.isFile() && e.name.endsWith('.json') ? [p] : [];
  });
}

describe('corpus parity with the Dart ContentFormatter', () => {
  const files = walk(CONTENT);

  it('finds the content corpus', () => {
    expect(files.length).toBeGreaterThan(40);
  });

  it.each(files.map((f) => [f.slice(CONTENT.length + 1), f]))(
    'round-trips %s byte-for-byte',
    (_name, file) => {
      const text = readFileSync(file, 'utf8');
      expect(reformatContent(text)).toBe(text);
    },
  );
});

describe('stringifyJson (Dart JsonEncoder.withIndent parity)', () => {
  it('prints empties inline and nests with 2 spaces', () => {
    expect(stringifyJson({ a: [], b: {}, c: [{}], d: [1, [2]] })).toBe(
      '{\n  "a": [],\n  "b": {},\n  "c": [\n    {}\n  ],\n  "d": [\n    1,\n    [\n      2\n    ]\n  ]\n}',
    );
  });

  it('escapes like Dart', () => {
    expect(stringifyJson('q"\\\b\f\n\r\t\u0001\u001fé/ ')).toBe(
      '"q\\"\\\\\\b\\f\\n\\r\\t\\u0001\\u001fé/ "',
    );
    expect(stringifyJson('\ud800')).toBe('"\\ud800"');
  });

  it('keeps integral doubles as N.0 and everything else as JS prints it', () => {
    const doc = parseJson('{"a":0.0,"b":1,"c":1.5,"d":13.0,"e":[2.0,3],"f":1e3,"g":-0.0,"h":1e21,"i":1.5e-7}');
    expect(stringifyJson(doc)).toBe(
      '{\n  "a": 0.0,\n  "b": 1,\n  "c": 1.5,\n  "d": 13.0,\n  "e": [\n    2.0,\n    3\n  ],\n  "f": 1000.0,\n  "g": -0.0,\n  "h": 1e+21,\n  "i": 1.5e-7\n}',
    );
  });

  it('keeps a double mark through in-place edits and shallowCopy, but not a bare spread', () => {
    const doc = parseJson('{"layer":{"depth":1.0,"id":"x"}}') as { layer: Record<string, unknown> };
    doc.layer.id = 'y';
    expect(stringifyJson(doc)).toContain('"depth": 1.0');
    expect(stringifyJson({ layer: shallowCopy(doc.layer) })).toContain('"depth": 1.0');
    expect(stringifyJson({ layer: { ...doc.layer } })).toContain('"depth": 1');
  });

  it('can mark a new value as a double', () => {
    const o: Record<string, unknown> = { z: 4 };
    markDouble(o, 'z');
    expect(stringifyJson(o)).toBe('{\n  "z": 4.0\n}');
  });

  it('skips undefined properties, prints undefined array items as null', () => {
    expect(stringifyJson({ a: undefined, b: [undefined] })).toBe('{\n  "b": [\n    null\n  ]\n}');
  });

  it('rejects non-finite numbers and functions', () => {
    expect(() => stringifyJson(NaN)).toThrow(TypeError);
    expect(() => stringifyJson(() => 1)).toThrow(TypeError);
  });

  it('prints booleans and null', () => {
    expect(stringifyJson([true, false, null])).toBe('[\n  true,\n  false,\n  null\n]');
  });
});

describe('parseJson', () => {
  it('parses the full grammar', () => {
    expect(parseJson(' {"a":[true,false,null,-1.5e2,"\\u00e9\\n\\/"]} ')).toEqual({
      a: [true, false, null, -150, 'é\n/'],
    });
  });

  it.each([
    ['', /end of input/],
    ['{', /property name/],
    ['{"a" 1}', /":"/],
    ['{"a":1 "b":2}', /"," or "}"/],
    ['[1 2]', /"," or "]"/],
    ['"abc', /Unterminated/],
    ['"\\x"', /Bad escape/],
    ['"\\u12"', /Bad unicode/],
    ['"a\u0001"', /Control character/],
    ['{} x', /trailing/],
    ['tru', /Unexpected character/],
    ['-', /Bad number/],
  ])('rejects %j', (src, msg) => {
    expect(() => parseJson(src)).toThrow(msg);
  });

  it('reports line and column', () => {
    try {
      parseJson('{\n  "a": 1,\n  oops\n}');
      expect.fail('should throw');
    } catch (e) {
      expect(e).toBeInstanceOf(JsonParseError);
      expect((e as JsonParseError).line).toBe(3);
      expect((e as JsonParseError).column).toBe(3);
    }
  });
});

describe('formatter', () => {
  it('adds exactly one trailing newline', () => {
    expect(formatContent({ a: 1 })).toBe('{\n  "a": 1\n}\n');
  });
  it('isCanonical', () => {
    expect(isCanonical('{\n  "a": 1\n}\n')).toBe(true);
    expect(isCanonical('{"a":1}')).toBe(false);
    expect(isCanonical('{')).toBe(false);
  });
});
