import React, { useEffect, useRef, useState } from 'react';
import { Volume2 } from 'lucide-react';
import { soundEngine } from '../../utils/audio';

type PhonemeKey = 'th-voiceless' | 'th-voiced' | 'de-ue' | 'fr-nasal';

interface PhonemeConfig {
  label: string;
  title: string;
  cue: string;
  words: string;
  lang: string;
  tipX: number;
  tipY: number;
  archX: number;
  archY: number;
  jawDrop: number;
  lipRound: number;
  velumOpen: number;
  voiced: number;
}

const PHONEMES: Record<PhonemeKey, PhonemeConfig> = {
  'th-voiceless': {
    label: 'EN /θ/ think',
    title: 'EN /θ/ Voiceless TH — Air Only',
    cue: 'Slide the tongue tip lightly between your incisors and exhale steady air while your throat stays quiet.',
    words: 'think · three · bath',
    lang: 'english',
    tipX: 82, tipY: 147, archX: 146, archY: 142, jawDrop: 3, lipRound: 0, velumOpen: 0, voiced: 0,
  },
  'th-voiced': {
    label: 'EN /ð/ this',
    title: 'EN /ð/ Voiced TH — Tongue + Throat Vibration',
    cue: 'Hold the exact same tongue spot between your teeth and engage vocal-fold vibration.',
    words: 'this · that · brother',
    lang: 'english',
    tipX: 82, tipY: 147, archX: 146, archY: 142, jawDrop: 3, lipRound: 0, velumOpen: 0, voiced: 1,
  },
  'de-ue': {
    label: 'DE Ü [y] über',
    title: 'DE Ü [y] — Rounded "OO" Lips + High Front "EE" Tongue',
    cue: 'Arch the front tongue high toward the palate while protruding your lips into a tight whistle ring.',
    words: 'über · Küche · grün',
    lang: 'german',
    tipX: 108, tipY: 158, archX: 132, archY: 118, jawDrop: 4, lipRound: 1, velumOpen: 0, voiced: 1,
  },
  'fr-nasal': {
    label: 'FR [ɑ̃] sans',
    title: 'FR [ɑ̃] Nasal Vowel — Soft Palate Drops Open',
    cue: 'Lower the soft palate (velum) so warm air resonates simultaneously through both nose and mouth.',
    words: 'sans · bon · vin',
    lang: 'french',
    tipX: 112, tipY: 168, archX: 162, archY: 158, jawDrop: 10, lipRound: 0.25, velumOpen: 1, voiced: 1,
  },
};

const REST_POSE = { tipX: 112, tipY: 162, archX: 152, archY: 154, jawDrop: 1, lipRound: 0, velumOpen: 0, voiced: 0 };

function lerp(a: number, b: number, k: number) {
  return a + (b - a) * k;
}

function smoothstep(e0: number, e1: number, x: number) {
  const t = Math.max(0, Math.min(1, (x - e0) / (e1 - e0)));
  return t * t * (3 - 2 * t);
}

function cubicPoint(
  p0: { x: number; y: number },
  p1: { x: number; y: number },
  p2: { x: number; y: number },
  p3: { x: number; y: number },
  t: number
) {
  const u = 1 - t;
  return {
    x: u * u * u * p0.x + 3 * u * u * t * p1.x + 3 * u * t * t * p2.x + t * t * t * p3.x,
    y: u * u * u * p0.y + 3 * u * u * t * p1.y + 3 * u * t * t * p2.y + t * t * t * p3.y,
  };
}

