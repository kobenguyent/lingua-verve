import React, { useState } from 'react';
import {
  Clock,
  GitBranch,
  Layers,
  MapPin,
  Mic,
  Puzzle,
  SlidersHorizontal,
  Table2,
  Volume2,
} from 'lucide-react';
import { ExplanationVisual, VisualTone } from '../../types';
import { soundEngine } from '../../utils/audio';
import { InteractiveSyntaxMachine } from './InteractiveSyntaxMachine';
import { TwoWayDoorwayScene, EnglishAtOnIn3DScene, JapaneseTwoPersonScene } from './SpatialScenes';
import { VocalTractScene } from './VocalTractScene';
import { TenseFilmstrip } from './TenseFilmstrip';

const TONE_MAP: Record<
  VisualTone,
  {
    bg: string;
    border: string;
    text: string;
    pill: string;
    stroke: string;
    fill: string;
  }
> = {
  sky: {
    bg: 'bg-sky-50/90 dark:bg-sky-950/35',
    border: 'border-sky-300/70 dark:border-sky-700/60',
    text: 'text-sky-800 dark:text-sky-200',
    pill: 'bg-sky-500/15 text-sky-700 dark:text-sky-300',
    stroke: '#0284c7',
    fill: 'rgba(14, 165, 233, 0.16)',
  },
  emerald: {
    bg: 'bg-emerald-50/90 dark:bg-emerald-950/35',
    border: 'border-emerald-300/70 dark:border-emerald-700/60',
    text: 'text-emerald-800 dark:text-emerald-200',
    pill: 'bg-emerald-500/15 text-emerald-700 dark:text-emerald-300',
    stroke: '#10b981',
    fill: 'rgba(16, 185, 129, 0.16)',
  },
  amber: {
    bg: 'bg-amber-50/90 dark:bg-amber-950/35',
    border: 'border-amber-300/70 dark:border-amber-700/60',
    text: 'text-amber-800 dark:text-amber-200',
    pill: 'bg-amber-500/15 text-amber-700 dark:text-amber-300',
    stroke: '#d97706',
    fill: 'rgba(245, 158, 11, 0.18)',
  },
  rose: {
    bg: 'bg-rose-50/90 dark:bg-rose-950/35',
    border: 'border-rose-300/70 dark:border-rose-700/60',
    text: 'text-rose-800 dark:text-rose-200',
    pill: 'bg-rose-500/15 text-rose-700 dark:text-rose-300',
    stroke: '#e11d48',
    fill: 'rgba(244, 63, 94, 0.16)',
  },
  indigo: {
    bg: 'bg-indigo-50/90 dark:bg-indigo-950/35',
    border: 'border-indigo-300/70 dark:border-indigo-700/60',
    text: 'text-indigo-800 dark:text-indigo-200',
    pill: 'bg-indigo-500/15 text-indigo-700 dark:text-indigo-300',
    stroke: '#4f46e5',
    fill: 'rgba(99, 102, 241, 0.16)',
  },
  teal: {
    bg: 'bg-teal-50/90 dark:bg-teal-950/35',
    border: 'border-teal-300/70 dark:border-teal-700/60',
    text: 'text-teal-800 dark:text-teal-200',
    pill: 'bg-teal-500/15 text-teal-700 dark:text-teal-300',
    stroke: '#0d9488',
    fill: 'rgba(20, 184, 166, 0.16)',
  },
  neutral: {
    bg: 'bg-slate-50 dark:bg-slate-800/60',
    border: 'border-slate-300/70 dark:border-slate-700',
    text: 'text-slate-800 dark:text-slate-200',
    pill: 'bg-slate-500/15 text-slate-700 dark:text-slate-300',
    stroke: '#64748b',
    fill: 'rgba(100, 116, 139, 0.14)',
  },
};

function toneOf(tone?: VisualTone) {
  return TONE_MAP[tone ?? 'sky'];
}

interface ExplanationVisualRendererProps {
  visual: ExplanationVisual;
  languageId?: string;
}

