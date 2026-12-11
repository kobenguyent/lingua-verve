import React from 'react';

interface SkillBalanceRadarProps {
  reading: number;
  listening: number;
  writing: number;
  speaking: number;
  passingThreshold?: number;
}

export const SkillBalanceRadar: React.FC<SkillBalanceRadarProps> = ({
  reading,
  listening,
  writing,
  speaking,
  passingThreshold = 60,
}) => {
  const cx = 110;
  const cy = 96;
  const maxR = 64;
  const clamp = (v: number) => Math.max(0, Math.min(100, v)) / 100;

  const rR = clamp(reading) * maxR;
  const lR = clamp(listening) * maxR;
  const wR = clamp(writing) * maxR;
  const sR = clamp(speaking) * maxR;
  const passR = clamp(passingThreshold) * maxR;

  const scorePoints = [
    `${cx},${cy - rR}`,
    `${cx + lR},${cy}`,
    `${cx},${cy + wR}`,
    `${cx - sR},${cy}`,
  ].join(' ');

  const passPoints = [
    `${cx},${cy - passR}`,
    `${cx + passR},${cy}`,
    `${cx},${cy + passR}`,
    `${cx - passR},${cy}`,
  ].join(' ');

  return (
    <div
      className="rounded-xl border border-slate-200/80 dark:border-slate-800 bg-slate-50/80 dark:bg-slate-950/50 p-3 flex flex-col sm:flex-row items-center gap-4"
      aria-label={`4-Skill Balance: Reading ${reading}%, Listening ${listening}%, Writing ${writing}%, Speaking ${speaking}%`}
    >
      <svg viewBox="0 0 220 192" className="w-48 h-40 shrink-0" role="img" aria-hidden="true">
        {[0.33, 0.66, 1.0].map((ring) => {
          const rr = ring * maxR;
          return (
            <polygon
              key={ring}
              points={`${cx},${cy - rr} ${cx + rr},${cy} ${cx},${cy + rr} ${cx - rr},${cy}`}
              fill="none"
              stroke="currentColor"
              className="text-slate-300/70 dark:text-slate-700"
              strokeWidth="1"
            />
          );
        })}
        <line x1={cx} y1={cy - maxR} x2={cx} y2={cy + maxR} stroke="currentColor" className="text-slate-300/70 dark:text-slate-700" strokeWidth="1" />
        <line x1={cx - maxR} y1={cy} x2={cx + maxR} y2={cy} stroke="currentColor" className="text-slate-300/70 dark:text-slate-700" strokeWidth="1" />

        {/* Passing Threshold Diamond */}
        <polygon
          points={passPoints}
          fill="none"
          stroke="#10b981"
          strokeDasharray="3 3"
          strokeWidth="1.5"
          opacity="0.85"
        />

        {/* Learner Score Polygon */}
        <polygon
          points={scorePoints}
          fill="rgba(14, 165, 233, 0.22)"
          stroke="#0284c7"
          strokeWidth="2.2"
        />

        {/* Vertex Dots */}
        <circle cx={cx} cy={cy - rR} r="3.5" fill="#0284c7" />
        <circle cx={cx + lR} cy={cy} r="3.5" fill="#0284c7" />
        <circle cx={cx} cy={cy + wR} r="3.5" fill="#0284c7" />
        <circle cx={cx - sR} cy={cy} r="3.5" fill="#0284c7" />

        {/* Labels */}
        <text x={cx} y={16} textAnchor="middle" fontSize="10" fontWeight="700" fill="currentColor" className="text-slate-600 dark:text-slate-300">
          Reading ({reading}%)
        </text>
        <text x={cx + maxR + 6} y={cy + 3} textAnchor="start" fontSize="9.5" fontWeight="700" fill="currentColor" className="text-slate-600 dark:text-slate-300">
          Listen
        </text>
        <text x={cx} y={182} textAnchor="middle" fontSize="10" fontWeight="700" fill="currentColor" className="text-slate-600 dark:text-slate-300">
          Writing ({writing}%)
        </text>
        <text x={cx - maxR - 6} y={cy + 3} textAnchor="end" fontSize="9.5" fontWeight="700" fill="currentColor" className="text-slate-600 dark:text-slate-300">
          Speak
        </text>
      </svg>

      <div className="space-y-1.5 text-xs">
        <div className="font-bold text-slate-900 dark:text-white">4-Skill Balance Profile</div>
        <p className="text-slate-600 dark:text-slate-400 leading-relaxed">
          Blue shape shows your current mastery across Reading, Listening, Writing, and Speaking.
          The dashed emerald diamond marks the <strong className="font-mono">{passingThreshold}%</strong> official pass threshold.
        </p>
      </div>
    </div>
  );
};
