import { ExplanationVisual } from '../types';

/**
 * Curated pedagogical visuals mapped by Field Manual tip ID.
 * Merged cleanly in src/data/index.ts so Web and Native Apple (curriculum.json)
 * share one single source of truth.
 */
export const TIP_VISUALS_BY_ID: Record<string, ExplanationVisual> = {
  // =========================================================================
  // GERMAN TIPS
  // =========================================================================
  'ger-a1-verb-position-v2': {
    kind: 'sentence-bracket',
    scenePreset: 'german-v2-machine',
    title: 'The Iron V2 Verb-Second Slot & Satzklammer',
    subtitle: 'No matter what opens the sentence, the conjugated verb stays locked in Position 2.',
    items: [
      { badge: 'Pos 1 · Topic', label: 'Heute', detail: 'Subject or Time/Place', example: 'Ich / Heute', tone: 'sky', audioPrompt: 'Heute lerne ich Deutsch' },
      { badge: 'Pos 2 · V2', label: 'muss', detail: 'Conjugated verb (locked)', example: 'lerne / muss', tone: 'amber' },
      { badge: 'Midfield', label: 'ich Deutsch', detail: 'Subject + TeKaMoLo', example: 'ich fleißig Deutsch', tone: 'indigo' },
      { badge: 'End · Bracket', label: 'lernen.', detail: 'Infinitive / Participle / Prefix', example: 'lernen / eingekauft', tone: 'emerald' },
    ],
    arcs: [
      { from: 1, to: 3, label: 'Satzklammer (Verb Bracket)', tone: 'amber' },
    ],
    caption: 'When Time or Place moves to Position 1, the Subject simply steps behind the Position-2 verb.',
  },

  'ger-a2-cases-demystified': {
    kind: 'decision-flow',
    title: 'German 4-Case Selector (Only Masculine Shifts in Akkusativ)',
    subtitle: 'Identify the noun’s role in the sentence before picking der / den / dem / des.',
    items: [
      { badge: 'Who acts? (Wer?)', label: 'Nominativ', detail: 'Subject of the verb', example: 'der Mann · die Frau · das Kind', tone: 'sky', audioPrompt: 'Der Mann liest.' },
      { badge: 'Direct target? (Wen?)', label: 'Akkusativ', detail: 'ONLY masculine changes: der → den', example: 'Ich sehe den Mann.', tone: 'amber', audioPrompt: 'Ich sehe den Mann.' },
      { badge: 'Recipient? (Wem?)', label: 'Dativ', detail: 'dem (m/n) · der (f) · den +n (pl)', example: 'Ich helfe dem Mann.', tone: 'teal', audioPrompt: 'Ich helfe dem Mann.' },
      { badge: 'Ownership? (Wessen?)', label: 'Genitiv', detail: 'des (+s/es) · der (f/pl)', example: 'das Auto des Mannes', tone: 'indigo', audioPrompt: 'Das Auto des Mannes' },
    ],
    caption: 'Memory shortcut: Nominativ → Akkusativ only changes ONE box (der → den, ein → einen).',
  },

  'ger-a2-separable-verbs': {
    kind: 'word-anatomy',
    title: 'Separable Verb Split: Prefix Launches to the Very End',
    subtitle: 'In main clauses, stressed prefixes detach from the stem and seal the sentence.',
    items: [
      { badge: 'Prefix (Stressed)', label: 'auf-', detail: 'Launches to sentence end', tone: 'emerald', audioPrompt: 'aufstehen' },
      { badge: 'Verb Stem (V2)', label: 'stehen', detail: 'Conjugated in Position 2', tone: 'amber' },
      { badge: 'Main Clause', label: 'Ich stehe um 7 Uhr auf.', detail: 'V2 stem + final prefix', tone: 'sky', audioPrompt: 'Ich stehe um sieben Uhr auf.' },
    ],
    caption: 'With a modal verb (Ich muss um 7 Uhr aufstehen), the prefix stays glued at the end.',
  },

  'ger-b1-subordinate-kick': {
    kind: 'sentence-bracket',
    scenePreset: 'german-v2-machine',
    title: 'Subordinate Verb-Kicker (weil · dass · obwohl · wenn)',
    subtitle: 'Subordinating conjunctions kick the conjugated verb all the way to the clause end.',
    items: [
      { badge: 'Main Clause', label: 'Ich bleibe zu Hause,', detail: 'Normal V2 order', tone: 'sky', audioPrompt: 'Ich bleibe zu Hause, weil ich müde bin.' },
      { badge: 'Kicker', label: 'weil', detail: 'Subordinator (Position 0)', tone: 'rose' },
      { badge: 'Subject + Rest', label: 'ich müde', detail: 'Midfield stays intact', tone: 'indigo' },
      { badge: 'Kicked Verb', label: 'bin.', detail: 'Conjugated verb at very end', tone: 'emerald' },
    ],
    arcs: [
      { from: 1, to: 3, label: 'Kicks conjugated verb to END', tone: 'rose' },
    ],
    caption: 'Contrast: "denn" does NOT kick the verb (..., denn ich bin müde), whereas "weil" always kicks it.',
  },

  'ger-b1-polite-konjunktiv-2': {
    kind: 'register-ladder',
    title: 'German Politeness Escalator (Imperative → Konjunktiv II)',
    subtitle: 'Swap blunt commands for wäre / hätte / könnte / würde to sound immediately courteous.',
    items: [
      { badge: 'Direct', label: 'Blunt Command', detail: 'Only with close friends or emergencies', example: 'Gib mir das Salz!', tone: 'rose', audioPrompt: 'Gib mir das Salz!' },
      { badge: 'Neutral', label: 'Standard Polite Request', detail: 'Everyday shops & cafés', example: 'Kann ich bitte einen Kaffee haben?', tone: 'amber', audioPrompt: 'Kann ich bitte einen Kaffee haben?' },
      { badge: 'Polite', label: 'Konjunktiv II Softener', detail: 'Ideal for colleagues & strangers', example: 'Könnten Sie mir bitte helfen?', tone: 'sky', audioPrompt: 'Könnten Sie mir bitte helfen?' },
      { badge: 'Diplomatic', label: 'High-Register Konjunktiv II', detail: 'Formal emails & B2/C1 exams', example: 'Wären Sie so freundlich, mir das zu senden?', tone: 'emerald', audioPrompt: 'Wären Sie so freundlich, mir das zu senden?' },
    ],
  },

  'ger-b2-adjective-endings': {
    kind: 'decision-flow',
    title: 'Two-Step Adjective Ending Shortcut (No 48-Cell Table)',
    subtitle: 'Ask ONE question: Does the article already show the noun’s gender & case?',
    items: [
      { badge: 'Article shows case (der/die/das)', label: 'Weak Ending: -e or -en', detail: 'Use -e in Nom sg & Akk f/n; use -en everywhere else!', example: 'der gute Kaffee · mit dem guten Kaffee', tone: 'emerald', audioPrompt: 'der gute Kaffee, mit dem guten Kaffee' },
      { badge: 'Article hides gender (ein/mein)', label: 'Mixed: Show gender once', detail: 'Add -er (m), -e (f), -es (n) in Nom/Akk; -en elsewhere.', example: 'ein guter Kaffee · ein kleines Haus', tone: 'sky', audioPrompt: 'ein guter Kaffee, ein kleines Haus' },
      { badge: 'No article at all', label: 'Strong: Mirror der/die/das', detail: 'Adjective carries the definite article’s last letter.', example: 'guter Kaffee · frisches Brot', tone: 'amber', audioPrompt: 'guter Kaffee, frisches Brot' },
    ],
    caption: 'Rule of thumb: Signal the noun’s gender/case exactly ONCE per noun phrase.',
  },

  'ger-c1-nominalstil': {
    kind: 'contrast-matrix',
    title: 'Verbalstil (Spoken) vs. Nominalstil (C1 Academic)',
    subtitle: 'Pack entire subordinate clauses into compact preposition + noun phrases.',
    items: [
      { badge: 'Verbal (B1)', label: 'Weil die Kosten steigen, ...', detail: 'Clause with conjunction + conjugated verb', example: 'Da der Zug verspätet ist...', tone: 'sky' },
      { badge: 'Nominal (C1)', label: 'Aufgrund steigender Kosten...', detail: 'Preposition + Genitive / Dative noun phrase', example: 'Infolge der Zugverspätung...', tone: 'indigo', audioPrompt: 'Aufgrund steigender Kosten müssen wir sparen.' },
    ],
    caption: 'Essential for Goethe C1 / TestDaF Lesen & Schreiben: compress weil → aufgrund + Genitiv, obwohl → trotz + Genitiv.',
  },

  'ger-c2-nuance-particles-konjunktiv1': {
    kind: 'register-ladder',
    title: 'German Evidentiality: Fact vs. Reported Speech (Konjunktiv I)',
    subtitle: 'Signal journalistic distance without saying "allegedly".',
    items: [
      { badge: 'Direct Fact', label: 'Indikativ', detail: 'Speaker vouches for the truth', example: 'Er hat das Geld genommen.', tone: 'neutral' },
      { badge: 'Reported', label: 'Konjunktiv I (sei / habe)', detail: 'Neutral press reporting', example: 'Er habe das Geld genommen.', tone: 'sky', audioPrompt: 'Er habe das Geld genommen.' },
      { badge: 'Skeptical', label: 'Konjunktiv II (hätte / wäre)', detail: 'Used when K-I equals Indikativ, or to signal doubt', example: 'Sie hätten nichts gewusst.', tone: 'amber', audioPrompt: 'Sie hätten nichts gewusst.' },
    ],
  },

  // =========================================================================
  // ENGLISH TIPS
  // =========================================================================
  'eng-a1-th-sound': {
    kind: 'phonetic-articulatory',
    scenePreset: 'vocal-tract-sagittal',
    title: 'Voiceless /θ/ vs. Voiced /ð/ Tongue-Tip Contrast',
    subtitle: 'Exact same tongue position between the teeth — only vocal-cord vibration changes.',
    items: [
      { badge: '/θ/ Air Only', label: 'Voiceless TH (No throat buzz)', detail: 'Place tongue tip lightly between front teeth and exhale steady air.', example: 'think · three · bath', tone: 'sky', audioPrompt: 'think, three, bath' },
      { badge: '/ð/ Vocal Buzz', label: 'Voiced TH (Feel throat vibrate)', detail: 'Hold the exact same tongue spot and turn on your voice.', example: 'this · that · brother', tone: 'amber', audioPrompt: 'this, that, brother' },
    ],
    caption: 'Touch two fingers to your throat: /θ/ is silent air; /ð/ buzzes immediately.',
  },

  'eng-a2-irregular-verbs': {
    kind: 'contrast-matrix',
    title: 'Rhyme-Cluster Irregular Verbs (3 Patterns Cover 40+ Verbs)',
    subtitle: 'Group verbs by vowel melody instead of memorizing alphabetical lists.',
    items: [
      { badge: 'i → a → u', label: 'The Ring-Sang-Sung Family', detail: 'Clean descending vowel ladder', example: 'sing–sang–sung · drink–drank–drunk · swim–swam–swum', tone: 'sky', audioPrompt: 'sing, sang, sung; drink, drank, drunk' },
      { badge: '-ought / -aught', label: 'The Heavy Ending Family', detail: 'Past & participle are identical', example: 'buy–bought · bring–brought · teach–taught', tone: 'amber', audioPrompt: 'buy, bought; bring, brought; teach, taught' },
      { badge: 'No Change', label: 'The Triple-Same Family', detail: 'Short verbs ending in -t or -d', example: 'cut–cut–cut · put–put–put · cost–cost–cost', tone: 'emerald', audioPrompt: 'cut, put, cost' },
    ],
  },

  'eng-b1-phrasal-particles': {
    kind: 'spatial-map',
    title: 'Phrasal Verb Particle Metaphors (UP · OUT · OFF · THROUGH)',
    subtitle: 'Particles are not random — they encode physical direction & completion.',
    items: [
      { badge: 'UP', label: 'Completion / Total Finish', detail: 'Fill to the top or finish completely', example: 'eat up · use up · wrap up', tone: 'emerald', audioPrompt: 'wrap up, use up' },
      { badge: 'OUT', label: 'Exhaustion / Reveal', detail: 'Move from hidden inside to visible outside', example: 'find out · run out · figure out', tone: 'sky', audioPrompt: 'find out, figure out' },
      { badge: 'OFF', label: 'Separation / Delay', detail: 'Detach from surface or push away in time', example: 'put off · take off · call off', tone: 'amber', audioPrompt: 'put off, call off' },
      { badge: 'THROUGH', label: 'End-to-End Endurance', detail: 'Pass completely across a barrier', example: 'get through · go through · follow through', tone: 'indigo', audioPrompt: 'follow through, get through' },
    ],
  },

  'eng-c1-register-inversion': {
    kind: 'sentence-bracket',
    title: 'C1 Negative Inversion (Emphasis Architecture)',
    subtitle: 'Fronting a negative adverb triggers auxiliary-subject inversion like a question.',
    items: [
      { badge: 'Fronted Negative', label: 'Rarely / Not only', detail: 'High-impact opening adverb', tone: 'rose', audioPrompt: 'Rarely have I seen such precision.' },
      { badge: 'Auxiliary', label: 'have / did / had', detail: 'Inverted ahead of subject', tone: 'amber' },
      { badge: 'Subject', label: 'I / we', detail: 'Steps after auxiliary', tone: 'sky' },
      { badge: 'Main Verb', label: 'seen such precision.', detail: 'Completes the predicate', tone: 'emerald' },
    ],
    arcs: [
      { from: 1, to: 2, label: 'Auxiliary ↔ Subject Flip', tone: 'amber' },
    ],
    caption: 'High-band IELTS / C1 Advanced upgrade: "I have rarely seen..." → "Rarely have I seen..."',
  },

  'eng-c1-discourse-markers': {
    kind: 'register-ladder',
    title: 'Academic Hedging Scale (Certainty Calibration)',
    subtitle: 'Calibrate claims so your C1/C2 essays sound analytical rather than sweeping.',
    items: [
      { badge: 'Too Blunt', label: 'Absolute Claim', detail: 'Vulnerable to counter-examples', example: 'Remote work destroys team culture.', tone: 'rose' },
      { badge: 'Measured', label: 'Modal Softener', detail: 'Acknowledges probability', example: 'Remote work can erode informal cohesion.', tone: 'amber', audioPrompt: 'Remote work can erode informal cohesion.' },
      { badge: 'C1 Scholarly', label: 'Evidential Hedge', detail: 'Signals empirical nuance', example: 'Evidence suggests that remote work may weaken spontaneous ties.', tone: 'emerald', audioPrompt: 'Evidence suggests that remote work may weaken spontaneous ties.' },
    ],
  },

  // =========================================================================
  // FRENCH TIPS
  // =========================================================================
  'fr-a1-silent-consonants': {
    kind: 'contrast-matrix',
    title: 'French Final Consonants: The CaReFuL Rule',
    subtitle: 'Most final consonants are silent — EXCEPT C, R, F, L (usually pronounced).',
    items: [
      { badge: 'PRONOUNCED', label: 'C · R · F · L', detail: 'Usually audible at word end', example: 'sac · bonjour · chef · hôtel', tone: 'emerald', audioPrompt: 'sac, bonjour, chef, hôtel' },
      { badge: 'SILENT', label: 's · t · d · x · p · z', detail: 'Drop them unless followed by -e or liaison', example: 'Paris · petit · grand · beaucoup', tone: 'rose', audioPrompt: 'Paris, petit, grand, beaucoup' },
    ],
    caption: 'Exception to remember: infinitives ending in -er (parler, manger) drop the final r!',
  },

  'fr-a1-gender-suffixes': {
    kind: 'contrast-matrix',
    title: 'Le vs. La: 80% French Noun Suffix Predictor',
    subtitle: 'Check the noun ending first to predict masculine vs. feminine reliably.',
    items: [
      { badge: 'LE (Masc)', label: '-age · -ment · -eau · -isme', detail: 'Strong masculine endings', example: 'le voyage · le moment · le bureau', tone: 'sky', audioPrompt: 'le voyage, le moment, le bureau' },
      { badge: 'LA (Fem)', label: '-tion · -sion · -té · -ette · -ance', detail: '95%+ feminine reliability', example: 'la nation · la liberté · la baguette', tone: 'rose', audioPrompt: 'la nation, la liberté, la baguette' },
    ],
    caption: 'Watch the classic -age exceptions: la plage, la page, l’image, la cage, la nage.',
  },

  'fr-a2-passe-compose-imparfait': {
    kind: 'tense-timeline',
    scenePreset: 'tense-wave-flash',
    title: 'Passé Composé (Action Event) vs. Imparfait (Background Movie)',
    subtitle: 'Imparfait paints the ongoing scene; Passé Composé strikes like a camera flash.',
    items: [
      { badge: 'Imparfait', label: 'Background Scene / Habit', detail: 'Ongoing state, weather, age, routine', example: 'Il pleuvait quand...', tone: 'sky', position: 12, spanEnd: 46, audioPrompt: 'Il pleuvait quand je suis sorti.' },
      { badge: 'Passé Composé', label: 'Single Completed Event', detail: 'Interrupts the scene with a clear boundary', example: '...je suis sorti.', tone: 'amber', position: 32, audioPrompt: 'Je suis sorti.' },
      { badge: 'Now', label: 'Present Moment', detail: 'Point of narration', example: 'Maintenant', tone: 'neutral', position: 50 },
    ],
    caption: 'Think film-making: Imparfait = camera panning the backdrop; Passé Composé = plot action.',
  },

  'fr-b1-pronouns-y-en': {
    kind: 'decision-flow',
    title: 'French Pronouns Y vs. EN Compass',
    subtitle: 'Look at the preposition introducing the noun you want to replace.',
    items: [
      { badge: 'à / dans / sur / chez + place/thing', label: 'Use Y ("there / about it")', detail: 'Replaces à + non-person or any location', example: 'Je vais à Paris → J’y vais.', tone: 'sky', audioPrompt: 'Je vais à Paris. J’y vais.' },
      { badge: 'de / du / de la / des / quantity', label: 'Use EN ("some / of it")', detail: 'Replaces de + noun or numbered quantities', example: 'Je veux du café → J’en veux.', tone: 'emerald', audioPrompt: 'Je veux du café. J’en veux.' },
    ],
    caption: 'Both Y and EN sit right BEFORE the conjugated verb (or before the infinitive when two verbs appear).',
  },

  'fr-b2-subjonctif-weirdo': {
    kind: 'decision-flow',
    title: 'Indicatif vs. Subjonctif Trigger Check (WEIRDO)',
    subtitle: 'Fact/certainty stays in Indicatif; subjective will, emotion, or doubt triggers Subjonctif.',
    items: [
      { badge: 'Objective Fact / Certainty', label: 'Indicatif', detail: 'Je sais que · Je crois que · Il est sûr que', example: 'Je sais qu’il vient.', tone: 'sky', audioPrompt: 'Je sais qu’il vient.' },
      { badge: 'Will · Emotion · Doubt · Necessity', label: 'Subjonctif (que + stem)', detail: 'Il faut que · Je veux que · Je doute que', example: 'Il faut qu’il vienne.', tone: 'amber', audioPrompt: 'Il faut qu’il vienne.' },
    ],
    caption: '10-second stem hack: take the ils/elles present form, drop -ent, add -e, -es, -e, -ions, -iez, -ent.',
  },

  // =========================================================================
  // JAPANESE TIPS
  // =========================================================================
  'ja-a1-pitch-accent': {
    kind: 'phonetic-articulatory',
    title: 'Tokyo Pitch Accent Melody (High vs. Low Mora Steps)',
    subtitle: 'Japanese changes pitch (not volume) across moras — and mora 1 & 2 always differ.',
    items: [
      { badge: 'HL (頭高)', label: 'はし (箸 · Chopsticks)', detail: 'Starts HIGH on は, drops sharply on し.', example: 'HA-shi (high → low)', tone: 'amber', audioPrompt: 'はし' },
      { badge: 'LH(L) (尾高)', label: 'はし (橋 · Bridge)', detail: 'Starts LOW on は, rises on し, drops on following particle が.', example: 'ha-SHI-ga (low → high → low)', tone: 'sky', audioPrompt: 'はしが' },
      { badge: 'LH(H) (平板)', label: 'はし (端 · Edge)', detail: 'Starts LOW on は, rises on し, and stays HIGH on が.', example: 'ha-SHI-GA (low → high → high)', tone: 'emerald', audioPrompt: 'はしが' },
    ],
  },

  'ja-a1-wa-vs-ga': {
    kind: 'contrast-matrix',
    title: 'は (Wa) Topic Spotlight vs. が (Ga) Subject Laser',
    subtitle: 'は frames what we are talking about; が zooms in on the exact new/identified subject.',
    items: [
      { badge: 'は (Wa)', label: 'Stage Spotlight (Topic)', detail: 'Introduces known context ("As for X...") or contrast.', example: '私は学生です。(As for me, I’m a student.)', tone: 'sky', audioPrompt: '私は学生です。' },
      { badge: 'が (Ga)', label: 'Laser Pointer (Subject)', detail: 'Answers "WHO/WHAT?" and marks new information or likes/abilities.', example: '田中さんが来ました。(It was TANAKA who came.)', tone: 'amber', audioPrompt: '田中さんが来ました。' },
    ],
    caption: 'Test: If the sentence answers "Who did it?", use が. If it answers "Tell me about X", use は.',
  },

  'ja-a2-sov-particles': {
    kind: 'sentence-bracket',
    title: 'Japanese SOV Architecture: Every Particle Tags Its Own Noun',
    subtitle: 'Because particles label roles directly, nouns can shuffle — only the final verb is fixed.',
    items: [
      { badge: 'Topic · は', label: '私は', detail: 'As for me', tone: 'sky', audioPrompt: '私は図書館で本を読みます。' },
      { badge: 'Action Place · で', label: '図書館で', detail: 'At the library (activity)', tone: 'teal' },
      { badge: 'Direct Object · を', label: '本を', detail: 'Book (object)', tone: 'indigo' },
      { badge: 'Final Verb', label: '読みます。', detail: 'Verb always closes the sentence', tone: 'emerald' },
    ],
    arcs: [
      { from: 1, to: 3, label: 'Particles point forward → Final Verb', tone: 'teal' },
    ],
  },

  'ja-b1-kanji-radicals-readings': {
    kind: 'word-anatomy',
    title: 'Kanji Architecture: Meaning Radical + Sound Component',
    subtitle: 'Most kanji are not random strokes — they combine a semantic hint with a reading hint.',
    items: [
      { badge: 'Semantic Radical', label: '言 (Speech)', detail: 'Signals language / words', tone: 'sky' },
      { badge: 'Phonetic Part', label: '吾 (ゴ)', detail: 'Hints at On’yomi reading "go"', tone: 'amber' },
      { badge: 'Complete Kanji', label: '語 (かた-る / ゴ)', detail: 'Word / Language (日本語 = にほんご)', tone: 'emerald', audioPrompt: '日本語' },
    ],
    caption: 'Compound words (2+ kanji) usually take On’yomi (日本語); standalone kanji + okurigana take Kun’yomi (語る).',
  },

  'ja-b1-polite-vs-plain': {
    kind: 'register-ladder',
    title: 'Japanese Register Ladder: Plain → Polite → Honorific Keigo',
    subtitle: 'Match verb endings to social distance — never switch randomly mid-sentence.',
    items: [
      { badge: 'Plain (タメ口)', label: 'Friends & Inner Circle', detail: 'Dictionary / た / ない forms; also used inside clauses', example: '食べる · 食べた', tone: 'sky', audioPrompt: '食べる' },
      { badge: 'Polite (丁寧語)', label: 'Default Everyday Safe Zone', detail: 'です / ます — strangers, coworkers, JLPT default', example: '食べます · 食べました', tone: 'emerald', audioPrompt: '食べます' },
      { badge: 'Respectful (尊敬語)', label: 'Elevating Others’ Actions', detail: 'Clients, bosses, formal service', example: '召し上がります', tone: 'amber', audioPrompt: '召し上がります' },
      { badge: 'Humble (謙譲語)', label: 'Lowering Your Own Action', detail: 'Speaking about yourself to superiors', example: 'いただきます', tone: 'indigo', audioPrompt: 'いただきます' },
    ],
  },

  'ja-b2-transitive-intransitive': {
    kind: 'contrast-matrix',
    title: 'Transitive (他動詞 · を) vs. Intransitive (自動詞 · が)',
    subtitle: 'Did an agent actively cause the change, or did the state happen on its own?',
    items: [
      { badge: 'Agent + を', label: 'Transitive (Control)', detail: 'Someone intentionally acts on an object', example: 'ドアを開けました。(I opened the door.)', tone: 'amber', audioPrompt: 'ドアを開けました。' },
      { badge: 'State + が', label: 'Intransitive (State)', detail: 'Focuses on the resulting state or event', example: 'ドアが開きました。(The door opened.)', tone: 'teal', audioPrompt: 'ドアが開きました。' },
    ],
  },

  'ja-c1-giving-receiving-verbs': {
    kind: 'spatial-map',
    scenePreset: 'japanese-giving-arrows',
    title: 'Directional Favor Compass: あげる · くれる · もらう',
    subtitle: 'Japanese encodes social direction (In-Group "Me/Us" vs. Out-Group "Others") inside the verb.',
    items: [
      { badge: 'Me → Other', label: 'あげる (Give outward)', detail: 'Speaker or in-group gives to someone else', example: '友達に本をあげた。', tone: 'sky', audioPrompt: '友達に本をあげた。' },
      { badge: 'Other → Me', label: 'くれる (Give inward)', detail: 'Someone gives TO speaker / in-group (never use あげる!)', example: '友達が本をくれた。', tone: 'emerald', audioPrompt: '友達が本をくれた。' },
      { badge: 'Me ← Other', label: 'もらう (Receive)', detail: 'Speaker is the subject receiving from に/から', example: '友達に本をもらった。', tone: 'amber', audioPrompt: '友達に本をもらった。' },
    ],
  },

  'ja-c2-keigo-n1-discourse': {
    kind: 'register-ladder',
    title: '3-Tier Keigo Architecture (Sonkeigo · Kenjougo · Teineigo)',
    subtitle: 'Elevate the listener’s group up, lower your own group down, keep the frame polite.',
    items: [
      { badge: '尊敬語 ↑', label: 'Sonkeigo (Elevate Other)', detail: 'Applies ONLY to the other person’s actions', example: 'いらっしゃる · おっしゃる · ご覧になる', tone: 'amber', audioPrompt: 'いらっしゃる、おっしゃる' },
      { badge: '丁寧語 —', label: 'Teineigo (Polite Baseline)', detail: 'Polite sentence frame toward the listener', example: 'です · ます · でございます', tone: 'emerald', audioPrompt: 'でございます' },
      { badge: '謙譲語 ↓', label: 'Kenjougo (Humble Self)', detail: 'Applies ONLY to your / your company’s actions', example: '伺う · 申す · 拝見する', tone: 'indigo', audioPrompt: '伺う、拝見する' },
    ],
  },
};

