#!/usr/bin/env node
/**
 * Offline Frontier AI Batch Generator for LinguaVerve Play Path Variations (Option 3)
 *
 * Generates and strictly validates Step 2 (Guided) & Step 3 (Mastery) variations
 * into macos/Sources/LinguaVerveCore/Resources/play-variations.json using either
 * GEMINI_API_KEY or OPENAI_API_KEY from the environment.
 *
 * Usage:
 *   GEMINI_API_KEY=... node scripts/generate-play-variations.mjs --lang german --level A1 --topics 7-12
 *   OPENAI_API_KEY=... node scripts/generate-play-variations.mjs --lang french --level A1 --topics 3-6
 */

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, "..");
const PACK_PATH = path.join(ROOT, "macos/Sources/LinguaVerveCore/Resources/play-variations.json");

const PLACEHOLDER_REGEX = /\[[^\]]{1,24}\]|<[^>]{1,24}>|\{[^\}]{1,24}\}/;
const TEMPLATE_ECHOES = [
  "1 sentence",
  "english mission",
  "short title",
  "goal 1",
  "goal 2",
  "goal 3",
  "helpful phrase",
  "placeholder",
  "your name here"
];

function hasPlaceholder(text) {
  if (typeof text !== "string") return true;
  const trimmed = text.trim();
  if (!trimmed) return true;
  if (PLACEHOLDER_REGEX.test(trimmed)) return true;
  const lower = trimmed.toLowerCase();
  return TEMPLATE_ECHOES.some((s) => lower.includes(s));
}

function validateStepVariation(step) {
  if (!step || typeof step !== "object") return "Step variation is not an object";
  if (step.cloze) {
    if (hasPlaceholder(step.cloze.spokenText) || hasPlaceholder(step.cloze.translation)) {
      return "Cloze contains empty or placeholder text";
    }
    if (!Array.isArray(step.cloze.answers) || step.cloze.answers.length === 0) {
      return "Cloze missing answers";
    }
  }
  if (step.builder) {
    if (hasPlaceholder(step.builder.targetSentence) || hasPlaceholder(step.builder.englishTranslation)) {
      return "Builder contains empty or placeholder text";
    }
  }
  if (step.trap) {
    if (
      hasPlaceholder(step.trap.naturalSentence) ||
      hasPlaceholder(step.trap.trapSentence) ||
      step.trap.naturalSentence.trim().toLowerCase() === step.trap.trapSentence.trim().toLowerCase()
    ) {
      return "Trap pair invalid or identical";
    }
  }
  if (step.story) {
    if (hasPlaceholder(step.story.title) || !Array.isArray(step.story.steps) || step.story.steps.length < 3) {
      return "Story must have title and at least 3 coherent steps";
    }
    const choiceSteps = step.story.steps.filter((s) => Array.isArray(s.options) && s.options.length >= 2);
    if (choiceSteps.length !== 1) return "Story must have strictly 1 interactive choice step";
    const correctCount = choiceSteps[0].options.filter((o) => o.isCorrect === true).length;
    if (correctCount !== 1) return "Story choice must have strictly 1 correct option";
    for (const s of step.story.steps) {
      if (s.line && (hasPlaceholder(s.line) || hasPlaceholder(s.gloss))) {
        return "Story dialogue line/gloss contains placeholder";
      }
    }
  }
  return null;
}

function parseArgs(argv) {
  const args = { lang: "german", level: "A1", topics: "7-12", dryRun: false };
  for (let i = 2; i < argv.length; i++) {
    if (argv[i] === "--lang" && argv[i + 1]) args.lang = argv[++i];
    else if (argv[i] === "--level" && argv[i + 1]) args.level = argv[++i].toUpperCase();
    else if (argv[i] === "--topics" && argv[i + 1]) args.topics = argv[++i];
    else if (argv[i] === "--dry-run") args.dryRun = true;
  }
  const [startStr, endStr] = args.topics.split("-");
  const start = Math.max(1, parseInt(startStr, 10) || 1);
  const end = Math.min(12, parseInt(endStr ?? startStr, 10) || start);
  return { ...args, start, end };
}

function langCode(lang) {
  switch (lang.toLowerCase()) {
    case "german": return "de";
    case "english": return "en";
    case "french": return "fr";
    case "japanese": return "ja";
    default: throw new Error(`Unsupported language: ${lang}`);
  }
}

