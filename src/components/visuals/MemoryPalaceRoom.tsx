import React, { useState } from 'react';
import { Volume2, Compass, ArrowRight, ArrowLeft, CheckCircle2 } from 'lucide-react';
import {
  GenderAnchor,
  MemoryPalaceDeck,
  genderAnchorLabel,
} from '../../utils/memoryPalace';
import { soundEngine } from '../../utils/audio';

type PalaceMode = 'explore' | 'forward' | 'backward';

function genderStroke(g: GenderAnchor): string {
  if (g === 'masculine') return '#0ea5e9';
  if (g === 'feminine') return '#f43f5e';
  if (g === 'neuter') return '#10b981';
  return '#94a3b8';
}

export const MemoryPalaceRoom: React.FC<{ deck: MemoryPalaceDeck }> = ({ deck }) => {
  const [mode, setMode] = useState<PalaceMode>('explore');
  const [activeIdx, setActiveIdx] = useState<number>(0);
  const [revealed, setRevealed] = useState<boolean>(true);
  const [strengths, setStrengths] = useState<Record<number, number>>({});

  if (deck.stations.length === 0) return null;

  const safeIdx = Math.min(activeIdx, deck.stations.length - 1);
  const active = deck.stations[safeIdx];
  const lockedCount = deck.stations.filter((st) => (strengths[st.index] ?? 0) >= 2).length;

  const switchMode = (next: PalaceMode) => {
    soundEngine.playClickSound();
    setMode(next);
    if (next === 'explore') {
      setRevealed(true);
    } else if (next === 'forward') {
      setActiveIdx(0);
      setRevealed(false);
    } else {
      setActiveIdx(deck.stations.length - 1);
      setRevealed(false);
    }
  };

  const grade = (score: number) => {
    soundEngine.playClickSound();
    setStrengths((prev) => ({ ...prev, [active.index]: score }));
    if (mode === 'forward' && safeIdx < deck.stations.length - 1) {
      setActiveIdx(safeIdx + 1);
      setRevealed(false);
    } else if (mode === 'backward' && safeIdx > 0) {
      setActiveIdx(safeIdx - 1);
      setRevealed(false);
    }
  };

  const pathPoints = deck.stations.map((s, i) => `${i === 0 ? 'M' : 'L'} ${s.x} ${s.y}`).join(' ');

  return (
    <div className="rounded-2xl border border-slate-200 dark:border-slate-700/80 bg-slate-50/80 dark:bg-slate-900/75 p-4 space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div>
          <div className="text-[10px] font-mono font-bold uppercase tracking-wider text-sky-600 dark:text-sky-400 flex items-center gap-1">
            <Compass className="w-3.5 h-3.5" />
            <span>Memory Palace · Magnetic Memory Method</span>
          </div>
          <h4 className="text-sm font-bold text-slate-900 dark:text-white">{deck.title}</h4>
        </div>

        <div className="flex flex-wrap gap-1.5">
          {(
            [
              ['explore', 'Explore'],
              ['forward', 'Walk 1→6'],
              ['backward', 'Walk 6→1'],
            ] as const
          ).map(([key, label]) => (
            <button
              key={key}
              type="button"
              onClick={() => switchMode(key)}
              className={`inline-flex items-center gap-1 px-2.5 py-1 rounded-xl text-xs font-bold border transition-colors ${
                mode === key
                  ? 'bg-sky-600 text-white border-sky-600'
                  : 'bg-white dark:bg-slate-800 text-slate-600 dark:text-slate-300 border-slate-200 dark:border-slate-700'
              }`}
            >
              {key === 'forward' && <ArrowRight className="w-3 h-3" />}
              {key === 'backward' && <ArrowLeft className="w-3 h-3" />}
              <span>{label}</span>
            </button>
          ))}
        </div>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-[1.15fr_1fr] gap-4 items-start">
        {/* Architectural Room Floorplan SVG */}
        <div className="rounded-xl bg-white/90 dark:bg-slate-950/70 border border-slate-200 dark:border-slate-800 p-3">
          <svg viewBox="0 0 480 315" className="w-full h-auto" aria-label="Memory Palace Floorplan">
            <rect x="20" y="18" width="440" height="278" rx="18" fill="rgba(148, 163, 184, 0.05)" stroke="currentColor" className="text-slate-300 dark:text-slate-700" strokeWidth="2.5" />
            {/* Architectural Furniture Silhouettes */}
            <path d="M 20 218 A 34 34 0 0 1 54 252" fill="none" stroke="#10b981" strokeWidth="1.6" strokeDasharray="3 3" opacity="0.7" />
            <rect x="17" y="218" width="6" height="36" fill="#10b981" rx="2" />
            <rect x="174" y="22" width="132" height="26" rx="6" fill="rgba(148, 163, 184, 0.14)" stroke="currentColor" className="text-slate-300 dark:text-slate-700" strokeWidth="1.2" />
            <rect x="366" y="15" width="68" height="7" rx="3" fill="#38bdf8" opacity="0.85" />
            <rect x="184" y="270" width="112" height="20" rx="5" fill="rgba(148, 163, 184, 0.14)" stroke="currentColor" className="text-slate-300 dark:text-slate-700" strokeWidth="1.2" />
            <rect x="190" y="132" width="100" height="54" rx="10" fill="rgba(148, 163, 184, 0.14)" stroke="currentColor" className="text-slate-300 dark:text-slate-700" strokeWidth="1.4" />

            {/* Clockwise Non-Crossing Path */}
            <path d={pathPoints} fill="none" stroke="#0ea5e9" strokeWidth="2.4" strokeDasharray="7 5" opacity="0.6" />

            {/* Moving Active Beacon */}
            <circle
              cx={active.x}
              cy={active.y}
              r="27"
              fill="rgba(14, 165, 233, 0.18)"
              stroke="#0ea5e9"
              strokeWidth="2"
              style={{ transition: 'cx 0.45s ease, cy 0.45s ease' }}
            />

            {/* Station Pins */}
            {deck.stations.map((st, idx) => {
              const stroke = genderStroke(st.genderAnchor);
              const isSel = idx === safeIdx;
              const locked = (strengths[st.index] ?? 0) >= 2;
              return (
                <g
                  key={st.index}
                  onClick={() => {
                    soundEngine.playClickSound();
                    setActiveIdx(idx);
                    setRevealed(mode === 'explore');
                  }}
                  className="cursor-pointer"
                >
                  <circle
                    cx={st.x}
                    cy={st.y}
                    r="18"
                    fill={locked ? '#10b981' : '#ffffff'}
                    className={locked ? '' : 'dark:fill-slate-900'}
                    stroke={stroke}
                    strokeWidth={isSel ? 3.5 : 2}
                  />
                  <text x={st.x} y={st.y + 5} textAnchor="middle" fontSize="14">
                    {locked ? '✓' : st.icon}
                  </text>
                  <circle cx={st.x + 14} cy={st.y - 13} r="7.5" fill={stroke} />
                  <text x={st.x + 14} y={st.y - 9.5} textAnchor="middle" fontSize="9.5" fontWeight="800" fill="#ffffff">
                    {st.index}
                  </text>
                  <text x={st.x} y={st.labelY} textAnchor="middle" fontSize="11" fontWeight="700" fill="currentColor" className="text-slate-600 dark:text-slate-300">
                    {st.defaultLocus.split('. ')[1]}
                  </text>
                </g>
              );
            })}
          </svg>
          <div className="flex items-center justify-between text-[11px] text-slate-500 dark:text-slate-400 px-1 pt-1">
            <span>Blue = Masc · Rose = Fem · Emerald = Neut</span>
            <span className="font-mono font-bold">
              {lockedCount}/{deck.stations.length} Locked
            </span>
          </div>
        </div>

        {/* Station Mnemonic Card */}
        <div className="rounded-xl bg-white dark:bg-slate-950/70 border border-slate-200 dark:border-slate-800 p-4 space-y-3">
          <div className="flex items-center justify-between gap-2">
            <span className="text-xs font-mono font-bold uppercase text-sky-600 dark:text-sky-400">
              {active.icon} Station {active.defaultLocus}
            </span>
            <span className="text-[11px] font-mono font-bold px-2 py-0.5 rounded-full bg-slate-100 dark:bg-slate-800 text-slate-700 dark:text-slate-200">
              {genderAnchorLabel(active.genderAnchor, deck.languageId)}
            </span>
          </div>

          <div className="p-3 rounded-xl bg-amber-50 dark:bg-amber-950/35 border border-amber-200 dark:border-amber-800/50 space-y-1">
            <div className="text-[11px] font-mono font-bold text-amber-700 dark:text-amber-400">
              VIVID MEMORY SCENE · Keyword: {active.acousticKeyword}
            </div>
            <p className="text-xs text-slate-700 dark:text-slate-200 leading-relaxed">
              {active.mnemonicScene}
            </p>
          </div>

          {revealed ? (
            <div className="p-3 rounded-xl bg-slate-50 dark:bg-slate-900 border border-slate-200 dark:border-slate-800 space-y-2.5">
              <div className="flex items-center justify-between gap-2">
                <div>
                  <div className="text-base font-mono font-extrabold text-slate-900 dark:text-white">
                    {active.term}
                  </div>
                  <div className="text-xs font-bold text-emerald-600 dark:text-emerald-400 flex items-center gap-1">
                    <CheckCircle2 className="w-3.5 h-3.5" />
                    <span>{active.translation}</span>
                    {active.trapNote && (
                      <span className="text-rose-500 font-normal ml-1">({active.trapNote})</span>
                    )}
                  </div>
                </div>
                <button
                  type="button"
                  onClick={() => {
                    soundEngine.playClickSound();
                    soundEngine.speak(active.term, deck.languageId, false);
                  }}
                  className="inline-flex items-center gap-1 px-2.5 py-1.5 rounded-lg bg-sky-600 text-white text-xs font-bold hover:bg-sky-500"
                >
                  <Volume2 className="w-3.5 h-3.5" />
                  <span>Hear</span>
                </button>
              </div>

              {mode !== 'explore' && (
                <div className="flex gap-2 pt-2 border-t border-slate-200 dark:border-slate-800">
                  <button
                    type="button"
                    onClick={() => grade(1)}
                    className="flex-1 py-1.5 rounded-lg text-xs font-bold bg-rose-500/15 text-rose-600 dark:text-rose-400 border border-rose-500/30"
                  >
                    Forgot
                  </button>
                  <button
                    type="button"
                    onClick={() => grade(2)}
                    className="flex-1 py-1.5 rounded-lg text-xs font-bold bg-emerald-500/15 text-emerald-700 dark:text-emerald-300 border border-emerald-500/30"
                  >
                    Locked In ✓
                  </button>
                </div>
              )}
            </div>
          ) : (
            <button
              type="button"
              onClick={() => {
                soundEngine.playClickSound();
                setRevealed(true);
              }}
              className="w-full py-2.5 rounded-xl text-xs font-bold bg-sky-600 text-white hover:bg-sky-500 transition-colors"
            >
              Recall Aloud, then Tap to Reveal Target Word
            </button>
          )}
        </div>
      </div>
    </div>
  );
};
