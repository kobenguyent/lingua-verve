import { ExplanationVisual, ExplanationVisualKind, VisualTone } from '../types';

export interface FormulaToken {
  text: string;
  role: string;
  tone: VisualTone;
  connector?: '+' | '→' | null;
}

export interface FormulaBranch {
  tokens: FormulaToken[];
}

export interface DiffSegment {
  kind: 'equal' | 'removed' | 'added';
  text: string;
}

const VALID_VISUAL_KINDS = new Set<ExplanationVisualKind>([
  'tense-timeline',
  'sentence-bracket',
  'decision-flow',
  'spatial-map',
  'phonetic-articulatory',
  'register-ladder',
  'contrast-matrix',
  'word-anatomy',
]);

const VALID_TONES = new Set<VisualTone>([
  'sky',
  'emerald',
  'amber',
  'rose',
  'indigo',
  'teal',
  'neutral',
]);

function classifyFormulaToken(raw: string): { role: string; tone: VisualTone } {
  const lower = raw.toLowerCase();

  if (
    /\b(nicht|kein|keine|ne\b|pas\b|not\b|negat)/i.test(lower) ||
    raw.includes('じゃありません') ||
    raw.includes('ない')
  ) {
    return { role: 'Negation', tone: 'rose' };
  }

  if (
    /\b(partizip|infinitiv|infinitive|v-end|verb\s*\(end\)|end-verb|past participle)\b/i.test(lower)
  ) {
    return { role: 'End Verb', tone: 'emerald' };
  }

  if (
    /\b(verb|v2|aux|modal|copula|sein|haben|werden|être|avoir|do|does|did|will|would)\b/i.test(lower) ||
    raw.includes('です') ||
    raw.includes('ます') ||
    raw.includes('ている')
  ) {
    return { role: 'Verb', tone: 'amber' };
  }

  if (
    /\b(akkusativ|akk|dativ|dat|genitiv|gen|nominativ|nom|tekamolo|time|manner|place|prep)\b/i.test(
      lower
    )
  ) {
    return { role: 'Case / Mod', tone: 'indigo' };
  }

  if (
    /^(は|が|を|に|で|の|か|へ|と|から|まで|も)$/.test(raw.trim()) ||
    /\b(particle|marker|zu|que|qui|weil|dass|obwohl|wenn)\b/i.test(lower)
  ) {
    return { role: 'Particle', tone: 'teal' };
  }

  if (
    /^\[.*\]$/.test(raw.trim()) ||
    /\b(subject|topic|noun|pronoun|object|person|clause)\b/i.test(lower)
  ) {
    return { role: 'Slot', tone: 'sky' };
  }

  return { role: 'Element', tone: 'neutral' };
}

/**
 * Deterministically parses any lesson formula string (e.g.
 * "[Topic] は [Noun] です | じゃありません | 〜ですか" or
 * "Subject + V2 (haben/sein) + Object + Partizip II")
 * into structured visual slot branches.
 */
export function parseFormulaBranches(formula: string): FormulaBranch[] {
  const trimmed = formula.trim();
  if (!trimmed) return [];

  const rawBranches = trimmed
    .split(/\s*\|\s*/)
    .map((b) => b.trim())
    .filter(Boolean);

  return rawBranches.map((branch) => {
    // Split on + or → / -> while capturing the connector
    const parts = branch.split(/\s*(\+|→|->)\s*/).filter(Boolean);
    const tokens: FormulaToken[] = [];

    for (let i = 0; i < parts.length; i++) {
      const part = parts[i].trim();
      if (part === '+' || part === '→' || part === '->') {
        if (tokens.length > 0) {
          tokens[tokens.length - 1].connector = part === '+' ? '+' : '→';
        }
        continue;
      }

      // If a single piece has Japanese particles surrounded by spaces (e.g. "[Topic] は [Noun] です"),
      // split into clean slot tokens when no + / → was used.
      if (parts.length === 1 && /\s+(は|が|を|に|で|の|か)\s+/.test(part)) {
        const subParts = part.split(/\s+/).filter(Boolean);
        subParts.forEach((sub, idx) => {
          const { role, tone } = classifyFormulaToken(sub);
          tokens.push({
            text: sub,
            role,
            tone,
            connector: idx < subParts.length - 1 ? '+' : null,
          });
        });
        continue;
      }

      const { role, tone } = classifyFormulaToken(part);
      tokens.push({ text: part, role, tone, connector: null });
    }

    return { tokens };
  });
}

function isMostlyCJK(text: string): boolean {
  const cjk = text.match(/[\u3040-\u30ff\u3400-\u9fff]/g)?.length ?? 0;
  return cjk > 0 && cjk >= text.replace(/\s+/g, '').length * 0.4;
}

function tokenizeForDiff(text: string): string[] {
  const trimmed = text.trim();
  if (!trimmed) return [];
  if (isMostlyCJK(trimmed) && !trimmed.includes(' ')) {
    return Array.from(trimmed);
  }
  return trimmed.split(/\s+/);
}

/**
 * Computes a clean inline diff between an original learner phrase and its corrected form.
 * Supports both space-delimited European languages and character-level Japanese.
 */