export const ExplanationVisualRenderer: React.FC<ExplanationVisualRendererProps> = ({
  visual,
  languageId = 'english',
}) => {
  const [selectedIdx, setSelectedIdx] = useState(0);

  const speak = (phrase?: string) => {
    if (!phrase) return;
    soundEngine.playClickSound();
    soundEngine.speak(phrase, languageId, false);
  };

  const kindMeta = {
    'tense-timeline': { label: 'Time & Aspect Map', icon: Clock },
    'sentence-bracket': { label: 'Sentence Architecture', icon: Layers },
    'decision-flow': { label: 'Decision Map', icon: GitBranch },
    'spatial-map': { label: 'Spatial Mental Model', icon: MapPin },
    'phonetic-articulatory': { label: 'Sound & Articulation', icon: Mic },
    'register-ladder': { label: 'Formality Ladder', icon: SlidersHorizontal },
    'contrast-matrix': { label: 'Visual Contrast', icon: Table2 },
    'word-anatomy': { label: 'Word Anatomy', icon: Puzzle },
  }[visual.kind];

  const HeaderIcon = kindMeta.icon;

  return (
    <section
      className="my-3 rounded-2xl border border-slate-200/90 dark:border-slate-700/80 bg-slate-50/75 dark:bg-slate-900/75 p-4 space-y-3"
      aria-label={`${visual.title}: ${visual.caption ?? visual.subtitle ?? ''}`}
    >
      {/* Header */}
      <div className="space-y-0.5">
        <div className="flex items-center gap-1.5 text-[10px] font-bold uppercase tracking-wider text-sky-600 dark:text-sky-400">
          <HeaderIcon className="w-3.5 h-3.5" />
          <span>{kindMeta.label}</span>
        </div>
        <h4 className="text-sm font-bold text-slate-900 dark:text-white leading-snug">
          {visual.title}
        </h4>
        {visual.subtitle && (
          <p className="text-xs text-slate-600 dark:text-slate-400">{visual.subtitle}</p>
        )}
      </div>

      {/* Interactive Picture-First Scene Presets (Wave A & Wave B) */}
      {visual.scenePreset === 'german-v2-machine' && (
        <InteractiveSyntaxMachine
          initialMode={visual.title.toLowerCase().includes('kicker') ? 'weil' : 'normal'}
        />
      )}
      {visual.scenePreset === 'german-two-way-doorway' && <TwoWayDoorwayScene />}
      {visual.scenePreset === 'english-at-on-in-3d' && <EnglishAtOnIn3DScene />}
      {visual.scenePreset === 'japanese-kosoado-people' && <JapaneseTwoPersonScene variant="kosoado" />}
      {visual.scenePreset === 'japanese-giving-arrows' && <JapaneseTwoPersonScene variant="giving" />}
      {visual.scenePreset === 'tense-wave-flash' && <TenseFilmstrip languageId={languageId} />}
      {visual.scenePreset === 'vocal-tract-sagittal' && <VocalTractScene languageId={languageId} />}

      {/* Body by Primitive Kind (skipped when a full interactive scene replaces static boxes) */}
      {!visual.scenePreset && visual.kind === 'tense-timeline' && <TenseTimelineBody visual={visual} onSpeak={speak} />}
      {!visual.scenePreset && visual.kind === 'sentence-bracket' && <SentenceBracketBody visual={visual} onSpeak={speak} />}
      {!visual.scenePreset && visual.kind === 'decision-flow' && <DecisionFlowBody visual={visual} onSpeak={speak} />}
      {!visual.scenePreset && visual.kind === 'spatial-map' && <SpatialMapBody visual={visual} onSpeak={speak} />}
      {!visual.scenePreset && visual.kind === 'phonetic-articulatory' && (
        <PhoneticArticulatoryBody
          visual={visual}
          selectedIdx={selectedIdx}
          onSelect={setSelectedIdx}
          onSpeak={speak}
        />
      )}
      {!visual.scenePreset && visual.kind === 'register-ladder' && <RegisterLadderBody visual={visual} onSpeak={speak} />}
      {!visual.scenePreset && visual.kind === 'contrast-matrix' && <ContrastMatrixBody visual={visual} onSpeak={speak} />}
      {!visual.scenePreset && visual.kind === 'word-anatomy' && <WordAnatomyBody visual={visual} onSpeak={speak} />}

      {/* Takeaway Caption */}
      {visual.caption && (
        <p className="text-xs text-slate-600 dark:text-slate-300 border-t border-slate-200/80 dark:border-slate-800 pt-2.5 leading-relaxed">
          {visual.caption}
        </p>
      )}
    </section>
  );
};

