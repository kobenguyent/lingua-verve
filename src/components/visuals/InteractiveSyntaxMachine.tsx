import React, { useState } from 'react';
import { Volume2 } from 'lucide-react';
import { soundEngine } from '../../utils/audio';

type SyntaxMode = 'normal' | 'heute' | 'weil';

const SLOT_LEFT = ['0%', '25.5%', '51%', '76.5%'] as const;

export const InteractiveSyntaxMachine: React.FC<{ initialMode?: SyntaxMode }> = ({
  initialMode = 'normal',
}) => {
  const [mode, setMode] = useState<SyntaxMode>(initialMode);

  const speakCurrent = () => {
    const sentences: Record<SyntaxMode, string> = {
      normal: 'Ich muss heute Deutsch lernen.',
      heute: 'Heute muss ich Deutsch lernen.',
      weil: 'Ich bleibe hier, weil ich heute Deutsch lernen muss.',
    };
    soundEngine.playClickSound();
    soundEngine.speak(sentences[mode], 'german', false);
  };

  const pos =
    mode === 'normal'
      ? { ich: SLOT_LEFT[0], muss: SLOT_LEFT[1], heute: SLOT_LEFT[2], lernen: SLOT_LEFT[3], weil: SLOT_LEFT[0] }
      : mode === 'heute'
      ? { heute: SLOT_LEFT[0], muss: SLOT_LEFT[1], ich: SLOT_LEFT[2], lernen: SLOT_LEFT[3], weil: SLOT_LEFT[0] }
      : { weil: SLOT_LEFT[0], ich: SLOT_LEFT[1], heute: SLOT_LEFT[2], muss: SLOT_LEFT[3], lernen: SLOT_LEFT[3] };

  return (
    <div className="space-y-3" aria-label="Interactive German V2 and Verb-Kicker Syntax Machine">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div className="flex flex-wrap gap-1.5">
          {(
            [
              ['normal', '1. Normal: Ich …'],
              ['heute', '2. Time First: Heute …'],
              ['weil', '3. Kicker: …, weil …'],
            ] as const
          ).map(([key, label]) => (
            <button
              key={key}
              type="button"
              onClick={() => {
                soundEngine.playClickSound();
                setMode(key);
              }}
              className={`px-3 py-1.5 rounded-xl text-xs font-bold border transition-all ${
                mode === key
                  ? 'bg-sky-600 text-white border-sky-600 shadow-sm'
                  : 'bg-white/80 dark:bg-slate-800/80 text-slate-600 dark:text-slate-300 border-slate-200 dark:border-slate-700 hover:border-sky-400'
              }`}
            >
              {label}
            </button>
          ))}
        </div>

        <button
          type="button"
          onClick={speakCurrent}
          className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl text-xs font-bold bg-sky-600 text-white hover:bg-sky-500 transition-colors"
        >
          <Volume2 className="w-3.5 h-3.5" />
          <span>Listen</span>
        </button>
      </div>

      <div className="rounded-xl bg-white/80 dark:bg-slate-950/70 border border-slate-200 dark:border-slate-800 p-3.5 overflow-x-auto">
        <div className="min-w-[520px]">
          <svg viewBox="0 0 800 80" className="w-full h-16 overflow-visible" aria-hidden="true">
            <defs>
              <linearGradient id="lvArchGrad" x1="0%" y1="0%" x2="100%" y2="0%">
                <stop offset="0%" stopColor="#f59e0b" />
                <stop offset="100%" stopColor="#10b981" />
              </linearGradient>
            </defs>

            {/* V2 Crown Lock over Slot 2 (x=298) */}
            <g style={{ opacity: mode === 'weil' ? 0 : 1, transition: 'opacity 0.35s ease' }}>
              <rect x="234" y="4" width="128" height="24" rx="12" fill="rgba(245, 158, 11, 0.16)" stroke="#f59e0b" strokeWidth="1.5" />
              <text x="298" y="20" textAnchor="middle" fontSize="11.5" fontWeight="800" fill="#d97706">
                V2 LOCKED
              </text>
              <line x1="298" y1="28" x2="298" y2="70" stroke="#f59e0b" strokeWidth="2" strokeDasharray="4 4" />
              <circle cx="298" cy="70" r="4" fill="#f59e0b" />
            </g>

            {/* Satzklammer Arch (Slot 2 -> Slot 4) */}
            <g style={{ opacity: mode === 'weil' ? 0 : 1, transition: 'opacity 0.35s ease' }}>
              <path d="M 304 70 Q 505 8 706 70" fill="none" stroke="url(#lvArchGrad)" strokeWidth="2.8" strokeDasharray="7 5" />
              <circle cx="706" cy="70" r="4" fill="#10b981" />
              <rect x="444" y="14" width="122" height="22" rx="11" fill="rgba(16, 185, 129, 0.14)" stroke="#10b981" strokeWidth="1.2" />
              <text x="505" y="29" textAnchor="middle" fontSize="11" fontWeight="700" fill="#059669">
                Verb Bracket
              </text>
            </g>

            {/* Weil Verb-Kicker Launch Arc */}
            <g style={{ opacity: mode === 'weil' ? 1 : 0, transition: 'opacity 0.35s ease' }}>
              <path d="M 94 70 Q 400 -4 700 68" fill="none" stroke="#f43f5e" strokeWidth="3" strokeDasharray="8 4" />
              <polygon points="708,70 694,61 698,75" fill="#f43f5e" />
              <circle cx="94" cy="70" r="4" fill="#f43f5e" />
              <rect x="290" y="6" width="220" height="24" rx="12" fill="rgba(244, 63, 94, 0.16)" stroke="#f43f5e" strokeWidth="1.4" />
              <text x="400" y="22" textAnchor="middle" fontSize="11.5" fontWeight="800" fill="#e11d48">
                WEIL KICKS VERB TO END
              </text>
            </g>
          </svg>

          {/* 4-Slot Animated Track */}
          <div className="relative h-[104px]">
            <div className="absolute inset-0 pointer-events-none">
              <div className="absolute top-0 bottom-0 left-0 w-[23.5%] rounded-xl border border-dashed border-slate-300 dark:border-slate-700 flex items-end justify-center pb-1.5 text-[11px] font-mono text-slate-400">
                Slot 1
              </div>
              <div className="absolute top-0 bottom-0 left-[25.5%] w-[23.5%] rounded-xl border-2 border-dashed border-amber-500/40 bg-amber-500/5 flex items-end justify-center pb-1.5 text-[11px] font-mono font-bold text-amber-600 dark:text-amber-400">
                Slot 2 (V2)
              </div>
              <div className="absolute top-0 bottom-0 left-[51%] w-[23.5%] rounded-xl border border-dashed border-slate-300 dark:border-slate-700 flex items-end justify-center pb-1.5 text-[11px] font-mono text-slate-400">
                Midfield
              </div>
              <div className="absolute top-0 bottom-0 left-[76.5%] w-[23.5%] rounded-xl border border-dashed border-emerald-500/40 bg-emerald-500/5 flex items-end justify-center pb-1.5 text-[11px] font-mono font-bold text-emerald-600 dark:text-emerald-400">
                End
              </div>
            </div>

            {/* Subject Tile */}
            <div
              style={{ left: pos.ich, transition: 'left 0.52s cubic-bezier(0.22, 1.16, 0.36, 1)' }}
              className="absolute top-1.5 h-[68px] w-[23.5%] px-2 rounded-xl border-2 border-sky-500/60 bg-sky-50 dark:bg-sky-950/50 flex flex-col items-center justify-center shadow-sm"
            >
              <span className="text-sm font-extrabold text-slate-900 dark:text-white">
                {mode === 'normal' ? 'Ich' : mode === 'heute' ? 'ich Deutsch' : 'ich heute'}
              </span>
              <span className="text-[10px] font-mono font-semibold text-sky-600 dark:text-sky-400">Subject</span>
            </div>

            {/* V2 Verb Tile */}
            <div
              style={{ left: pos.muss, transition: 'left 0.52s cubic-bezier(0.22, 1.16, 0.36, 1)' }}
              className="absolute top-1.5 h-[68px] w-[23.5%] px-2 rounded-xl border-2 border-amber-500 bg-amber-50 dark:bg-amber-950/60 flex flex-col items-center justify-center shadow-md"
            >
              <span className="text-sm font-extrabold text-slate-900 dark:text-white">muss</span>
              <span className="text-[10px] font-mono font-bold text-amber-700 dark:text-amber-400">Conjugated Verb</span>
            </div>

            {/* Time / Midfield Tile */}
            <div
              style={{ left: pos.heute, transition: 'left 0.52s cubic-bezier(0.22, 1.16, 0.36, 1)' }}
              className="absolute top-1.5 h-[68px] w-[23.5%] px-2 rounded-xl border-2 border-indigo-400/60 bg-indigo-50 dark:bg-indigo-950/50 flex flex-col items-center justify-center shadow-sm"
            >
              <span className="text-sm font-extrabold text-slate-900 dark:text-white">
                {mode === 'normal' ? 'heute Deutsch' : mode === 'heute' ? 'Heute' : 'Deutsch lernen'}
              </span>
              <span className="text-[10px] font-mono font-semibold text-indigo-600 dark:text-indigo-400">Time / Object</span>
            </div>

            {/* End Verb Tile */}
            <div
              style={{
                left: pos.lernen,
                opacity: mode === 'weil' ? 0 : 1,
                transition: 'left 0.52s cubic-bezier(0.22, 1.16, 0.36, 1), opacity 0.25s ease',
              }}
              className="absolute top-1.5 h-[68px] w-[23.5%] px-2 rounded-xl border-2 border-emerald-500/60 bg-emerald-50 dark:bg-emerald-950/50 flex flex-col items-center justify-center shadow-sm pointer-events-none"
            >
              <span className="text-sm font-extrabold text-slate-900 dark:text-white">lernen.</span>
              <span className="text-[10px] font-mono font-semibold text-emerald-600 dark:text-emerald-400">End Verb</span>
            </div>

            {/* Weil Kicker Tile */}
            <div
              style={{
                left: pos.weil,
                opacity: mode === 'weil' ? 1 : 0,
                transition: 'left 0.52s cubic-bezier(0.22, 1.16, 0.36, 1), opacity 0.25s ease',
              }}
              className="absolute top-1.5 h-[68px] w-[23.5%] px-2 rounded-xl border-2 border-rose-500 bg-rose-50 dark:bg-rose-950/60 flex flex-col items-center justify-center shadow-md pointer-events-none"
            >
              <span className="text-sm font-extrabold text-slate-900 dark:text-white">…, weil</span>
              <span className="text-[10px] font-mono font-bold text-rose-600 dark:text-rose-400">Verb-Kicker</span>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
};
