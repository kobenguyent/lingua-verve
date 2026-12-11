import { FalseFriendItem, UnitVocabCard } from '../types';

export type GenderAnchor = 'masculine' | 'feminine' | 'neuter' | 'none';

export interface MemoryPalaceStation {
  index: number; // 1..6 clockwise
  x: number; // 0..480 SVG room coordinate
  y: number; // 0..320 SVG room coordinate
  labelY: number;
  icon: string;
  defaultLocus: string;
  customLocus?: string;
  term: string;
  translation: string;
  pronunciation?: string;
  trapNote?: string;
  genderAnchor: GenderAnchor;
  acousticKeyword: string;
  mnemonicScene: string;
  strength: number; // 0=New, 1=Forgot, 2=Locked
}

export interface MemoryPalaceDeck {
  id: string;
  title: string;
  languageId: string;
  stations: MemoryPalaceStation[];
}

const CLOCKWISE_SLOTS = [
  { index: 1, x: 86, y: 226, labelY: 262, icon: '🚪', defaultLocus: '1. Front Doorway' },
  { index: 2, x: 86, y: 88, labelY: 124, icon: '🧥', defaultLocus: '2. Coat Rack' },
  { index: 3, x: 240, y: 76, labelY: 112, icon: '🍽', defaultLocus: '3. Kitchen Counter' },
  { index: 4, x: 392, y: 88, labelY: 124, icon: '🪟', defaultLocus: '4. Tall Window' },
  { index: 5, x: 392, y: 222, labelY: 258, icon: '💡', defaultLocus: '5. Corner Lamp' },
  { index: 6, x: 240, y: 238, labelY: 266, icon: '📚', defaultLocus: '6. Bookshelf' },
];

export function detectGenderAnchor(term: string, languageId: string): GenderAnchor {
  const lower = term.trim().toLowerCase();
  if (languageId === 'german') {
    if (lower.startsWith('der ')) return 'masculine';
    if (lower.startsWith('die ')) return 'feminine';
    if (lower.startsWith('das ')) return 'neuter';
  } else if (languageId === 'french') {
    if (lower.startsWith('le ') || lower.startsWith('un ')) return 'masculine';
    if (lower.startsWith('la ') || lower.startsWith('une ')) return 'feminine';
  }
  return 'none';
}

export function genderAnchorLabel(anchor: GenderAnchor, languageId: string): string {
  if (languageId === 'french') {
    if (anchor === 'masculine') return '🛡 LE (Masc)';
    if (anchor === 'feminine') return '🌹 LA (Fem)';
  }
  if (anchor === 'masculine') return '🛡 DER (Masc)';
  if (anchor === 'feminine') return '🌹 DIE (Fem)';
  if (anchor === 'neuter') return '💎 DAS (Neut)';
  return 'Anchor';
}

export function buildUnitMemoryPalace(
  unitId: string,
  unitTitle: string,
  languageId: string,
  vocabCards: UnitVocabCard[]
): MemoryPalaceDeck {
  const slice = vocabCards.slice(0, CLOCKWISE_SLOTS.length);
  const stations: MemoryPalaceStation[] = slice.map((card, idx) => {
    const slot = CLOCKWISE_SLOTS[idx];
    const gender = detectGenderAnchor(card.term, languageId);
    const genderCue =
      gender === 'masculine'
        ? 'glowing blue steel shield'
        : gender === 'feminine'
        ? 'giant glowing rose'
        : gender === 'neuter'
        ? 'floating emerald crystal'
        : 'vivid spotlight';

    return {
      index: slot.index,
      x: slot.x,
      y: slot.y,
      labelY: slot.labelY,
      icon: slot.icon,
      defaultLocus: slot.defaultLocus,
      term: card.term,
      translation: card.meaning,
      pronunciation: card.pronunciation,
      genderAnchor: gender,
      acousticKeyword: card.pronunciation || card.term,
      mnemonicScene: `At ${slot.defaultLocus.split('. ')[1]}, picture "${card.meaning}" paired with a ${genderCue}. Say aloud: "${card.example}"`,
      strength: 0,
    };
  });

  return {
    id: `palace-unit-${unitId}`,
    title: `${unitTitle} — Memory Room`,
    languageId,
    stations,
  };
}

export function buildFalseFriendsPalace(items: FalseFriendItem[]): MemoryPalaceDeck {
  const slice = items.slice(0, CLOCKWISE_SLOTS.length);
  const stations: MemoryPalaceStation[] = slice.map((item, idx) => {
    const slot = CLOCKWISE_SLOTS[idx];
    const gender = detectGenderAnchor(item.word, item.languageId);
    return {
      index: slot.index,
      x: slot.x,
      y: slot.y,
      labelY: slot.labelY,
      icon: slot.icon,
      defaultLocus: slot.defaultLocus,
      term: item.word,
      translation: item.actualMeaning,
      trapNote: `NOT ${item.confusedWith}`,
      genderAnchor: gender,
      acousticKeyword: item.confusedWith,
      mnemonicScene: `At ${slot.defaultLocus.split('. ')[1]}: ${item.memoryHack}`,
      strength: 0,
    };
  });

  return {
    id: 'palace-hall-of-traps',
    title: 'Hall of Traps — False Friends Memory Palace',
    languageId: slice[0]?.languageId ?? 'german',
    stations,
  };
}