export function computeWordDiff(original: string, corrected: string): DiffSegment[] {
  const a = tokenizeForDiff(original);
  const b = tokenizeForDiff(corrected);
  const joiner = isMostlyCJK(original + corrected) && !original.includes(' ') && !corrected.includes(' ') ? '' : ' ';

  const m = a.length;
  const n = b.length;
  if (m === 0 && n === 0) return [];
  if (m === 0) return [{ kind: 'added', text: b.join(joiner) }];
  if (n === 0) return [{ kind: 'removed', text: a.join(joiner) }];

  // Guard huge inputs against O(m*n) blowup
  if (m * n > 2500) {
    return [
      { kind: 'removed', text: original.trim() },
      { kind: 'added', text: corrected.trim() },
    ];
  }

  const dp: number[][] = Array.from({ length: m + 1 }, () => Array(n + 1).fill(0));
  for (let i = m - 1; i >= 0; i--) {
    for (let j = n - 1; j >= 0; j--) {
      if (a[i].toLowerCase() === b[j].toLowerCase()) {
        dp[i][j] = 1 + dp[i + 1][j + 1];
      } else {
        dp[i][j] = Math.max(dp[i + 1][j], dp[i][j + 1]);
      }
    }
  }

  const raw: DiffSegment[] = [];
  let i = 0;
  let j = 0;
  while (i < m && j < n) {
    if (a[i].toLowerCase() === b[j].toLowerCase()) {
      raw.push({ kind: 'equal', text: b[j] });
      i++;
      j++;
    } else if (dp[i + 1][j] >= dp[i][j + 1]) {
      raw.push({ kind: 'removed', text: a[i] });
      i++;
    } else {
      raw.push({ kind: 'added', text: b[j] });
      j++;
    }
  }
  while (i < m) {
    raw.push({ kind: 'removed', text: a[i++] });
  }
  while (j < n) {
    raw.push({ kind: 'added', text: b[j++] });
  }

  // Merge adjacent segments of the same kind for clean UI chips
  const merged: DiffSegment[] = [];
  for (const seg of raw) {
    const prev = merged[merged.length - 1];
    if (prev && prev.kind === seg.kind) {
      prev.text = `${prev.text}${joiner}${seg.text}`;
    } else {
      merged.push({ ...seg });
    }
  }
  return merged;
}

/**
 * Strictly validates an untrusted ExplanationVisual JSON object (e.g. from AI Coach [VISUAL]).
 * Returns null if invalid, oversized, or missing required fields.
 */
export function validateExplanationVisual(raw: unknown): ExplanationVisual | null {
  if (!raw || typeof raw !== 'object') return null;
  const obj = raw as Record<string, unknown>;

  if (typeof obj.kind !== 'string' || !VALID_VISUAL_KINDS.has(obj.kind as ExplanationVisualKind)) {
    return null;
  }
  if (typeof obj.title !== 'string' || !obj.title.trim() || obj.title.length > 140) {
    return null;
  }
  if (!Array.isArray(obj.items) || obj.items.length === 0 || obj.items.length > 8) {
    return null;
  }

  const items = [];
  for (const item of obj.items) {
    if (!item || typeof item !== 'object') return null;
    const it = item as Record<string, unknown>;
    if (typeof it.label !== 'string' || !it.label.trim() || it.label.length > 100) {
      return null;
    }
    const tone =
      typeof it.tone === 'string' && VALID_TONES.has(it.tone as VisualTone)
        ? (it.tone as VisualTone)
        : undefined;
    items.push({
      label: it.label.trim(),
      detail: typeof it.detail === 'string' ? it.detail.trim().slice(0, 180) : undefined,
      example: typeof it.example === 'string' ? it.example.trim().slice(0, 160) : undefined,
      badge: typeof it.badge === 'string' ? it.badge.trim().slice(0, 40) : undefined,
      tone,
      position:
        typeof it.position === 'number' && Number.isFinite(it.position)
          ? Math.max(0, Math.min(100, it.position))
          : undefined,
      spanEnd:
        typeof it.spanEnd === 'number' && Number.isFinite(it.spanEnd)
          ? Math.max(0, Math.min(100, it.spanEnd))
          : undefined,
      audioPrompt:
        typeof it.audioPrompt === 'string' ? it.audioPrompt.trim().slice(0, 160) : undefined,
    });
  }

  const arcs = Array.isArray(obj.arcs)
    ? obj.arcs
        .filter((a): a is Record<string, unknown> => Boolean(a && typeof a === 'object'))
        .slice(0, 4)
        .filter(
          (a) =>
            typeof a.from === 'number' &&
            typeof a.to === 'number' &&
            a.from >= 0 &&
            a.to >= 0 &&
            a.from < items.length &&
            a.to < items.length &&
            a.from !== a.to &&
            typeof a.label === 'string' &&
            a.label.trim().length > 0
        )
        .map((a) => ({
          from: Math.floor(a.from as number),
          to: Math.floor(a.to as number),
          label: (a.label as string).trim().slice(0, 60),
          tone:
            typeof a.tone === 'string' && VALID_TONES.has(a.tone as VisualTone)
              ? (a.tone as VisualTone)
              : undefined,
        }))
    : undefined;

  return {
    kind: obj.kind as ExplanationVisualKind,
    title: obj.title.trim(),
    subtitle: typeof obj.subtitle === 'string' ? obj.subtitle.trim().slice(0, 160) : undefined,
    items,
    arcs: arcs && arcs.length > 0 ? arcs : undefined,
    caption: typeof obj.caption === 'string' ? obj.caption.trim().slice(0, 220) : undefined,
  };
}