// 1. Tense Timeline (SVG Axis + Duration Spans + Legend)
const TenseTimelineBody: React.FC<{
  visual: ExplanationVisual;
  onSpeak: (s?: string) => void;
}> = ({ visual, onSpeak }) => {
  const width = 560;
  const height = 84;
  const padX = 28;
  const axisY = 46;
  const mapX = (pos: number) => padX + (Math.max(0, Math.min(100, pos)) / 100) * (width - padX * 2);

  return (
    <div className="space-y-3">
      <div className="rounded-xl bg-white/80 dark:bg-slate-950/60 border border-slate-200/80 dark:border-slate-800 p-2 overflow-hidden">
        <svg viewBox={`0 0 ${width} ${height}`} className="w-full h-auto" role="img" aria-hidden="true">
          {/* Baseline */}
          <line x1={padX} y1={axisY} x2={width - padX} y2={axisY} stroke="currentColor" className="text-slate-300 dark:text-slate-700" strokeWidth="2" />
          {/* Past / Now / Future markers */}
          <line x1={mapX(50)} y1={16} x2={mapX(50)} y2={68} stroke="#64748b" strokeDasharray="3 3" strokeWidth="1.5" />
          <text x={padX} y={76} fontSize="10" fontWeight="700" fill="#64748b">PAST</text>
          <text x={mapX(50)} y={12} textAnchor="middle" fontSize="10" fontWeight="700" fill="#64748b">NOW</text>
          <text x={width - padX} y={76} textAnchor="end" fontSize="10" fontWeight="700" fill="#64748b">FUTURE</text>

          {/* Items */}
          {visual.items.map((item, idx) => {
            const t = toneOf(item.tone);
            const start = item.position ?? Math.round(((idx + 1) / (visual.items.length + 1)) * 100);
            const x1 = mapX(start);
            const rowOffset = idx % 2 === 0 ? -12 : 12;
            const y = axisY + rowOffset;

            if (typeof item.spanEnd === 'number' && item.spanEnd > start) {
              const x2 = mapX(item.spanEnd);
              return (
                <g key={idx}>
                  <rect x={x1} y={y - 6} width={Math.max(12, x2 - x1)} height={12} rx={6} fill={t.fill} stroke={t.stroke} strokeWidth="2" />
                  <circle cx={x1} cy={y} r={4} fill={t.stroke} />
                  <circle cx={x2} cy={y} r={4} fill={t.stroke} />
                </g>
              );
            }
            return (
              <g key={idx}>
                <circle cx={x1} cy={axisY} r={7} fill={t.fill} stroke={t.stroke} strokeWidth="2.5" />
                <circle cx={x1} cy={axisY} r={2.5} fill={t.stroke} />
              </g>
            );
          })}
        </svg>
      </div>

      <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
        {visual.items.map((item, idx) => {
          const t = toneOf(item.tone);
          return (
            <div key={idx} className={`rounded-xl border p-2.5 ${t.bg} ${t.border} space-y-1`}>
              <div className="flex items-center justify-between gap-2">
                <span className={`text-xs font-bold ${t.text}`}>{item.label}</span>
                {item.badge && (
                  <span className={`text-[10px] font-mono font-bold px-1.5 py-0.5 rounded ${t.pill}`}>
                    {item.badge}
                  </span>
                )}
              </div>
              {item.detail && <p className="text-[11px] text-slate-600 dark:text-slate-300">{item.detail}</p>}
              {item.example && (
                <div className="flex items-center justify-between gap-2 pt-0.5">
                  <span className="text-xs font-mono font-semibold text-slate-900 dark:text-white">
                    {item.example}
                  </span>
                  {item.audioPrompt && (
                    <button
                      type="button"
                      onClick={() => onSpeak(item.audioPrompt)}
                      className="p-1 rounded-lg bg-white/70 dark:bg-slate-900/70 text-sky-600 dark:text-sky-400 hover:scale-105 transition-transform"
                      title="Listen"
                    >
                      <Volume2 className="w-3.5 h-3.5" />
                    </button>
                  )}
                </div>
              )}
            </div>
          );
        })}
      </div>
    </div>
  );
};

