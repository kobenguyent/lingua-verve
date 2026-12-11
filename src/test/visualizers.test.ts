import { describe, it, expect } from 'vitest';
import {
  parseFormulaBranches,
  computeWordDiff,
  validateExplanationVisual,
} from '../utils/visualizers';
import { parseCoachReply } from '../utils/aiClient';
import { ALL_TIPS, INTENSIVE_COURSES } from '../data';

describe('Explanation Visualizers (Issue #5)', () => {
  it('parses German/English + and → formula rails with semantic roles', () => {
    const branches = parseFormulaBranches('Subject + V2 (haben) + Object + Partizip II');
    expect(branches).toHaveLength(1);
    expect(branches[0].tokens.map((t) => t.text)).toEqual([
      'Subject',
      'V2 (haben)',
      'Object',
      'Partizip II',
    ]);
    expect(branches[0].tokens[1].tone).toBe('amber');
    expect(branches[0].tokens[3].tone).toBe('emerald');
  });

  it('parses multi-branch Japanese particle formulas cleanly', () => {
    const branches = parseFormulaBranches(
      '[Topic] は [Noun] です | じゃありません | 〜ですか'
    );
    expect(branches).toHaveLength(3);
    expect(branches[0].tokens.map((t) => t.text)).toEqual([
      '[Topic]',
      'は',
      '[Noun]',
      'です',
    ]);
    expect(branches[0].tokens[1].role).toBe('Particle');
    expect(branches[1].tokens[0].role).toBe('Negation');
  });

  it('computes inline word-level diffs for European and character-level diffs for Japanese', () => {
    const deDiff = computeWordDiff('Ich gehe in dem Park', 'Ich gehe in den Park');
    expect(deDiff.some((s) => s.kind === 'removed' && s.text === 'dem')).toBe(true);
    expect(deDiff.some((s) => s.kind === 'added' && s.text === 'den')).toBe(true);

    const jaDiff = computeWordDiff('図書館に本を読みます', '図書館で本を読みます');
    expect(jaDiff.some((s) => s.kind === 'removed' && s.text === 'に')).toBe(true);
    expect(jaDiff.some((s) => s.kind === 'added' && s.text === 'で')).toBe(true);
  });

  it('validates ExplanationVisual schemas and rejects malformed or oversized payloads', () => {
    const valid = validateExplanationVisual({
      kind: 'tense-timeline',
      title: 'Past Simple vs Present Perfect',
      items: [{ badge: 'Past', label: 'Finished', position: 25, tone: 'sky' }],
    });
    expect(valid).not.toBeNull();
    expect(valid?.kind).toBe('tense-timeline');

    expect(validateExplanationVisual({ kind: 'unknown', title: 'Bad', items: [{ label: 'x' }] })).toBeNull();
    expect(validateExplanationVisual({ kind: 'tense-timeline', title: 'Empty', items: [] })).toBeNull();
  });

  it('extracts [VISUAL] from AI Coach replies and strips it completely from spokenText', () => {
    const raw = `Heute gehe ich in den Park. Kommst du mit?

[COACH NOTE] Use Akkusativ (in den Park) for motion toward a destination.
[VISUAL]{"kind":"decision-flow","title":"Wohin vs Wo","items":[{"badge":"Wohin?","label":"Akkusativ","example":"in den Park","tone":"amber"},{"badge":"Wo?","label":"Dativ","example":"im Park","tone":"teal"}]}[/VISUAL]`;

    const parsed = parseCoachReply(raw, 'speaking');
    expect(parsed.visual).not.toBeNull();
    expect(parsed.visual?.kind).toBe('decision-flow');
    expect(parsed.visual?.items).toHaveLength(2);
    expect(parsed.spokenText).toBe('Heute gehe ich in den Park. Kommst du mit?');
    expect(parsed.spokenText).not.toContain('VISUAL');
    expect(parsed.displayBody).not.toContain('VISUAL');
    expect(parsed.coachNote).toContain('Akkusativ');
  });

  it('strips malformed [VISUAL] blocks gracefully without crashing or leaking JSON to TTS', () => {
    const raw = `Bonjour, comment allez-vous?
[VISUAL]{not valid json[/VISUAL]`;
    const parsed = parseCoachReply(raw, 'speaking');
    expect(parsed.visual).toBeNull();
    expect(parsed.spokenText).toBe('Bonjour, comment allez-vous?');
    expect(parsed.displayBody).not.toContain('not valid json');
  });

  it('populates curated visuals across Field Manual tips and flagship Intensive Course sections', () => {
    const tipsWithVisuals = ALL_TIPS.filter((t) => Boolean(t.visual || t.diagramType));
    expect(tipsWithVisuals.length).toBeGreaterThanOrEqual(30);

    let sectionVisualCount = 0;
    for (const course of INTENSIVE_COURSES) {
      for (const mod of course.modules) {
        for (const sec of mod.lesson?.sections ?? []) {
          if (sec.visual) sectionVisualCount++;
        }
      }
    }
    expect(sectionVisualCount).toBeGreaterThanOrEqual(8);
  });
});
