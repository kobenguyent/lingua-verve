import React, { useState } from 'react';
import { Volume2 } from 'lucide-react';
import { soundEngine } from '../../utils/audio';

export const TwoWayDoorwayScene: React.FC = () => {
  const [mode, setMode] = useState<'motion' | 'static'>('motion');

  const speak = (sentence: string) => {
    soundEngine.playClickSound();
    soundEngine.speak(sentence, 'german', false);
  };

  return (
    <div className="space-y-3" aria-label="Interactive German Two-Way Prepositions Motion vs Static Scene">
      <div className="flex flex-wrap gap-2">
        <button
          type="button"
          onClick={() => {
            soundEngine.playClickSound();
            setMode('motion');
          }}
          className={`px-3 py-1.5 rounded-xl text-xs font-bold border transition-all ${
            mode === 'motion'
              ? 'bg-amber-600 text-white border-amber-600'
              : 'bg-white/80 dark:bg-slate-800 text-slate-600 dark:text-slate-300 border-slate-200 dark:border-slate-700'
          }`}
        >
          Wohin? (Motion) → Akkusativ
        </button>
        <button
          type="button"
          onClick={() => {
            soundEngine.playClickSound();
            setMode('static');
          }}
          className={`px-3 py-1.5 rounded-xl text-xs font-bold border transition-all ${
            mode === 'static'
              ? 'bg-teal-600 text-white border-teal-600'
              : 'bg-white/80 dark:bg-slate-800 text-slate-600 dark:text-slate-300 border-slate-200 dark:border-slate-700'
          }`}
        >
          Wo? (Static) → Dativ
        </button>
      </div>

      <div className="rounded-xl bg-white/80 dark:bg-slate-950/70 border border-slate-200 dark:border-slate-800 p-3">
        <svg viewBox="0 0 640 205" className="w-full h-44 sm:h-48" aria-hidden="true">
          <path d="M 30 160 L 590 160" stroke="currentColor" className="text-slate-300 dark:text-slate-700" strokeWidth="1.5" />
          <text x="108" y="26" textAnchor="middle" fontSize="11" fontWeight="700" fill="#64748b">
            OUTSIDE STREET
          </text>

          {/* Park Container */}
          <rect x="255" y="16" width="360" height="172" rx="20" fill="rgba(16, 185, 129, 0.10)" stroke="#10b981" strokeWidth="2.2" />
          <path d="M 260 160 Q 350 124 445 160 Z" fill="rgba(16, 185, 129, 0.12)" />
          <path d="M 410 160 Q 515 112 610 160 Z" fill="rgba(16, 185, 129, 0.16)" />

          {/* Park Archway Gate */}
          <rect x="247" y="62" width="16" height="98" rx="4" fill="rgba(16, 185, 129, 0.22)" stroke="#10b981" strokeWidth="2" />
          <path d="M 244 66 Q 255 46 266 66" fill="none" stroke="#10b981" strokeWidth="2.4" />
          <text x="435" y="38" textAnchor="middle" fontSize="12" fontWeight="800" fill="#059669">
            DER PARK (Boundary)
          </text>

          {/* Trees */}
          <rect x="556" y="112" width="8" height="48" rx="3" fill="#059669" />
          <circle cx="560" cy="94" r="22" fill="rgba(16, 185, 129, 0.35)" stroke="#10b981" strokeWidth="1.5" />
          <rect x="504" y="124" width="6" height="36" rx="3" fill="#059669" />
          <circle cx="507" cy="110" r="16" fill="rgba(20, 184, 166, 0.30)" stroke="#14b8a6" strokeWidth="1.5" />

          {/* Motion Vector */}
          <g style={{ opacity: mode === 'motion' ? 1 : 0, transition: 'opacity 0.35s ease' }}>
            <path d="M 142 112 L 336 112" stroke="#f59e0b" strokeWidth="5.5" strokeLinecap="round" strokeDasharray="10 7" />
            <polygon points="356,112 330,100 330,124" fill="#f59e0b" />
            <rect x="160" y="52" width="144" height="24" rx="12" fill="rgba(245, 158, 11, 0.18)" stroke="#f59e0b" strokeWidth="1.5" />
            <text x="232" y="68" textAnchor="middle" fontSize="11" fontWeight="800" fill="#d97706">
              CROSSES BORDER
            </text>
          </g>

          {/* Static Halo */}
          <g style={{ opacity: mode === 'static' ? 1 : 0, transition: 'opacity 0.35s ease' }}>
            <circle cx="388" cy="110" r="42" fill="rgba(20, 184, 166, 0.12)" stroke="#14b8a6" strokeWidth="2" strokeDasharray="5 4" />
            <rect x="328" y="164" width="120" height="20" rx="10" fill="rgba(20, 184, 166, 0.20)" stroke="#14b8a6" strokeWidth="1.4" />
            <text x="388" y="178" textAnchor="middle" fontSize="11" fontWeight="800" fill="#0d9488">
              STAYS INSIDE
            </text>
          </g>

          {/* Backpacker Character */}
          <g
            style={{
              transform: mode === 'motion' ? 'translateX(0px)' : 'translateX(280px)',
              transition: 'transform 0.55s cubic-bezier(0.22, 1.12, 0.36, 1)',
            }}
          >
            <ellipse cx="108" cy="158" rx="16" ry="4" fill="rgba(0,0,0,0.2)" />
            <path d="M 102 126 L 94 154 M 114 126 L 122 154" stroke="#0284c7" strokeWidth="5.5" strokeLinecap="round" />
            <rect x="96" y="94" width="24" height="34" rx="10" fill="#0ea5e9" />
            <rect x="89" y="99" width="8" height="20" rx="4" fill="#f59e0b" />
            <circle cx="108" cy="78" r="13" fill="#38bdf8" stroke="#0284c7" strokeWidth="2" />
            <circle cx="113" cy="76" r="2" fill="#0f172a" />
          </g>
        </svg>
      </div>

      <div className="flex flex-wrap items-center justify-between gap-2 px-3.5 py-2.5 rounded-xl border border-slate-200 dark:border-slate-700 bg-slate-50 dark:bg-slate-900/70">
        <div className="text-sm font-mono font-bold text-slate-900 dark:text-white">
          {mode === 'motion' ? (
            <>
              Ich gehe in <span className="px-1.5 py-0.5 rounded bg-amber-500/20 text-amber-700 dark:text-amber-300">den</span> Park.
            </>
          ) : (
            <>
              Ich bin <span className="px-1.5 py-0.5 rounded bg-teal-500/20 text-teal-700 dark:text-teal-300">im (in dem)</span> Park.
            </>
          )}
        </div>
        <button
          type="button"
          onClick={() => speak(mode === 'motion' ? 'Ich gehe in den Park.' : 'Ich bin im Park.')}
          className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg bg-sky-600 text-white text-xs font-bold hover:bg-sky-500"
        >
          <Volume2 className="w-3.5 h-3.5" />
          <span>Listen</span>
        </button>
      </div>
    </div>
  );
};

