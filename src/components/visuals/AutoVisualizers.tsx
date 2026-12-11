import React from 'react';
import { ArrowRight, Layers, ShieldAlert, CheckCircle2, Sparkles } from 'lucide-react';
import { VisualTone } from '../../types';
import { parseFormulaBranches, computeWordDiff } from '../../utils/visualizers';

const TONE_CLASSES: Record<
  VisualTone,
  { bg: string; border: string; text: string; badge: string }
> = {
  sky: {
    bg: 'bg-sky-50 dark:bg-sky-950/40',
    border: 'border-sky-300/70 dark:border-sky-700/60',
    text: 'text-sky-900 dark:text-sky-100',
    badge: 'text-sky-600 dark:text-sky-400',
  },
  emerald: {
    bg: 'bg-emerald-50 dark:bg-emerald-950/40',
    border: 'border-emerald-300/70 dark:border-emerald-700/60',
    text: 'text-emerald-900 dark:text-emerald-100',
    badge: 'text-emerald-600 dark:text-emerald-400',
  },
  amber: {
    bg: 'bg-amber-50 dark:bg-amber-950/40',
    border: 'border-amber-300/70 dark:border-amber-700/60',
    text: 'text-amber-900 dark:text-amber-100',
    badge: 'text-amber-700 dark:text-amber-400',
  },
  rose: {
    bg: 'bg-rose-50 dark:bg-rose-950/40',
    border: 'border-rose-300/70 dark:border-rose-700/60',
    text: 'text-rose-900 dark:text-rose-100',
    badge: 'text-rose-600 dark:text-rose-400',
  },
  indigo: {
    bg: 'bg-indigo-50 dark:bg-indigo-950/40',
    border: 'border-indigo-300/70 dark:border-indigo-700/60',
    text: 'text-indigo-900 dark:text-indigo-100',
    badge: 'text-indigo-600 dark:text-indigo-400',
  },
  teal: {
    bg: 'bg-teal-50 dark:bg-teal-950/40',
    border: 'border-teal-300/70 dark:border-teal-700/60',
    text: 'text-teal-900 dark:text-teal-100',
    badge: 'text-teal-600 dark:text-teal-400',
  },
  neutral: {
    bg: 'bg-slate-100 dark:bg-slate-800/70',
    border: 'border-slate-300/70 dark:border-slate-700',
    text: 'text-slate-800 dark:text-slate-100',
    badge: 'text-slate-500 dark:text-slate-400',
  },
};

export const FormulaRail: React.FC<{ formula: string; label?: string }> = ({
  formula,
  label = 'Visual Pattern Blueprint',
}) => {
  const branches = parseFormulaBranches(formula);
  if (branches.length === 0) return null;

  return (
    <div
      className="rounded-xl bg-slate-50/90 dark:bg-slate-900/70 border border-slate-200 dark:border-slate-700/80 p-3.5 space-y-2.5"
      aria-label={`Formula visual: ${formula}`}
    >
      <div className="flex items-center gap-1.5 text-[11px] font-bold uppercase tracking-wider text-slate-500 dark:text-slate-400">
        <Layers className="w-3.5 h-3.5 text-sky-500" />
        <span>{label}</span>
      </div>

      <div className="space-y-2">
        {branches.map((branch, bIdx) => (
          <div key={bIdx} className="flex flex-wrap items-center gap-1.5">
            {branches.length > 1 && bIdx > 0 && (
              <span className="text-[10px] font-bold uppercase tracking-wider px-1.5 py-0.5 rounded bg-slate-200 dark:bg-slate-800 text-slate-500 dark:text-slate-400 mr-0.5">
                OR
              </span>
            )}
            {branch.tokens.map((tok, tIdx) => {
              const style = TONE_CLASSES[tok.tone];
              return (
                <React.Fragment key={`${bIdx}-${tIdx}`}>
                  <div
                    className={`inline-flex flex-col px-2.5 py-1.5 rounded-lg border ${style.bg} ${style.border}`}
                  >
                    <span className={`text-[9px] font-bold uppercase tracking-wider leading-none mb-0.5 ${style.badge}`}>
                      {tok.role}
                    </span>
                    <span className={`text-xs font-mono font-semibold leading-snug ${style.text}`}>
                      {tok.text}
                    </span>
                  </div>
                  {tok.connector && (
                    <span className="text-slate-400 dark:text-slate-500 font-bold text-xs px-0.5 select-none">
                      {tok.connector === '→' ? <ArrowRight className="w-3.5 h-3.5" /> : '+'}
                    </span>
                  )}
                </React.Fragment>
              );
            })}
          </div>
        ))}
      </div>
    </div>
  );
};