// 2. Sentence Bracket (Connected Slots + Overhead SVG Syntactic Arcs)
const SentenceBracketBody: React.FC<{
  visual: ExplanationVisual;
  onSpeak: (s?: string) => void;
}> = ({ visual, onSpeak }) => {
  const n = Math.max(1, visual.items.length);
  const arcs = visual.arcs ?? [];

  return (
    <div className="space-y-2.5">
      {arcs.length > 0 && (
        <svg viewBox="0 0 600 54" className="w-full h-12 overflow-visible" aria-hidden="true">
          {arcs.map((arc, idx) => {
            const x1 = ((arc.from + 0.5) / n) * 600;
            const x2 = ((arc.to + 0.5) / n) * 600;
            const midX = (x1 + x2) / 2;
            const t = toneOf(arc.tone ?? 'amber');
            return (
              <g key={idx}>
                <path
                  d={`M ${x1} 48 Q ${midX} 6 ${x2} 48`}
                  fill="none"
                  stroke={t.stroke}
                  strokeWidth="2.5"
                  strokeDasharray="5 3"
                />
                <circle cx={x1} cy={48} r={3.5} fill={t.stroke} />
                <circle cx={x2} cy={48} r={3.5} fill={t.stroke} />
                <rect x={midX - 70} y={4} width={140} height={18} rx={9} fill={t.fill} stroke={t.stroke} strokeWidth="1" />
                <text x={midX} y={16} textAnchor="middle" fontSize="10" fontWeight="700" fill={t.stroke}>
                  {arc.label}
                </text>
              </g>
            );
          })}
        </svg>
      )}

      <div className="grid grid-cols-2 sm:grid-cols-4 gap-2">
        {visual.items.map((item, idx) => {
          const t = toneOf(item.tone);
          return (
            <div key={idx} className={`rounded-xl border p-2.5 ${t.bg} ${t.border} space-y-1`}>
              <div className="flex items-center justify-between gap-1">
                <span className={`text-[10px] font-mono font-bold uppercase ${t.text}`}>
                  {item.badge ?? `Slot ${idx + 1}`}
                </span>
                {item.audioPrompt && (
                  <button
                    type="button"
                    onClick={() => onSpeak(item.audioPrompt)}
                    className="p-0.5 text-sky-600 dark:text-sky-400"
                    title="Listen"
                  >
                    <Volume2 className="w-3 h-3" />
                  </button>
                )}
              </div>
              <div className="text-xs font-bold text-slate-900 dark:text-white">{item.label}</div>
              {item.example && (
                <div className="text-xs font-mono text-slate-700 dark:text-slate-300">{item.example}</div>
              )}
              {item.detail && (
                <div className="text-[10px] text-slate-500 dark:text-slate-400">{item.detail}</div>
              )}
            </div>
          );
        })}
      </div>
    </div>
  );
};

// 3. Decision Flow (Root Question -> Branching Outcome Cards)
const DecisionFlowBody: React.FC<{
  visual: ExplanationVisual;
  onSpeak: (s?: string) => void;
}> = ({ visual, onSpeak }) => (
  <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-2.5">
    {visual.items.map((item, idx) => {
      const t = toneOf(item.tone);
      return (
        <div key={idx} className={`rounded-xl border p-3 ${t.bg} ${t.border} space-y-1.5`}>
          {item.badge && (
            <div className={`inline-block text-[10px] font-mono font-bold px-2 py-0.5 rounded-full ${t.pill}`}>
              IF: {item.badge}
            </div>
          )}
          <div className={`text-sm font-bold ${t.text}`}>→ {item.label}</div>
          {item.detail && <p className="text-xs text-slate-600 dark:text-slate-300">{item.detail}</p>}
          {item.example && (
            <div className="flex items-center justify-between gap-2 pt-1 border-t border-slate-200/60 dark:border-slate-700/60">
              <span className="text-xs font-mono font-semibold text-slate-900 dark:text-white">
                {item.example}
              </span>
              {item.audioPrompt && (
                <button type="button" onClick={() => onSpeak(item.audioPrompt)} className="text-sky-600 dark:text-sky-400">
                  <Volume2 className="w-3.5 h-3.5" />
                </button>
              )}
            </div>
          )}
        </div>
      );
    })}
  </div>
);