export const EnglishAtOnIn3DScene: React.FC = () => (
  <div className="grid grid-cols-1 sm:grid-cols-3 gap-2.5" aria-label="3D spatial schemas for AT, ON, and IN">
    <div className="rounded-xl bg-white/80 dark:bg-slate-950/60 border border-teal-500/30 p-3 text-center space-y-1.5">
      <svg viewBox="0 0 130 92" className="w-28 h-20 mx-auto" aria-hidden="true">
        <circle cx="65" cy="46" r="30" fill="rgba(20, 184, 166, 0.08)" stroke="#14b8a6" strokeWidth="1.6" strokeDasharray="5 4" />
        <line x1="25" y1="46" x2="105" y2="46" stroke="#14b8a6" strokeWidth="1.4" opacity="0.45" />
        <line x1="65" y1="10" x2="65" y2="82" stroke="#14b8a6" strokeWidth="1.4" opacity="0.45" />
        <circle cx="65" cy="46" r="8.5" fill="#14b8a6" />
        <circle cx="65" cy="46" r="3" fill="#ffffff" />
      </svg>
      <div className="text-xs font-extrabold text-teal-600 dark:text-teal-400">AT · Exact Pinpoint</div>
      <div className="text-[11px] font-mono text-slate-600 dark:text-slate-400">at 5 PM · at the station</div>
    </div>

    <div className="rounded-xl bg-white/80 dark:bg-slate-950/60 border border-sky-500/30 p-3 text-center space-y-1.5">
      <svg viewBox="0 0 130 92" className="w-28 h-20 mx-auto" aria-hidden="true">
        <polygon points="18,56 65,36 112,56 65,76" fill="rgba(14, 165, 233, 0.20)" stroke="#0ea5e9" strokeWidth="2" />
        <polygon points="18,56 65,76 65,83 18,63" fill="rgba(14, 165, 233, 0.32)" />
        <polygon points="112,56 65,76 65,83 112,63" fill="rgba(2, 132, 199, 0.42)" />
        <ellipse cx="65" cy="55" rx="11" ry="4" fill="rgba(0,0,0,0.28)" />
        <circle cx="65" cy="39" r="12" fill="#0ea5e9" />
      </svg>
      <div className="text-xs font-extrabold text-sky-600 dark:text-sky-400">ON · Contact Surface</div>
      <div className="text-[11px] font-mono text-slate-600 dark:text-slate-400">on the table · on Monday</div>
    </div>

    <div className="rounded-xl bg-white/80 dark:bg-slate-950/60 border border-indigo-500/30 p-3 text-center space-y-1.5">
      <svg viewBox="0 0 130 92" className="w-28 h-20 mx-auto" aria-hidden="true">
        <polygon points="35,26 65,12 95,26 95,64 65,78 35,64" fill="rgba(99, 102, 241, 0.14)" stroke="#6366f1" strokeWidth="2" />
        <circle cx="65" cy="48" r="11" fill="#f59e0b" />
        <polyline points="35,26 65,40 95,26" fill="none" stroke="#6366f1" strokeWidth="2" />
        <line x1="65" y1="40" x2="65" y2="78" stroke="#6366f1" strokeWidth="2" />
      </svg>
      <div className="text-xs font-extrabold text-indigo-600 dark:text-indigo-400">IN · Enclosed Volume</div>
      <div className="text-[11px] font-mono text-slate-600 dark:text-slate-400">in the box · in Berlin</div>
    </div>
  </div>
);