export const CorrectionDiff: React.FC<{
  original: string;
  corrected: string;
  compact?: boolean;
}> = ({ original, corrected, compact = false }) => {
  const segments = computeWordDiff(original, corrected);
  if (segments.length === 0) return null;

  return (
    <div
      className={`rounded-xl border border-slate-200 dark:border-slate-700/80 bg-white/70 dark:bg-slate-900/60 ${
        compact ? 'px-2.5 py-2' : 'p-3'
      }`}
      aria-label={`Correction from ${original} to ${corrected}`}
    >
      <div className="flex flex-wrap items-center gap-1 text-xs leading-relaxed">
        {segments.map((seg, idx) => {
          if (seg.kind === 'removed') {
            return (
              <span
                key={idx}
                className="inline-flex items-center px-1.5 py-0.5 rounded-md bg-rose-100 dark:bg-rose-950/60 text-rose-700 dark:text-rose-300 line-through decoration-rose-500/80 font-medium"
              >
                {seg.text}
              </span>
            );
          }
          if (seg.kind === 'added') {
            return (
              <span
                key={idx}
                className="inline-flex items-center px-1.5 py-0.5 rounded-md bg-emerald-100 dark:bg-emerald-950/60 text-emerald-800 dark:text-emerald-200 border border-emerald-300/60 dark:border-emerald-700/60 font-semibold"
              >
                {seg.text}
              </span>
            );
          }
          return (
            <span key={idx} className="text-slate-700 dark:text-slate-300">
              {seg.text}
            </span>
          );
        })}
      </div>
    </div>
  );
};

export const FalseFriendBridge: React.FC<{
  word?: string;
  confusedWith: string;
  actualMeaning: string;
  memoryHack?: string;
}> = ({ word, confusedWith, actualMeaning, memoryHack }) => {
  return (
    <div className="rounded-xl border border-slate-200 dark:border-slate-700/80 bg-slate-50/80 dark:bg-slate-900/60 p-3.5 space-y-2.5">
      <div className="grid grid-cols-1 sm:grid-cols-[1fr_auto_1fr] items-center gap-2">
        <div className="rounded-lg p-2.5 bg-rose-50 dark:bg-rose-950/40 border border-rose-200 dark:border-rose-800/60">
          <div className="flex items-center gap-1 text-[10px] font-bold uppercase tracking-wider text-rose-600 dark:text-rose-400">
            <ShieldAlert className="w-3 h-3" />
            <span>Looks Like (Trap)</span>
          </div>
          <div className="text-sm font-bold text-rose-800 dark:text-rose-200 line-through decoration-rose-500/70 mt-0.5">
            {confusedWith}
          </div>
        </div>

        <div className="flex flex-col items-center justify-center px-1 text-slate-400">
          {word && (
            <span className="text-xs font-mono font-bold text-slate-700 dark:text-slate-200 px-2 py-0.5 rounded-full bg-slate-200/80 dark:bg-slate-800">
              {word}
            </span>
          )}
          <span className="text-xs font-bold text-slate-400 mt-0.5">≠ →</span>
        </div>

        <div className="rounded-lg p-2.5 bg-emerald-50 dark:bg-emerald-950/40 border border-emerald-200 dark:border-emerald-800/60">
          <div className="flex items-center gap-1 text-[10px] font-bold uppercase tracking-wider text-emerald-600 dark:text-emerald-400">
            <CheckCircle2 className="w-3 h-3" />
            <span>Actually Means</span>
          </div>
          <div className="text-sm font-bold text-emerald-800 dark:text-emerald-200 mt-0.5">
            {actualMeaning}
          </div>
        </div>
      </div>

      {memoryHack && (
        <div className="flex items-start gap-1.5 text-xs text-amber-800 dark:text-amber-200 bg-amber-50/90 dark:bg-amber-950/40 border border-amber-200/70 dark:border-amber-800/50 rounded-lg px-2.5 py-1.5">
          <Sparkles className="w-3.5 h-3.5 text-amber-500 shrink-0 mt-0.5" />
          <span>{memoryHack}</span>
        </div>
      )}
    </div>
  );
};