// 4. Spatial Map (Concentric / Distance / Boundary Rings + Cards)
const SpatialMapBody: React.FC<{
  visual: ExplanationVisual;
  onSpeak: (s?: string) => void;
}> = ({ visual, onSpeak }) => (
  <div className="grid grid-cols-1 md:grid-cols-[180px_1fr] gap-3 items-center">
    <div className="rounded-xl bg-white/80 dark:bg-slate-950/60 border border-slate-200/80 dark:border-slate-800 p-2 flex items-center justify-center">
      <svg viewBox="0 0 160 140" className="w-40 h-32" aria-hidden="true">
        {visual.items.slice(0, 4).map((item, idx) => {
          const t = toneOf(item.tone);
          const r = 58 - idx * 14;
          return (
            <g key={idx}>
              <circle cx={80} cy={70} r={Math.max(12, r)} fill={t.fill} stroke={t.stroke} strokeWidth="2" />
            </g>
          );
        })}
        <circle cx={80} cy={70} r={4} fill="#0284c7" />
      </svg>
    </div>
    <div className="space-y-2">
      {visual.items.map((item, idx) => {
        const t = toneOf(item.tone);
        return (
          <div key={idx} className={`rounded-xl border px-3 py-2 ${t.bg} ${t.border} flex items-center justify-between gap-2`}>
            <div>
              <div className="flex items-center gap-2">
                {item.badge && <span className={`text-[10px] font-mono font-bold px-1.5 py-0.5 rounded ${t.pill}`}>{item.badge}</span>}
                <span className={`text-xs font-bold ${t.text}`}>{item.label}</span>
              </div>
              {item.detail && <div className="text-[11px] text-slate-600 dark:text-slate-300 mt-0.5">{item.detail}</div>}
              {item.example && <div className="text-xs font-mono text-slate-800 dark:text-slate-200 mt-0.5">{item.example}</div>}
            </div>
            {item.audioPrompt && (
              <button type="button" onClick={() => onSpeak(item.audioPrompt)} className="p-1.5 rounded-lg bg-white/70 dark:bg-slate-900/70 text-sky-600 dark:text-sky-400 shrink-0">
                <Volume2 className="w-3.5 h-3.5" />
              </button>
            )}
          </div>
        );
      })}
    </div>
  </div>
);

// 5. Phonetic Articulatory (Interactive Selector + Cue Card)
const PhoneticArticulatoryBody: React.FC<{
  visual: ExplanationVisual;
  selectedIdx: number;
  onSelect: (idx: number) => void;
  onSpeak: (s?: string) => void;
}> = ({ visual, selectedIdx, onSelect, onSpeak }) => {
  const safeIdx = Math.min(selectedIdx, Math.max(0, visual.items.length - 1));
  const active = visual.items[safeIdx];
  if (!active) return null;
  const t = toneOf(active.tone);

  return (
    <div className="space-y-2.5">
      <div className="flex flex-wrap gap-1.5">
        {visual.items.map((item, idx) => {
          const isSel = idx === safeIdx;
          return (
            <button
              key={idx}
              type="button"
              onClick={() => onSelect(idx)}
              className={`px-2.5 py-1 rounded-lg text-xs font-mono font-bold border transition-colors ${
                isSel
                  ? 'bg-sky-600 text-white border-sky-600'
                  : 'bg-white dark:bg-slate-800 text-slate-700 dark:text-slate-200 border-slate-200 dark:border-slate-700 hover:border-sky-400'
              }`}
            >
              {item.badge ?? item.label}
            </button>
          );
        })}
      </div>

      <div className={`rounded-xl border p-3 ${t.bg} ${t.border} space-y-1.5`}>
        <div className="flex items-center justify-between gap-2">
          <div className={`text-sm font-bold ${t.text}`}>{active.label}</div>
          {active.audioPrompt && (
            <button
              type="button"
              onClick={() => onSpeak(active.audioPrompt)}
              className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg bg-sky-600 text-white text-xs font-bold hover:bg-sky-500"
            >
              <Volume2 className="w-3.5 h-3.5" />
              <span>Listen</span>
            </button>
          )}
        </div>
        {active.detail && <p className="text-xs text-slate-700 dark:text-slate-200">{active.detail}</p>}
        {active.example && (
          <div className="text-xs font-mono font-semibold text-slate-900 dark:text-white pt-1">
            Drill: {active.example}
          </div>
        )}
      </div>
    </div>
  );
};