export const VocalTractScene: React.FC<{ languageId?: string }> = ({ languageId = 'english' }) => {
  const defaultKey: PhonemeKey =
    languageId === 'german' ? 'de-ue' : languageId === 'french' ? 'fr-nasal' : 'th-voiceless';

  const [activeKey, setActiveKey] = useState<PhonemeKey>(defaultKey);
  const [speed, setSpeed] = useState<number>(1);
  const [scrubVal, setScrubVal] = useState<number>(50);
  const [phaseLabel, setPhaseLabel] = useState<string>('3. Sustaining Sound');

  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const stateRef = useRef({
    key: defaultKey as PhonemeKey,
    speed: 1,
    clock: 0.42,
    lastTs: 0,
    anim: { ...REST_POSE, burst: 0 },
    particles: Array.from({ length: 48 }, (_, i) => ({
      t: i / 48,
      speed: 0.0075 + (i % 6) * 0.0009,
      nasal: i % 3 === 0,
      lane: ((i * 11) % 9) - 4,
    })),
  });

  useEffect(() => {
    stateRef.current.key = activeKey;
    stateRef.current.clock = 0.28;
    stateRef.current.anim.burst = 1.0;
  }, [activeKey]);

  useEffect(() => {
    stateRef.current.speed = speed;
  }, [speed]);

  useEffect(() => {
    let rafId = 0;
    let lastUiSync = 0;

    const render = (ts: number) => {
      const canvas = canvasRef.current;
      if (!canvas) {
        rafId = requestAnimationFrame(render);
        return;
      }
      const ctx = canvas.getContext('2d');
      if (!ctx) return;

      const s = stateRef.current;
      const dt = s.lastTs ? Math.min(0.05, (ts - s.lastTs) / 1000) : 0.016;
      s.lastTs = ts;
      const tSec = ts * 0.001;

      if (s.speed > 0) {
        s.clock = (s.clock + dt * (s.speed / 3.4)) % 1;
      }

      let activation = 0;
      let phase = '1. Relaxed Rest';
      if (s.clock < 0.14) {
        activation = 0.05;
        phase = '1. Relaxed Rest';
      } else if (s.clock < 0.36) {
        activation = smoothstep(0.14, 0.36, s.clock);
        phase = '2. Shaping Mouth…';
      } else if (s.clock < 0.80) {
        activation = 1.0 + Math.sin((s.clock - 0.36) * Math.PI * 6) * 0.025;
        phase = '3. Sustaining Sound';
      } else {
        activation = 1.0 - smoothstep(0.80, 0.97, s.clock);
        phase = '4. Release';
      }

      if (ts - lastUiSync > 120) {
        lastUiSync = ts;
        if (s.speed > 0) setScrubVal(Math.round(s.clock * 100));
        setPhaseLabel(phase);
      }

      const target = PHONEMES[s.key];
      const goal = {
        tipX: lerp(REST_POSE.tipX, target.tipX, activation),
        tipY: lerp(REST_POSE.tipY, target.tipY, activation),
        archX: lerp(REST_POSE.archX, target.archX, activation),
        archY: lerp(REST_POSE.archY, target.archY, activation),
        jawDrop: lerp(REST_POSE.jawDrop, target.jawDrop, activation),
        lipRound: lerp(REST_POSE.lipRound, target.lipRound, activation),
        velumOpen: lerp(REST_POSE.velumOpen, target.velumOpen, activation),
        voiced: target.voiced * smoothstep(0.32, 0.72, activation),
      };

      const a = s.anim;
      const k = 0.24;
      a.tipX = lerp(a.tipX, goal.tipX, k);
      a.tipY = lerp(a.tipY, goal.tipY, k);
      a.archX = lerp(a.archX, goal.archX, k);
      a.archY = lerp(a.archY, goal.archY, k);
      a.jawDrop = lerp(a.jawDrop, goal.jawDrop, k);
      a.lipRound = lerp(a.lipRound, goal.lipRound, k);
      a.velumOpen = lerp(a.velumOpen, goal.velumOpen, k);
      a.voiced = lerp(a.voiced, goal.voiced, k);
      a.burst = Math.max(0, a.burst * 0.94);

      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      const W = 400;
      const H = 320;
      if (canvas.width !== W * dpr) {
        canvas.width = W * dpr;
        canvas.height = H * dpr;
      }

      const isDark = document.documentElement.classList.contains('dark');
      const lipPush = a.lipRound * 12;
      const jaw = a.jawDrop;
      const airflowStrength = smoothstep(0.22, 0.65, activation);
      const breathY = Math.sin(tSec * 2.1) * 0.9;

      ctx.save();
      ctx.scale(dpr, dpr);
      ctx.clearRect(0, 0, W, H);

      ctx.save();
      ctx.translate(10, breathY);

      // Head silhouette
      const skinGrad = ctx.createRadialGradient(138, 108, 18, 170, 130, 155);
      if (isDark) {
        skinGrad.addColorStop(0, '#625b6e');
        skinGrad.addColorStop(0.55, '#3b4259');
        skinGrad.addColorStop(1, '#1e2538');
      } else {
        skinGrad.addColorStop(0, '#fae9dc');
        skinGrad.addColorStop(0.55, '#e5cab5');
        skinGrad.addColorStop(1, '#c8a38a');
      }

      ctx.beginPath();
      ctx.moveTo(154, 14);
      ctx.bezierCurveTo(114, 16, 98, 42, 95, 68);
      ctx.bezierCurveTo(93, 84, 74, 106, 70, 117);
      ctx.bezierCurveTo(68, 123, 80, 126, 89, 127);
      ctx.bezierCurveTo(85 - lipPush, 131, 79 - lipPush, 137, 83 - lipPush * 0.85, 142);
      ctx.bezierCurveTo(88 - lipPush * 0.4, 144, 93, 144, 96, 143);
      ctx.lineTo(96, 153 + jaw);
      ctx.bezierCurveTo(92, 153 + jaw, 87 - lipPush * 0.4, 153 + jaw, 83 - lipPush * 0.85, 156 + jaw);
      ctx.bezierCurveTo(80 - lipPush, 162 + jaw, 86 - lipPush * 0.6, 168 + jaw, 93, 172 + jaw);
      ctx.bezierCurveTo(84, 184 + jaw, 86, 198 + jaw, 104, 204 + jaw);
      ctx.bezierCurveTo(120, 208 + jaw, 132, 214, 134, 256);
      ctx.lineTo(258, 256);
      ctx.bezierCurveTo(266, 204, 280, 140, 268, 80);
      ctx.bezierCurveTo(256, 26, 202, 10, 154, 14);
      ctx.closePath();
      ctx.fillStyle = skinGrad;
      ctx.fill();
      ctx.strokeStyle = isDark ? 'rgba(203, 213, 225, 0.35)' : 'rgba(71, 85, 105, 0.42)';
      ctx.lineWidth = 1.8;
      ctx.stroke();

      // Blinking Eye
      const blinkCycle = tSec % 3.9;
      const eyeOpen = blinkCycle > 3.74 ? Math.abs(Math.cos(((blinkCycle - 3.74) / 0.16) * Math.PI)) : 1;
      ctx.beginPath();
      ctx.ellipse(111, 83, 7.5, Math.max(0.8, 4.2 * eyeOpen), 0, 0, Math.PI * 2);
      ctx.fillStyle = '#f8fafc';
      ctx.fill();
      if (eyeOpen > 0.35) {
        ctx.beginPath();
        ctx.arc(108, 83, 2.7, 0, Math.PI * 2);
        ctx.fillStyle = '#1e293b';
        ctx.fill();
      }

      // Airway
      ctx.fillStyle = isDark ? '#070c18' : 'rgba(15, 23, 42, 0.24)';
      ctx.beginPath();
      ctx.moveTo(84, 117);
      ctx.bezierCurveTo(102, 74, 168, 64, 208, 94);
      ctx.bezierCurveTo(222, 106, 224, 132, 220, 154);
      ctx.lineTo(204, 150);
      ctx.bezierCurveTo(206, 122, 196, 100, 174, 94);
      ctx.bezierCurveTo(142, 86, 110, 98, 92, 121);
      ctx.closePath();
      ctx.fill();

      ctx.beginPath();
      ctx.moveTo(94, 138);
      ctx.bezierCurveTo(120, 106, 178, 104, 210, 126);
      ctx.bezierCurveTo(224, 140, 226, 184, 224, 254);
      ctx.lineTo(186, 254);
      ctx.bezierCurveTo(188, 210, 184, 186, 166, 180);
      ctx.bezierCurveTo(136, 176, 108, 170 + jaw, 94, 156 + jaw);
      ctx.closePath();
      ctx.fill();

      // Palate & Velum
      const velumDrop = a.velumOpen * 23;
      ctx.beginPath();
      ctx.moveTo(108, 131);
      ctx.quadraticCurveTo(144, 107, 178, 115);
      ctx.strokeStyle = isDark ? '#e2e8f0' : '#94a3b8';
      ctx.lineWidth = 5.5;
      ctx.lineCap = 'round';
      ctx.stroke();

      ctx.beginPath();
      ctx.moveTo(178, 115);
      ctx.quadraticCurveTo(198, 120 + velumDrop * 0.45, 211 - velumDrop * 0.68, 133 + velumDrop);
      ctx.strokeStyle = a.velumOpen > 0.25 ? '#f472b6' : '#fda4af';
      ctx.lineWidth = 5.5;
      ctx.stroke();

      // Teeth
      ctx.fillStyle = '#ffffff';
      ctx.strokeStyle = '#94a3b8';
      ctx.lineWidth = 1;
      ctx.beginPath();
      ctx.roundRect(97, 130, 8.5, 13.5, [2, 2, 4, 4]);
      ctx.fill();
      ctx.stroke();
      ctx.beginPath();
      ctx.roundRect(98, 153 + jaw, 8, 12, [4, 4, 2, 2]);
      ctx.fill();
      ctx.stroke();

      // Tongue
      const tongueGrad = ctx.createRadialGradient(135, 148, 8, 150, 175, 72);
      tongueGrad.addColorStop(0, '#fda4af');
      tongueGrad.addColorStop(0.45, '#e11d48');
      tongueGrad.addColorStop(1, '#881337');

      ctx.beginPath();
      ctx.moveTo(192, 206);
      ctx.bezierCurveTo(196, 168, a.archX + 34, a.archY, a.archX + 12, a.archY);
      ctx.bezierCurveTo(a.archX - 10, a.archY, a.tipX + 24, a.tipY - 2, a.tipX + 12, a.tipY);
      ctx.bezierCurveTo(a.tipX + 16, a.tipY + 9, 126, 176 + jaw * 0.55, 166, 184);
      ctx.quadraticCurveTo(182, 192, 184, 212);
      ctx.closePath();
      ctx.fillStyle = tongueGrad;
      ctx.fill();

      // Vocal folds
      const foldY = 232;
      ctx.beginPath();
      for (let x = 188; x <= 222; x += 2) {
        const amp = a.voiced * (5.5 + a.burst * 2.5);
        const y = foldY + Math.sin((x - 188) * 0.4 + tSec * 32) * amp;
        if (x === 188) ctx.moveTo(x, y);
        else ctx.lineTo(x, y);
      }
      ctx.strokeStyle = a.voiced > 0.18 ? '#f59e0b' : 'rgba(148, 163, 184, 0.35)';
      ctx.lineWidth = a.voiced > 0.18 ? 3.2 : 1.6;
      ctx.stroke();

      // Airflow Particles
      const channelY = Math.min(120, a.archY - 11);
      const oralP0 = { x: 205, y: 248 };
      const oralP1 = { x: 204, y: Math.min(138, channelY + 12) };
      const oralP2 = { x: 142, y: channelY };
      const oralP3 = { x: 26, y: 147 + jaw * 0.25 };
      const nasalP0 = { x: 205, y: 248 };
      const nasalP1 = { x: 214, y: 112 };
      const nasalP2 = { x: 152, y: 74 };
      const nasalP3 = { x: 38, y: 116 };

      for (const pt of s.particles) {
        pt.t = (pt.t + pt.speed * (0.4 + airflowStrength * 1.2 + a.burst * 0.5)) % 1;
        if (airflowStrength < 0.08) continue;
        const useNasal = pt.nasal && a.velumOpen > 0.32;
        const pos = useNasal
          ? cubicPoint(nasalP0, nasalP1, nasalP2, nasalP3, pt.t)
          : cubicPoint(oralP0, oralP1, oralP2, oralP3, pt.t);
        const tailPos = useNasal
          ? cubicPoint(nasalP0, nasalP1, nasalP2, nasalP3, Math.max(0, pt.t - 0.06))
          : cubicPoint(oralP0, oralP1, oralP2, oralP3, Math.max(0, pt.t - 0.06));
        const alpha = Math.sin(pt.t * Math.PI) * airflowStrength * 0.92;
        const rgb = useNasal ? '236, 72, 153' : a.voiced > 0.4 && pt.t < 0.4 ? '251, 191, 36' : '56, 189, 248';
        ctx.beginPath();
        ctx.moveTo(tailPos.x, tailPos.y + pt.lane * 0.25);
        ctx.lineTo(pos.x, pos.y + pt.lane * 0.25);
        ctx.strokeStyle = `rgba(${rgb}, ${alpha * 0.6})`;
        ctx.lineWidth = 2.4;
        ctx.stroke();
        ctx.beginPath();
        ctx.arc(pos.x, pos.y + pt.lane * 0.25, 2.2, 0, Math.PI * 2);
        ctx.fillStyle = `rgba(${rgb}, ${alpha})`;
        ctx.fill();
      }

      // Sculpted Lip Mirror Inset
      ctx.save();
      ctx.beginPath();
      ctx.roundRect(-2, 6, 86, 72, 12);
      ctx.fillStyle = isDark ? 'rgba(15, 23, 42, 0.88)' : 'rgba(241, 245, 249, 0.94)';
      ctx.strokeStyle = 'rgba(148, 163, 184, 0.4)';
      ctx.lineWidth = 1.2;
      ctx.fill();
      ctx.stroke();
      ctx.font = '700 9.5px ui-monospace, monospace';
      ctx.fillStyle = isDark ? '#94a3b8' : '#475569';
      ctx.textAlign = 'center';
      ctx.fillText('LIP MIRROR', 41, 20);

      const mCx = 41;
      const mCy = 47;
      const mW = lerp(24, 11, a.lipRound);
      const mH = lerp(5.5 + jaw * 0.65, 10, a.lipRound);
      ctx.beginPath();
      ctx.ellipse(mCx, mCy, mW * 0.82, mH * 0.88, 0, 0, Math.PI * 2);
      ctx.fillStyle = '#090d16';
      ctx.fill();
      if (a.tipX < 94) {
        ctx.beginPath();
        ctx.ellipse(mCx, mCy + 2.2, mW * 0.55, 3.6, 0, 0, Math.PI * 2);
        ctx.fillStyle = '#fb7185';
        ctx.fill();
      }
      ctx.fillStyle = '#e11d48';
      ctx.beginPath();
      ctx.moveTo(mCx - mW, mCy);
      ctx.bezierCurveTo(mCx - mW * 0.55, mCy - mH - 7, mCx - mW * 0.18, mCy - mH - 7, mCx, mCy - mH - 3.5);
      ctx.bezierCurveTo(mCx + mW * 0.18, mCy - mH - 7, mCx + mW * 0.55, mCy - mH - 7, mCx + mW, mCy);
      ctx.quadraticCurveTo(mCx, mCy - mH * 0.72, mCx - mW, mCy);
      ctx.fill();
      ctx.beginPath();
      ctx.moveTo(mCx - mW, mCy);
      ctx.quadraticCurveTo(mCx, mCy + mH * 0.78, mCx + mW, mCy);
      ctx.bezierCurveTo(mCx + mW * 0.65, mCy + mH + 9, mCx - mW * 0.65, mCy + mH + 9, mCx - mW, mCy);
      ctx.fill();
      ctx.restore();

      ctx.restore();

      // Acoustic Oscilloscope
      ctx.fillStyle = isDark ? 'rgba(15, 23, 42, 0.85)' : 'rgba(241, 245, 249, 0.9)';
      ctx.strokeStyle = 'rgba(148, 163, 184, 0.3)';
      ctx.lineWidth = 1;
      ctx.beginPath();
      ctx.roundRect(10, 270, 380, 42, 10);
      ctx.fill();
      ctx.stroke();

      ctx.beginPath();
      for (let x = 22; x <= 378; x += 2) {
        const norm = (x - 22) / 356;
        const env = Math.sin(norm * Math.PI) * airflowStrength;
        const yOff =
          a.voiced > 0.25
            ? (Math.sin(norm * 26 - tSec * 14) * 8.5 + Math.sin(norm * 52 - tSec * 22) * 3) * env
            : Math.sin(norm * 95 - tSec * 38) * Math.cos(norm * 47 + tSec * 19) * 7 * env;
        const y = 291 + yOff;
        if (x === 22) ctx.moveTo(x, y);
        else ctx.lineTo(x, y);
      }
      ctx.strokeStyle = a.velumOpen > 0.4 ? '#ec4899' : a.voiced > 0.3 ? '#f59e0b' : '#38bdf8';
      ctx.lineWidth = 2.2;
      ctx.stroke();

      ctx.restore();
      rafId = requestAnimationFrame(render);
    };

    rafId = requestAnimationFrame(render);
    return () => cancelAnimationFrame(rafId);
  }, []);

  const current = PHONEMES[activeKey];

  return (
    <div className="space-y-3" aria-label="Interactive Living Vocal-Tract Phonetics Lab">
      <div className="flex flex-wrap gap-1.5">
        {(Object.keys(PHONEMES) as PhonemeKey[]).map((key) => (
          <button
            key={key}
            type="button"
            onClick={() => {
              soundEngine.playClickSound();
              setActiveKey(key);
            }}
            className={`px-2.5 py-1.5 rounded-xl text-xs font-bold border transition-colors ${
              activeKey === key
                ? 'bg-sky-600 text-white border-sky-600'
                : 'bg-white dark:bg-slate-800 text-slate-700 dark:text-slate-200 border-slate-200 dark:border-slate-700'
            }`}
          >
            {PHONEMES[key].label}
          </button>
        ))}
      </div>

      <div className="grid grid-cols-1 md:grid-cols-[400px_1fr] gap-4 items-center">
        <div className="rounded-xl bg-slate-50 dark:bg-slate-950/70 border border-slate-200 dark:border-slate-800 p-3 space-y-2">
          <canvas ref={canvasRef} width={400} height={320} className="w-full h-auto rounded-lg" />
          <div className="space-y-1 px-1">
            <div className="flex items-center justify-between text-[11px] font-mono text-slate-500 dark:text-slate-400">
              <span>Scrub Gesture</span>
              <span className="font-bold text-sky-600 dark:text-sky-400">{phaseLabel}</span>
            </div>
            <input
              type="range"
              min={0}
              max={100}
              value={scrubVal}
              onChange={(e) => {
                const v = Number(e.target.value);
                setSpeed(0);
                setScrubVal(v);
                stateRef.current.clock = v / 100;
              }}
              className="w-full accent-sky-600"
            />
          </div>
          <div className="flex items-center gap-1.5 px-1">
            {[
              [1, '1× Live'],
              [0.4, '0.4× Slow'],
              [0, 'Pause'],
            ].map(([spd, lbl]) => (
              <button
                key={String(lbl)}
                type="button"
                onClick={() => setSpeed(spd as number)}
                className={`px-2 py-1 rounded-lg text-[11px] font-mono font-bold border ${
                  speed === spd
                    ? 'bg-sky-600 text-white border-sky-600'
                    : 'bg-white dark:bg-slate-900 text-slate-600 dark:text-slate-300 border-slate-200 dark:border-slate-700'
                }`}
              >
                {lbl}
              </button>
            ))}
          </div>
        </div>

        <div className="space-y-2.5">
          <div className="text-sm font-extrabold text-sky-700 dark:text-sky-300">{current.title}</div>
          <p className="text-xs text-slate-700 dark:text-slate-300 leading-relaxed">{current.cue}</p>
          <div className="flex flex-wrap items-center gap-2 pt-1">
            <span className="text-xs font-mono font-bold px-2.5 py-1 rounded-lg bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-700">
              {current.words}
            </span>
            <button
              type="button"
              onClick={() => {
                soundEngine.playClickSound();
                stateRef.current.clock = 0.25;
                stateRef.current.anim.burst = 1.5;
                soundEngine.speak(current.words.replace(/·/g, ','), current.lang, true);
              }}
              className="inline-flex items-center gap-1 px-3 py-1 rounded-lg bg-sky-600 text-white text-xs font-bold hover:bg-sky-500"
            >
              <Volume2 className="w-3.5 h-3.5" />
              <span>Hear</span>
            </button>
          </div>
        </div>
      </div>
    </div>
  );
};