/**
 * Curated pedagogical visuals attached to flagship Intensive Course lesson sections.
 * Complements the automatic FormulaRail rendered for all 288 sections.
 */
export const LESSON_SECTION_VISUALS_BY_ID: Record<string, ExplanationVisual> = {
  'en-a2-m1-s1': {
    kind: 'tense-timeline',
    scenePreset: 'tense-wave-flash',
    title: 'Past Continuous (Background) Interrupted by Past Simple',
    subtitle: 'Combine a long ongoing wave with a sharp interrupting moment.',
    items: [
      { badge: 'Ongoing Wave', label: 'Past Continuous', detail: 'was/were + verb-ing', example: 'I was cooking dinner...', tone: 'sky', position: 12, spanEnd: 46, audioPrompt: 'I was cooking dinner when the phone rang.' },
      { badge: 'Interruption', label: 'Past Simple', detail: 'Single sudden action', example: '...when the phone rang.', tone: 'amber', position: 34, audioPrompt: 'when the phone rang' },
    ],
  },
  'en-a2-m2-s1': {
    kind: 'tense-timeline',
    title: 'Three English Future Forms by Decision Timing',
    subtitle: 'Choose will, going to, or present continuous based on WHEN the plan was made.',
    items: [
      { badge: 'Fixed Diary', label: 'Present Continuous', detail: 'Booked time & place with others', example: 'I’m meeting Anna at 6.', tone: 'emerald', position: 62, audioPrompt: 'I am meeting Anna at six.' },
      { badge: 'Prior Intention', label: 'Be Going To', detail: 'Decided before speaking / visible evidence', example: 'I’m going to study medicine.', tone: 'sky', position: 76, audioPrompt: 'I am going to study medicine.' },
      { badge: 'Instant Decision', label: 'Will', detail: 'Spontaneous offer, promise, or prediction', example: 'I’ll grab the door!', tone: 'amber', position: 90, audioPrompt: 'I will grab the door.' },
    ],
  },
  'de-a1-m1-s1': TIP_VISUALS_BY_ID['ger-a1-verb-position-v2'],
  'de-a2-m1-s1': {
    kind: 'sentence-bracket',
    title: 'German Perfekt Satzklammer (haben/sein in V2 + Partizip II at End)',
    subtitle: 'Auxiliary verb locks Position 2; the Partizip II seals the very end of the sentence.',
    items: [
      { badge: 'Pos 1', label: 'Gestern', detail: 'Time opens', tone: 'sky', audioPrompt: 'Gestern habe ich ein Buch gelesen.' },
      { badge: 'Pos 2 · Aux', label: 'habe', detail: 'haben (default) / sein (motion)', tone: 'amber' },
      { badge: 'Midfield', label: 'ich ein Buch', detail: 'Subject + Object', tone: 'indigo' },
      { badge: 'End · Partizip II', label: 'gelesen.', detail: 'Always final in main clause', tone: 'emerald' },
    ],
    arcs: [{ from: 1, to: 3, label: 'Perfekt Bracket', tone: 'amber' }],
  },
  'de-b1-m1-s1': {
    kind: 'contrast-matrix',
    title: 'Concession Syntax Flip: obwohl (Verb-End) vs. trotzdem (Verb-2)',
    subtitle: 'Same meaning ("although / nevertheless"), completely different verb positions.',
    items: [
      { badge: 'Verb → END', label: 'obwohl (Subordinator)', detail: 'Kicks conjugated verb to the end', example: 'Obwohl es regnet, gehen wir raus.', tone: 'rose', audioPrompt: 'Obwohl es regnet, gehen wir raus.' },
      { badge: 'Verb in POS 2', label: 'trotzdem (Adverb)', detail: 'Takes Position 1, so verb follows immediately', example: 'Es regnet. Trotzdem gehen wir raus.', tone: 'emerald', audioPrompt: 'Es regnet. Trotzdem gehen wir raus.' },
    ],
  },
  'fr-a2-m1-s1': TIP_VISUALS_BY_ID['fr-a2-passe-compose-imparfait'],
  'fr-b1-m1-s1': TIP_VISUALS_BY_ID['fr-b1-pronouns-y-en'],
  'fr-b2-m1-s1': TIP_VISUALS_BY_ID['fr-b2-subjonctif-weirdo'],
  'ja-a1-m2-s1': {
    kind: 'spatial-map',
    scenePreset: 'japanese-kosoado-people',
    title: 'Japanese こ・そ・あ Distance Rings (Ko-So-A-Do)',
    subtitle: 'Pick the prefix based on distance from the Speaker and the Listener.',
    items: [
      { badge: 'こ (Ko)', label: 'これ / ここ (Near Speaker)', detail: 'Within my personal reach', example: 'これをください。(This one please)', tone: 'emerald', audioPrompt: 'これをください。' },
      { badge: 'そ (So)', label: 'それ / そこ (Near Listener)', detail: 'Closer to you than to me', example: 'それは何ですか。(What is that?)', tone: 'sky', audioPrompt: 'それは何ですか。' },
      { badge: 'あ (A)', label: 'あれ / あそこ (Far from Both)', detail: 'Visible over there, away from both of us', example: 'あそこに駅があります。(Station over there)', tone: 'amber', audioPrompt: 'あそこに駅があります。' },
      { badge: 'ど (Do)', label: 'どれ / どこ (Question)', detail: 'Which one / Where?', example: 'どれがいいですか。', tone: 'indigo', audioPrompt: 'どれがいいですか。' },
    ],
  },
};
