import { describe, it, expect } from 'vitest';
import {
  detectGenderAnchor,
  buildUnitMemoryPalace,
  buildFalseFriendsPalace,
} from '../utils/memoryPalace';
import { ALL_TIPS, FALSE_FRIENDS } from '../data';

describe('Memory Palace Studio & Wave A-B Scene Presets (Issues #5 & #6)', () => {
  it('detects German and French gender anchors accurately', () => {
    expect(detectGenderAnchor('der Chef', 'german')).toBe('masculine');
    expect(detectGenderAnchor('die Freiheit', 'german')).toBe('feminine');
    expect(detectGenderAnchor('das Gift', 'german')).toBe('neuter');
    expect(detectGenderAnchor('bekommen', 'german')).toBe('none');
    expect(detectGenderAnchor('le voyage', 'french')).toBe('masculine');
    expect(detectGenderAnchor('la liberté', 'french')).toBe('feminine');
  });

  it('builds a 6-station clockwise unit Memory Palace from vocab cards', () => {
    const deck = buildUnitMemoryPalace('de-a1-m1', 'Survival Matrix', 'german', [
      { term: 'der Bahnhof', meaning: 'train station', example: 'Der Bahnhof ist nah.' },
      { term: 'die Adresse', meaning: 'address', example: 'Meine Adresse ist...' },
      { term: 'das Ticket', meaning: 'ticket', example: 'Ich kaufe das Ticket.' },
    ]);
    expect(deck.stations).toHaveLength(3);
    expect(deck.stations[0].index).toBe(1);
    expect(deck.stations[0].genderAnchor).toBe('masculine');
    expect(deck.stations[1].genderAnchor).toBe('feminine');
    expect(deck.stations[2].genderAnchor).toBe('neuter');
  });

  it('builds the Hall of Traps False Friends Memory Palace', () => {
    const deck = buildFalseFriendsPalace(FALSE_FRIENDS);
    expect(deck.id).toBe('palace-hall-of-traps');
    expect(deck.stations.length).toBeGreaterThanOrEqual(6);
    expect(deck.stations[0].trapNote).toContain('NOT');
  });

  it('attaches interactive Wave A/B scenePresets to flagship tips', () => {
    const presets = ALL_TIPS.map((t) => t.visual?.scenePreset).filter(Boolean);
    expect(presets).toContain('german-v2-machine');
    expect(presets).toContain('tense-wave-flash');
    expect(presets).toContain('vocal-tract-sagittal');
    expect(presets).toContain('japanese-giving-arrows');
  });
});
