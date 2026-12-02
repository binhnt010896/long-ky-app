import { create } from 'zustand';

export type ThemeMode = 'light' | 'dark' | 'system';
export const ACCENTS = [
  { id: 'gold', label: 'Gold (brand)' },
  { id: 'slate', label: 'Slate' },
  { id: 'blue', label: 'Blue' },
  { id: 'teal', label: 'Teal' },
  { id: 'green', label: 'Green' },
  { id: 'oxblood', label: 'Oxblood (brand)' },
] as const;
export type Accent = (typeof ACCENTS)[number]['id'];

const MODE_KEY = 'cms.themeMode';
const ACCENT_KEY = 'cms.seedColor';
// apps/admin (Flutter shared_preferences on web) stored JSON values under a
// `flutter.` prefix; ThemeMode's index order was system, light, dark.
const LEGACY_MODE_KEY = 'flutter.cms.themeMode';
const LEGACY_ACCENT_KEY = 'flutter.cms.seedColor';
const LEGACY_MODES: ThemeMode[] = ['system', 'light', 'dark'];

function safeGet(k: string): string | null {
  try {
    return localStorage.getItem(k);
  } catch {
    return null;
  }
}
function safeSet(k: string, v: string) {
  try {
    localStorage.setItem(k, v);
  } catch {
    // storage blocked: the choice still applies for this session
  }
}

const isMode = (v: unknown): v is ThemeMode => v === 'light' || v === 'dark' || v === 'system';
const isAccent = (v: unknown): v is Accent => ACCENTS.some((a) => a.id === v);

export function readStoredPrefs(): { mode: ThemeMode; accent: Accent } {
  let mode: ThemeMode = 'system';
  let accent: Accent = 'gold';
  const m = safeGet(MODE_KEY);
  if (isMode(m)) mode = m;
  else {
    const legacy = Number(safeGet(LEGACY_MODE_KEY));
    if (Number.isInteger(legacy) && LEGACY_MODES[legacy]) mode = LEGACY_MODES[legacy]!;
  }
  const a = safeGet(ACCENT_KEY);
  if (isAccent(a)) accent = a;
  else {
    try {
      const legacy = JSON.parse(safeGet(LEGACY_ACCENT_KEY) ?? 'null') as unknown;
      if (isAccent(legacy)) accent = legacy;
    } catch {
      // ignore
    }
  }
  return { mode, accent };
}

export function applyTheme(mode: ThemeMode, accent: Accent) {
  const root = document.documentElement;
  if (mode === 'system') root.removeAttribute('data-theme');
  else root.setAttribute('data-theme', mode);
  if (accent === 'gold') root.removeAttribute('data-accent');
  else root.setAttribute('data-accent', accent);
}

interface ThemeState {
  mode: ThemeMode;
  accent: Accent;
  hydrate: () => void;
  setMode: (m: ThemeMode) => void;
  setAccent: (a: Accent) => void;
}

export const useTheme = create<ThemeState>((set, get) => ({
  mode: 'system',
  accent: 'gold',
  hydrate() {
    const p = readStoredPrefs();
    set(p);
    applyTheme(p.mode, p.accent);
  },
  setMode(mode) {
    set({ mode });
    applyTheme(mode, get().accent);
    safeSet(MODE_KEY, mode);
  },
  setAccent(accent) {
    set({ accent });
    applyTheme(get().mode, accent);
    safeSet(ACCENT_KEY, accent);
  },
}));

/** Inline script for <head>: applies stored prefs before first paint. */
export const THEME_BOOTSTRAP = `(function(){try{var m=localStorage.getItem('${MODE_KEY}');if(!m){var l=Number(localStorage.getItem('${LEGACY_MODE_KEY}'));m=['system','light','dark'][l]||'system'}if(m==='light'||m==='dark')document.documentElement.setAttribute('data-theme',m);var a=localStorage.getItem('${ACCENT_KEY}');if(!a){try{a=JSON.parse(localStorage.getItem('${LEGACY_ACCENT_KEY}')||'null')}catch(e){}}if(a&&a!=='gold'&&['slate','blue','teal','green','oxblood'].indexOf(a)>=0)document.documentElement.setAttribute('data-accent',a)}catch(e){}})();`;