async function callFrontierLLM(systemPrompt, userPrompt) {
  const geminiKey = process.env.GEMINI_API_KEY;
  const openaiKey = process.env.OPENAI_API_KEY;

  if (geminiKey) {
    const model = process.env.GEMINI_MODEL || "gemini-2.5-flash";
    const url = `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${encodeURIComponent(geminiKey)}`;
    const res = await fetch(url, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        systemInstruction: { parts: [{ text: systemPrompt }] },
        contents: [{ role: "user", parts: [{ text: userPrompt }] }],
        generationConfig: { responseMimeType: "application/json", temperature: 0.6 }
      })
    });
    if (!res.ok) throw new Error(`Gemini HTTP ${res.status}: ${await res.text()}`);
    const data = await res.json();
    return data?.candidates?.[0]?.content?.parts?.[0]?.text || "";
  }

  if (openaiKey) {
    const model = process.env.OPENAI_MODEL || "gpt-4o-mini";
    const res = await fetch("https://api.openai.com/v1/chat/completions", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${openaiKey}`
      },
      body: JSON.stringify({
        model,
        response_format: { type: "json_object" },
        temperature: 0.6,
        messages: [
          { role: "system", content: systemPrompt },
          { role: "user", content: userPrompt }
        ]
      })
    });
    if (!res.ok) throw new Error(`OpenAI HTTP ${res.status}: ${await res.text()}`);
    const data = await res.json();
    return data?.choices?.[0]?.message?.content || "";
  }

  throw new Error("Set GEMINI_API_KEY or OPENAI_API_KEY in your environment to generate variations.");
}

async function main() {
  const opts = parseArgs(process.argv);
  const code = langCode(opts.lang);
  const pack = JSON.parse(fs.readFileSync(PACK_PATH, "utf8"));

  console.log(`[play-variations] Target: ${opts.lang} ${opts.level} topics ${opts.start}-${opts.end} (dryRun=${opts.dryRun})`);

  for (let num = opts.start; num <= opts.end; num++) {
    const topicId = `${code}-${opts.level.toLowerCase()}-t${num}`;
    if (opts.dryRun) {
      console.log(`  [dry-run] Would generate ${topicId} (already in pack: ${Boolean(pack.topics[topicId])})`);
      continue;
    }

    const systemPrompt = [
      `You are a senior CEFR ${opts.level} ${opts.lang} curriculum author for LinguaVerve.`,
      "Return ONLY raw JSON with keys { \"step2\": {...}, \"step3\": {...} }.",
      "Each step contains: cloze {spokenText, translation, answers, distractors}, builder {targetSentence, englishTranslation, grammarTip, distractors}, trap {naturalSentence, trapSentence, explanation}, and story {title, locationTag, steps}.",
      "Story steps must have 3-4 coherent sequential turns with consistent concrete character names, accurate English glosses, and strictly ONE interactive choice step (2 options, strictly 1 isCorrect:true).",
      "NEVER use bracketed placeholders like [Name] or [City]."
    ].join("\n");

    const userPrompt = `Generate high-craft Step 2 (Guided) and Step 3 (Mastery) variations for topic ID "${topicId}" (${opts.lang} CEFR ${opts.level}, Topic ${num}).`;

    const rawText = await callFrontierLLM(systemPrompt, userPrompt);
    const parsed = JSON.parse(rawText);

    const err2 = validateStepVariation(parsed.step2);
    const err3 = validateStepVariation(parsed.step3);
    if (err2 || err3) {
      console.warn(`  [skip] ${topicId} failed validation: step2=${err2 || "ok"}, step3=${err3 || "ok"}`);
      continue;
    }

    pack.topics[topicId] = { step2: parsed.step2, step3: parsed.step3 };
    console.log(`  [ok] Validated & merged ${topicId}`);
  }

  if (!opts.dryRun) {
    fs.writeFileSync(PACK_PATH, JSON.stringify(pack, null, 2) + "\n", "utf8");
    console.log(`[play-variations] Saved ${Object.keys(pack.topics).length} curated topics -> ${PACK_PATH}`);
  }
}

main().catch((err) => {
  console.error(`[play-variations] Error: ${err.message}`);
  process.exit(1);
});