// 6. Register Ladder (Vertical Politeness / Formality Scale)
const RegisterLadderBody: React.FC<{
  visual: ExplanationVisual;
  onSpeak: (s?: string) => void;
}> = ({ visual, onSpeak }) => (
  <div className="space-y-1.5">
    {visual.items.map((item, idx) => {
      const t = toneOf(item.tone);
      return (
        <div
          key={idx}
          className={`rounded-xl border px-3 py-2 ${t.bg} ${t.border} flex items-center justify-between gap-3`}
        >
          <div className="flex items-center gap-2.5 min-w-0">
            <span className={`text-[10px] font-mono font-bold px-2 py-0.5 rounded-full shrink-0 ${t.pill}`}>
              {item.badge ?? `L${idx + 1}`}
            </span>
            <div className="min-w-0">
              <div className={`text-xs font-bold ${t.text}`}>{item.label}</div>
              {item.detail && <div className="text-[11px] text-slate-600 dark:text-slate-300">{item.detail}</div>}
            </div>
          </div>
          <div className="flex items-center gap-2 shrink-0">
            {item.example && (
              <span className="text-xs font-mono font-semibold text-slate-900 dark:text-white">
                {item.example}
              </span>
            )}
            {item.audioPrompt && (
              <button type="button" onClick={() => onSpeak(item.audioPrompt)} className="text-sky-600 dark:text-sky-400">
                <Volume2 className="w-3.5 h-3.5" />
              </button>
            )}
          </div>
        </div>
      );
    })}
  </div>
);

// 7. Contrast Matrix (2-3 Column Comparison Grid)
const ContrastMatrixBody: React.FC<{
  visual: ExplanationVisual;
  onSpeak: (s?: string) => void;
}> = ({ visual, onSpeak }) => (
  <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-2.5">
    {visual.items.map((item, idx) => {
      const t = toneOf(item.tone);
      return (
        <div key={idx} className={`rounded-xl border p-3 ${t.bg} ${t.border} space-y-1.5`}>
          <div className="flex items-center justify-between gap-2">
            <span className={`text-xs font-bold ${t.text}`}>{item.label}</span>
            {item.badge && <span className={`text-[10px] font-mono font-bold px-1.5 py-0.5 rounded ${t.pill}`}>{item.badge}</span>}
          </div>
          {item.detail && <p className="text-xs text-slate-600 dark:text-slate-300">{item.detail}</p>}
          {item.example && (
            <div className="flex items-center justify-between gap-2 pt-1 border-t border-slate-200/60 dark:border-slate-700/60">
              <span className="text-xs font-mono font-semibold text-slate-900 dark:text-white">{item.example}</span>
              {item.audioPrompt && (
                <button type="button" onClick={() => onSpeak(item.audioPrompt)} className="text-sky-600 dark:text-sky-400">
                  <Volume2 className="w-3.5 h-3.5" />
                </button>
              )}
            </div>
          )}
        </div>
      );
    })}
  </div>
);

// 8. Word Anatomy (Interlocking Morpheme / Radical Blocks)
const WordAnatomyBody: React.FC<{
  visual: ExplanationVisual;
  onSpeak: (s?: string) => void;
}> = ({ visual, onSpeak }) => (
  <div className="flex flex-wrap items-center gap-2">
    {visual.items.map((item, idx) => {
      const t = toneOf(item.tone);
      return (
        <React.Fragment key={idx}>
          <div className={`rounded-xl border px-3 py-2 ${t.bg} ${t.border} space-y-0.5`}>
            <div className="flex items-center justify-between gap-2">
              <span className={`text-[10px] font-mono font-bold uppercase ${t.text}`}>
                {item.badge ?? `Part ${idx + 1}`}
              </span>
              {item.audioPrompt && (
                <button type="button" onClick={() => onSpeak(item.audioPrompt)} className="text-sky-600 dark:text-sky-400">
                  <Volume2 className="w-3 h-3" />
                </button>
              )}
            </div>
            <div className="text-sm font-mono font-extrabold text-slate-900 dark:text-white">{item.label}</div>
            {item.detail && <div className="text-[11px] text-slate-600 dark:text-slate-300">{item.detail}</div>}
          </div>
          {idx < visual.items.length - 1 && (
            <span className="text-sm font-bold text-slate-400 select-none">+</span>
          )}
        </React.Fragment>
      );
    })}
  </div>
);