export const JapaneseTwoPersonScene: React.FC<{ variant: 'kosoado' | 'giving' }> = ({ variant }) => (
  <div className="rounded-xl bg-white/80 dark:bg-slate-950/60 border border-slate-200 dark:border-slate-800 p-3">
    <svg viewBox="0 0 560 150" className="w-full h-36" aria-hidden="true">
      {/* Speaker (You) */}
      <circle cx="110" cy="78" r="46" fill="rgba(16, 185, 129, 0.12)" stroke="#10b981" strokeWidth="1.8" strokeDasharray="5 4" />
      <circle cx="110" cy="64" r="14" fill="#10b981" />
      <text x="110" y="96" textAnchor="middle" fontSize="11.5" fontWeight="800" fill="#059669">
        {variant === 'kosoado' ? 'YOU · こ (Here)' : 'ME / IN-GROUP'}
      </text>

      {/* Listener (Other) */}
      <circle cx="320" cy="78" r="46" fill="rgba(14, 165, 233, 0.12)" stroke="#0ea5e9" strokeWidth="1.8" strokeDasharray="5 4" />
      <circle cx="320" cy="64" r="14" fill="#0ea5e9" />
      <text x="320" y="96" textAnchor="middle" fontSize="11.5" fontWeight="800" fill="#0284c7">
        {variant === 'kosoado' ? 'LISTENER · そ (There)' : 'OTHER PERSON'}
      </text>

      {variant === 'kosoado' ? (
        <>
          <circle cx="485" cy="78" r="34" fill="rgba(245, 158, 11, 0.14)" stroke="#f59e0b" strokeWidth="1.8" />
          <text x="485" y="75" textAnchor="middle" fontSize="13" fontWeight="800" fill="#d97706">あ</text>
          <text x="485" y="92" textAnchor="middle" fontSize="10.5" fontWeight="700" fill="#d97706">Over There</text>
        </>
      ) : (
        <>
          {/* Outward arrow: あげる */}
          <path d="M 156 52 Q 215 20 274 52" fill="none" stroke="#0ea5e9" strokeWidth="2.8" />
          <polygon points="278,54 266,44 268,57" fill="#0ea5e9" />
          <text x="215" y="24" textAnchor="middle" fontSize="11.5" fontWeight="800" fill="#0284c7">あげる (Give Out →)</text>

          {/* Inward arrow: くれる */}
          <path d="M 274 104 Q 215 136 156 104" fill="none" stroke="#10b981" strokeWidth="2.8" />
          <polygon points="152,102 164,112 162,99" fill="#10b981" />
          <text x="215" y="142" textAnchor="middle" fontSize="11.5" fontWeight="800" fill="#059669">← くれる (Give to Me)</text>
        </>
      )}
    </svg>
  </div>
);
