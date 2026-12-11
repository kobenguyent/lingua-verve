import React, { useState } from 'react';
import { Volume2 } from 'lucide-react';
import { soundEngine } from '../../utils/audio';

interface TenseFilmstripProps {
  languageId?: string;
}

export const TenseFilmstrip: React.FC<TenseFilmstripProps> = ({ languageId = 'french' }) => {
  const [focus, setFocus] = useState<'both' | 'wave' | 'flash'>('both');

  const isFrench = languageId === 'french';
  const waveBadge = isFrench ? 'Ongoing Scene (Imparfait)' : 'Ongoing Wave (Past Continuous)';
  const flashBadge = isFrench ? 'Sudden Event (Passé Composé)' : 'Interruption (Past Simple)';
  const waveClause = isFrench ? 'Il pleuvait' : 'I was cooking dinner';
  const connector = isFrench ? 'quand' : 'when';
  const flashClause = isFrench ? 'je suis sorti.' : 'the phone rang.';
  const fullSentence = `${waveClause} ${connector} ${flashClause}`;

  const speak = (text: string) => {
    soundEngine.playClickSound();
    soundEngine.speak(text, isFrench ? 'french' : 'english', false);
  };

  return (
    <div className="space-y-3" aria-label="Illustrated Tense Filmstrip">
      <div className="rounded-xl bg-white/80 dark:bg-slate-950/70 border border-slate-200 dark:border-slate-800 p-3">
        <svg viewBox="0 0 640 190" className="w-full h-44" aria-hidden="true">
          {/* Non-overlapping Top Badges */}
          <g onClick={() => { setFocus('wave'); speak(waveClause); }} className="cursor-pointer">
            <rect x="24" y="8" width="232" height="28" rx="14" fill="rgba(14, 165, 233, 0.15)" stroke="#0ea5e9" strokeWidth="1.5" />
            <text x="140" y="26" textAnchor="middle" fontSize="11.5" fontWeight="800" fill="#0284c7">
              {waveBadge}
            </text>
          </g>
          <g onClick={() => { setFocus('flash'); speak(flashClause); }} className="cursor-pointer">
            <rect x="306" y="8" width="238" height="28" rx="14" fill="rgba(245, 158, 11, 0.15)" stroke="#f59e0b" strokeWidth="1.5" />
            <text x="425" y="26" textAnchor="middle" fontSize="11.5" fontWeight="800" fill="#d97706">
              {flashBadge}
            </text>
          </g>

          {/* Axis & NOW Marker */}
          <line x1="24" y1="150" x2="616" y2="150" stroke="currentColor" className="text-slate-300 dark:text-slate-700" strokeWidth="2" />
          <line x1="566" y1="46" x2="566" y2="160" stroke="#64748b" strokeDasharray="4 4" strokeWidth="1.5" />
          <text x="566" y="40" textAnchor="middle" fontSize="11" fontWeight="800" fill="#64748b">NOW</text>
          <text x="30" y="174" fontSize="11" fontWeight="700" fill="#64748b">PAST</text>
          <text x="612" y="174" textAnchor="end" fontSize="11" fontWeight="700" fill="#64748b">FUTURE</text>

          {/* Continuous Wave */}
          <g
            onClick={() => { setFocus('wave'); speak(waveClause); }}
            className="cursor-pointer"
            style={{ opacity: focus === 'flash' ? 0.38 : 1, transition: 'opacity 0.25s ease' }}
          >
            <path d="M 48 108 Q 86 82 124 108 T 200 108 T 276 108 T 352 108 T 428 108" fill="none" stroke="rgba(14, 165, 233, 0.22)" strokeWidth="12" strokeLinecap="round" />
            <path d="M 48 108 Q 86 82 124 108 T 200 108 T 276 108 T 352 108 T 428 108" fill="none" stroke="#0ea5e9" strokeWidth="4.5" strokeLinecap="round" strokeDasharray="14 7" />
          </g>

          {/* Lightning Flash Interruption */}
          <g
            onClick={() => { setFocus('flash'); speak(flashClause); }}
            className="cursor-pointer"
            style={{ opacity: focus === 'wave' ? 0.38 : 1, transition: 'opacity 0.25s ease' }}
          >
            <circle cx="286" cy="108" r="22" fill="rgba(245, 158, 11, 0.16)" stroke="#f59e0b" strokeWidth="1.8" />
            <polygon points="288,50 271,98 288,98 274,144 312,88 292,88 304,50" fill="#f59e0b" stroke="#b45309" strokeWidth="1.2" />
          </g>
        </svg>
      </div>

      <div className="flex flex-wrap items-center justify-between gap-2 px-3.5 py-2.5 rounded-xl bg-slate-50 dark:bg-slate-900/70 border border-slate-200 dark:border-slate-700">
        <div className="flex flex-wrap items-center gap-1.5 text-sm font-mono font-bold">
          <button
            type="button"
            onClick={() => { setFocus('wave'); speak(waveClause); }}
            className={`px-2.5 py-1 rounded-lg border transition-all ${
              focus === 'flash'
                ? 'opacity-50 border-sky-500/30 text-sky-600 dark:text-sky-400'
                : 'bg-sky-500/15 border-sky-500/50 text-sky-700 dark:text-sky-300'
            }`}
          >
            {waveClause}
          </button>
          <span className="text-xs text-slate-500">{connector}</span>
          <button
            type="button"
            onClick={() => { setFocus('flash'); speak(flashClause); }}
            className={`px-2.5 py-1 rounded-lg border transition-all ${
              focus === 'wave'
                ? 'opacity-50 border-amber-500/30 text-amber-600 dark:text-amber-400'
                : 'bg-amber-500/15 border-amber-500/50 text-amber-700 dark:text-amber-300'
            }`}
          >
            {flashClause}
          </button>
        </div>

        <button
          type="button"
          onClick={() => { setFocus('both'); speak(fullSentence); }}
          className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg bg-sky-600 text-white text-xs font-bold hover:bg-sky-500"
        >
          <Volume2 className="w-3.5 h-3.5" />
          <span>Listen</span>
        </button>
      </div>
    </div>
  );
};
