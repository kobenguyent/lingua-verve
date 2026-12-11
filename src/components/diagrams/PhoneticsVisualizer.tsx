import React from 'react';
import { Volume2, Sparkles } from 'lucide-react';
import { soundEngine } from '../../utils/audio';

interface PhoneticsVisualizerProps {
  languageId: string;
}

export const PhoneticsVisualizer: React.FC<PhoneticsVisualizerProps> = ({ languageId }) => {
  const isGerman = languageId === 'german';

  const handleSpeak = (text: string, lang: string = isGerman ? 'german' : 'english') => {
    soundEngine.playClickSound();
    soundEngine.speak(text, lang, true); // Slightly slower for clear phonetic demonstration
  };

  if (isGerman) {
    return (
      <div className="my-4 p-4 rounded-2xl bg-gradient-to-br from-slate-900 to-indigo-950 text-white border border-indigo-500/30 shadow-lg space-y-3">
        <div className="flex items-center justify-between">
          <div>
            <span className="text-[10px] font-bold uppercase tracking-wider text-amber-400 flex items-center gap-1">
              <Sparkles className="w-3 h-3" />
              <span>Articulatory Mouth Shapes</span>
            </span>
            <h4 className="text-sm font-extrabold text-white">
              Vocal Mechanics: German Umlauts & CH
            </h4>
          </div>
          <span className="text-xs font-mono px-2 py-0.5 rounded bg-indigo-500/20 text-indigo-300">
            IPA [y] [ø] [ç] [x]
          </span>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5 text-xs">
          {/* Ü sound */}
          <div className="p-3 rounded-xl bg-slate-800/80 border border-slate-700/80 flex items-center justify-between">
            <div className="space-y-0.5">
              <span className="font-bold text-amber-300 text-sm">Ü [y] — The Whistle Trap</span>
              <p className="text-[11px] text-slate-300">
                Round lips tight like &ldquo;oo&rdquo;, then speak &ldquo;ee&rdquo;.
              </p>
              <div className="font-mono text-[11px] text-slate-400">Küche, über, Tür</div>
            </div>
            <button
              onClick={() => handleSpeak('Küche, über, Tür', 'german')}
              className="p-2 rounded-xl bg-amber-500/20 hover:bg-amber-500/40 text-amber-300 transition-colors shrink-0 ml-2"
              title="Hear Ü sound"
            >
              <Volume2 className="w-4 h-4" />
            </button>
          </div>

          {/* Ö sound */}
          <div className="p-3 rounded-xl bg-slate-800/80 border border-slate-700/80 flex items-center justify-between">
            <div className="space-y-0.5">
              <span className="font-bold text-sky-300 text-sm">Ö [ø] — Rounded &ldquo;Eh&rdquo;</span>
              <p className="text-[11px] text-slate-300">
                Round lips like &ldquo;oh&rdquo;, but say &ldquo;eh&rdquo; inside.
              </p>
              <div className="font-mono text-[11px] text-slate-400">schön, hören, Köln</div>
            </div>
            <button
              onClick={() => handleSpeak('schön, hören, Köln', 'german')}
              className="p-2 rounded-xl bg-sky-500/20 hover:bg-sky-500/40 text-sky-300 transition-colors shrink-0 ml-2"
              title="Hear Ö sound"
            >
              <Volume2 className="w-4 h-4" />
            </button>
          </div>

          {/* Soft Ich-Laut */}
          <div className="p-3 rounded-xl bg-slate-800/80 border border-slate-700/80 flex items-center justify-between">
            <div className="space-y-0.5">
              <span className="font-bold text-purple-300 text-sm">Ich-Laut [ç]</span>
              <p className="text-[11px] text-slate-300">
                Soft hissing cat breath against hard palate after e, i, ä, ö, ü.
              </p>
              <div className="font-mono text-[11px] text-slate-400">ich, nicht, echt</div>
            </div>
            <button
              onClick={() => handleSpeak('ich, nicht, echt', 'german')}
              className="p-2 rounded-xl bg-purple-500/20 hover:bg-purple-500/40 text-purple-300 transition-colors shrink-0 ml-2"
              title="Hear Ich-Laut"
            >
              <Volume2 className="w-4 h-4" />
            </button>
          </div>

          {/* Throaty Ach-Laut */}
          <div className="p-3 rounded-xl bg-slate-800/80 border border-slate-700/80 flex items-center justify-between">
            <div className="space-y-0.5">
              <span className="font-bold text-rose-300 text-sm">Ach-Laut [x]</span>
              <p className="text-[11px] text-slate-300">
                Throaty friction at soft palate after a, o, u, au.
              </p>
              <div className="font-mono text-[11px] text-slate-400">Buch, Bach, kochen</div>
            </div>
            <button
              onClick={() => handleSpeak('Buch, Bach, kochen', 'german')}
              className="p-2 rounded-xl bg-rose-500/20 hover:bg-rose-500/40 text-rose-300 transition-colors shrink-0 ml-2"
              title="Hear Ach-Laut"
            >
              <Volume2 className="w-4 h-4" />
            </button>
          </div>
        </div>
      </div>
    );
  }

  if (languageId === 'french') {
    return (
      <div className="my-4 p-4 rounded-2xl bg-gradient-to-br from-slate-900 to-indigo-950 text-white border border-indigo-500/30 shadow-lg space-y-3">
        <div className="flex items-center justify-between">
          <div>
            <span className="text-[10px] font-bold uppercase tracking-wider text-rose-400 flex items-center gap-1">
              <Sparkles className="w-3 h-3" />
              <span>Articulatory Resonance</span>
            </span>
            <h4 className="text-sm font-extrabold text-white">
              French Nasal Vowels, Uvular R &amp; Liaison
            </h4>
          </div>
          <span className="text-xs font-mono px-2 py-0.5 rounded bg-indigo-500/20 text-indigo-300">
            IPA [ɑ̃] [ɔ̃] [ɛ̃] [ʁ]
          </span>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5 text-xs">
          <div className="p-3 rounded-xl bg-slate-800/80 border border-slate-700/80 flex items-center justify-between">
            <div className="space-y-0.5">
              <span className="font-bold text-rose-300 text-sm">Nasal [ɑ̃] / [ɔ̃] / [ɛ̃]</span>
              <p className="text-[11px] text-slate-300">
                Lower the soft palate so air flows through nose + mouth; never touch tongue to ridge for &ldquo;n&rdquo;.
              </p>
              <div className="font-mono text-[11px] text-slate-400">sans, bon, vin, pain</div>
            </div>
            <button
              onClick={() => handleSpeak('sans, bon, vin, pain', 'french')}
              className="p-2 rounded-xl bg-rose-500/20 hover:bg-rose-500/40 text-rose-300 transition-colors shrink-0 ml-2"
              title="Hear French nasal vowels"
            >
              <Volume2 className="w-4 h-4" />
            </button>
          </div>

          <div className="p-3 rounded-xl bg-slate-800/80 border border-slate-700/80 flex items-center justify-between">
            <div className="space-y-0.5">
              <span className="font-bold text-sky-300 text-sm">Uvular R [ʁ]</span>
              <p className="text-[11px] text-slate-300">
                Gentle friction at the back uvula (soft gargle), tongue tip resting behind lower teeth.
              </p>
              <div className="font-mono text-[11px] text-slate-400">rue, Paris, merci</div>
            </div>
            <button
              onClick={() => handleSpeak('rue, Paris, merci', 'french')}
              className="p-2 rounded-xl bg-sky-500/20 hover:bg-sky-500/40 text-sky-300 transition-colors shrink-0 ml-2"
              title="Hear French uvular R"
            >
              <Volume2 className="w-4 h-4" />
            </button>
          </div>

          <div className="p-3 rounded-xl bg-slate-800/80 border border-slate-700/80 flex items-center justify-between">
            <div className="space-y-0.5">
              <span className="font-bold text-amber-300 text-sm">Front Rounded U [y] vs. OU [u]</span>
              <p className="text-[11px] text-slate-300">
                Keep tight &ldquo;oo&rdquo; lips while pushing tongue forward to &ldquo;ee&rdquo; for u.
              </p>
              <div className="font-mono text-[11px] text-slate-400">tu / tout · rue / roue</div>
            </div>
            <button
              onClick={() => handleSpeak('tu, tout, rue, roue', 'french')}
              className="p-2 rounded-xl bg-amber-500/20 hover:bg-amber-500/40 text-amber-300 transition-colors shrink-0 ml-2"
              title="Hear U vs OU contrast"
            >
              <Volume2 className="w-4 h-4" />
            </button>
          </div>

          <div className="p-3 rounded-xl bg-slate-800/80 border border-slate-700/80 flex items-center justify-between">
            <div className="space-y-0.5">
              <span className="font-bold text-emerald-300 text-sm">Liaison Link [z] / [t]</span>
              <p className="text-[11px] text-slate-300">
                Silent final consonants wake up before a vowel: les‿amis, vous‿avez.
              </p>
              <div className="font-mono text-[11px] text-slate-400">les amis, nous avons</div>
            </div>
            <button
              onClick={() => handleSpeak('les amis, nous avons', 'french')}
              className="p-2 rounded-xl bg-emerald-500/20 hover:bg-emerald-500/40 text-emerald-300 transition-colors shrink-0 ml-2"
              title="Hear French liaison"
            >
              <Volume2 className="w-4 h-4" />
            </button>
          </div>
        </div>
      </div>
    );
  }

  if (languageId === 'japanese') {
    return (
      <div className="my-4 p-4 rounded-2xl bg-gradient-to-br from-slate-900 to-teal-950 text-white border border-teal-500/30 shadow-lg space-y-3">
        <div className="flex items-center justify-between">
          <div>
            <span className="text-[10px] font-bold uppercase tracking-wider text-teal-300 flex items-center gap-1">
              <Sparkles className="w-3 h-3" />
              <span>Mora Timing &amp; Pitch Contour</span>
            </span>
            <h4 className="text-sm font-extrabold text-white">
              Japanese Rhythm: Equal Moras, Geminate っ &amp; Pitch
            </h4>
          </div>
          <span className="text-xs font-mono px-2 py-0.5 rounded bg-teal-500/20 text-teal-200">
            拍 (Mora) · 高低アクセント
          </span>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5 text-xs">
          <div className="p-3 rounded-xl bg-slate-800/80 border border-slate-700/80 flex items-center justify-between">
            <div className="space-y-1">
              <span className="font-bold text-teal-300 text-sm">Long Vowels (4 vs. 5 Beats)</span>
              <div className="flex items-center gap-1 font-mono text-[11px]">
                <span className="px-1.5 py-0.5 rounded bg-teal-500/20 text-teal-200">お・ば・さ・ん (4)</span>
                <span className="text-slate-400">vs</span>
                <span className="px-1.5 py-0.5 rounded bg-amber-500/20 text-amber-200">お・ば・あ・さ・ん (5)</span>
              </div>
              <p className="text-[11px] text-slate-300">
                Aunt vs. Grandmother — hold every mora for the exact same beat.
              </p>
            </div>
            <button
              onClick={() => handleSpeak('おばさん、おばあさん', 'japanese')}
              className="p-2 rounded-xl bg-teal-500/20 hover:bg-teal-500/40 text-teal-300 transition-colors shrink-0 ml-2"
              title="Hear mora contrast"
            >
              <Volume2 className="w-4 h-4" />
            </button>
          </div>

          <div className="p-3 rounded-xl bg-slate-800/80 border border-slate-700/80 flex items-center justify-between">
            <div className="space-y-1">
              <span className="font-bold text-amber-300 text-sm">Small っ (1-Beat Hold)</span>
              <div className="flex items-center gap-1 font-mono text-[11px]">
                <span className="px-1.5 py-0.5 rounded bg-slate-700 text-slate-200">き・て (come)</span>
                <span className="text-slate-400">vs</span>
                <span className="px-1.5 py-0.5 rounded bg-amber-500/20 text-amber-200">き・[っ]・て (stamp)</span>
              </div>
              <p className="text-[11px] text-slate-300">
                Freeze the consonant closure for one full silent beat before release.
              </p>
            </div>
            <button
              onClick={() => handleSpeak('きて、きって', 'japanese')}
              className="p-2 rounded-xl bg-amber-500/20 hover:bg-amber-500/40 text-amber-300 transition-colors shrink-0 ml-2"
              title="Hear geminate pause"
            >
              <Volume2 className="w-4 h-4" />
            </button>
          </div>

          <div className="p-3 rounded-xl bg-slate-800/80 border border-slate-700/80 flex items-center justify-between">
            <div className="space-y-0.5">
              <span className="font-bold text-sky-300 text-sm">Pitch Accent (H / L)</span>
              <p className="text-[11px] text-slate-300">
                Pitch (not loudness) distinguishes words: はし (HL chopsticks · LH bridge).
              </p>
              <div className="font-mono text-[11px] text-slate-400">はし (箸) · はし (橋)</div>
            </div>
            <button
              onClick={() => handleSpeak('はし、あめ', 'japanese')}
              className="p-2 rounded-xl bg-sky-500/20 hover:bg-sky-500/40 text-sky-300 transition-colors shrink-0 ml-2"
              title="Hear Japanese pitch"
            >
              <Volume2 className="w-4 h-4" />
            </button>
          </div>

          <div className="p-3 rounded-xl bg-slate-800/80 border border-slate-700/80 flex items-center justify-between">
            <div className="space-y-0.5">
              <span className="font-bold text-rose-300 text-sm">Alveolar Tap R [ɾ]</span>
              <p className="text-[11px] text-slate-300">
                One quick light tongue tap against the ridge behind upper teeth (between R and D).
              </p>
              <div className="font-mono text-[11px] text-slate-400">ら・り・る・れ・ろ · ありがとう</div>
            </div>
            <button
              onClick={() => handleSpeak('らりるれろ、ありがとう', 'japanese')}
              className="p-2 rounded-xl bg-rose-500/20 hover:bg-rose-500/40 text-rose-300 transition-colors shrink-0 ml-2"
              title="Hear Japanese R tap"
            >
              <Volume2 className="w-4 h-4" />
            </button>
          </div>
        </div>
      </div>
    );
  }

  // English phonetics
  return (
    <div className="my-4 p-4 rounded-2xl bg-gradient-to-br from-slate-900 to-sky-950 text-white border border-sky-500/30 shadow-lg space-y-3">
      <div className="flex items-center justify-between">
        <div>
          <span className="text-[10px] font-bold uppercase tracking-wider text-sky-400 flex items-center gap-1">
            <Sparkles className="w-3 h-3" />
            <span>Phonetic Mechanics</span>
          </span>
          <h4 className="text-sm font-extrabold text-white">
            English Phonetic Blueprint: Schwa & TH
          </h4>
        </div>
        <span className="text-xs font-mono px-2 py-0.5 rounded bg-sky-500/20 text-sky-300">
          IPA /ə/ /θ/ /ð/
        </span>
      </div>

      <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5 text-xs">
        {/* Schwa */}
        <div className="p-3 rounded-xl bg-slate-800/80 border border-slate-700/80 flex items-center justify-between">
          <div className="space-y-0.5">
            <span className="font-bold text-sky-300 text-sm">The Neutral Schwa /ə/</span>
            <p className="text-[11px] text-slate-300">
              Zero muscular tension; relaxed central sigh. Over 60% of vowels!
            </p>
            <div className="font-mono text-[11px] text-slate-400">banana, photograph, today</div>
          </div>
          <button
            onClick={() => handleSpeak('banana, photograph, today', 'english')}
            className="p-2 rounded-xl bg-sky-500/20 hover:bg-sky-500/40 text-sky-300 transition-colors shrink-0 ml-2"
            title="Hear Schwa words"
          >
            <Volume2 className="w-4 h-4" />
          </button>
        </div>

        {/* Voiced vs Voiceless TH */}
        <div className="p-3 rounded-xl bg-slate-800/80 border border-slate-700/80 flex items-center justify-between">
          <div className="space-y-0.5">
            <span className="font-bold text-amber-300 text-sm">Voiced /ð/ vs. Voiceless /θ/</span>
            <p className="text-[11px] text-slate-300">
              Tongue lightly between teeth. Breath (/θ/) vs Vocal cord hum (/ð/).
            </p>
            <div className="font-mono text-[11px] text-slate-400">think (breath) vs this (vocal)</div>
          </div>
          <button
            onClick={() => handleSpeak('think, thanks, this, that', 'english')}
            className="p-2 rounded-xl bg-amber-500/20 hover:bg-amber-500/40 text-amber-300 transition-colors shrink-0 ml-2"
            title="Hear TH contrast"
          >
            <Volume2 className="w-4 h-4" />
          </button>
        </div>
      </div>
    </div>
  );
};
