<div align="center">

<img src="./docs/screenshots/brand-logo.png" alt="LinguaVerve" width="76" />

# LinguaVerve

**A calm, scholarly CEFR A1–C2 language academy for macOS and Web.**

English · German · French · Japanese — native SwiftUI on macOS 14+ and zero-backend React on the web.

<p>
  <a href="https://github.com/kobenguyent/lingua-verve/releases"><img src="https://img.shields.io/github/v/release/kobenguyent/lingua-verve?style=flat-square&color=111827&label=release" alt="Latest release" /></a>
  <a href="./macos/Package.swift"><img src="https://img.shields.io/badge/macOS-14%2B%20Universal-111827?style=flat-square&logo=apple" alt="macOS 14+ Universal" /></a>
  <a href="./.github/workflows/ci.yml"><img src="https://img.shields.io/badge/Tests-271%20passing-10B981?style=flat-square" alt="271 tests passing" /></a>
  <a href="https://kobenguyent.github.io/lingua-verve/"><img src="https://img.shields.io/badge/Web-GitHub%20Pages-0284C7?style=flat-square" alt="Web Studio on GitHub Pages" /></a>
</p>

<p>
  <a href="#overview">Overview</a> ·
  <a href="#workspace">Workspace</a> ·
  <a href="#audio--pronunciation">Audio</a> ·
  <a href="#architecture">Architecture</a> ·
  <a href="#quick-start">Quick Start</a> ·
  <a href="#reference">Reference</a>
</p>

</div>

---

<table>
  <tr>
    <td width="50%" align="center">
      <img src="./docs/screenshots/macos-workspace.png" alt="LinguaVerve native macOS PlayPath in GoldenGate Editorial UI" />
      <br />
      <sub><strong>Native macOS</strong> — PlayPath &amp; GoldenGate Editorial UI (macOS 14+)</sub>
    </td>
    <td width="50%" align="center">
      <img src="./docs/screenshots/web-desktop-hero.png" alt="LinguaVerve Web Studio Intensive Courses" />
      <br />
      <sub><strong>Web Studio</strong> — Intensive Courses &amp; 4-Skill Exam Prep</sub>
    </td>
  </tr>
</table>

<details>
<summary>More screenshots — PracticeLounge, Phonetics &amp; Field Manual</summary>

<table>
  <tr>
    <td width="50%" align="center">
      <img src="./docs/screenshots/macos-practice-lounge.png" alt="LinguaVerve PracticeLounge with 4 cozy mini-games and StealthWeakWord review" />
      <br />
      <sub><strong>PracticeLounge</strong> — 4 cozy mini-games &amp; StealthWeakWord review</sub>
    </td>
    <td width="50%" align="center">
      <img src="./docs/screenshots/macos-detail-phonetics.png" alt="LinguaVerve Field Manual interactive articulatory phonetics" />
      <br />
      <sub><strong>Field Manual</strong> — Interactive articulatory phonetics</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="./docs/screenshots/web-desktop-cards.png" alt="LinguaVerve Web Studio Field Manual" />
      <br />
      <sub><strong>Web Field Manual</strong> — 52 blueprints across CEFR A1–C2</sub>
    </td>
    <td width="50%" align="center">
      <img src="./docs/screenshots/web-mobile.png" alt="LinguaVerve Web Studio on mobile" width="240" />
      <br />
      <sub><strong>Web Mobile</strong> — Responsive study layout</sub>
    </td>
  </tr>
</table>

</details>

---

## Overview

| Pillar | Included |
| :--- | :--- |
| **Languages** | 4 active tracks — English, German, French (`DELF`/`DALF`), Japanese (`JLPT N5–N1`) |
| **PlayPath** | 288 `A1–C2` topics · 1,728 nodes · 3-step `SubLessonTier` (`Learn → Practice → Master`) |
| **PracticeLounge** | 4 cozy mini-games · `StealthWeakWord` recycling · `DailyStampConstellation` |
| **Intensive & Exams** | 24 courses · 144 guided units · 24 timed 4-skill mock exams + AI generator · 48 pre-tests |
| **Reading & Reference** | Graded News & Stories · Learning Resources (`PDFKit`) · 52 Field Manual blueprints · 40 exam portals |
| **Automated Tests** | 271 passing (`93` Web Vitest across 10 files + `178` Swift XCTest across 20 files) |

---

## Workspace

### PlayPath

Navigate an orbital `A1–C2` progression across English, German, French, and Japanese. Each node follows a 3-step `SubLessonTier` (`Learn → Practice → Master`) backed by the offline 0ms `PlayVariationBank` (`play-variations.json`). Live AI `BossQuest` roleplays, Daily Quests, collector avatars, and Live Leagues keep sessions structured without noise.

### PracticeLounge

Four low-friction mini-games — **Mini Crossword**, **Audio Bingo**, **Word Connections**, and **Story Lounge & Mad Libs** — reinforce listening, spelling, and recall. Sessions default to `CozyPace` (untimed, zero heart penalties) with an optional Arcade Rush timer. Unresolved mistakes return quietly as `StealthWeakWord` prompts, tracked by the 4-dot `DailyStampConstellation`.

### Intensive Courses & Exam Arena

- **24 intensive `A1–C2` courses (144 units):** Five-step lesson player covering concept, audio flashcards, knowledge checks, 4-skill drills, and checkpoints.
- **48-item Placement Pre-Test:** Pinpoints your CEFR tier across Reading, Listening, Writing, and Speaking and builds a study bundle.
- **24 timed mock exams + AI generator:** Mirrors `Goethe`/`telc`/`TestDaF`, `Cambridge`/`IELTS`/`TOEFL`, `DELF`/`DALF`, and `JLPT` formats with strict replay caps and locked transcripts.
- **Readiness Advisor & certificates:** Reviews attempt history into a readiness verdict and exports archival diplomas as `PNG`, `SVG`, or `PDF`.

### News, Stories & Resources

Read graded passages in the **News & Stories** studio and explore MasterClass episodes plus a native `PDFKit` reader in the **Learning Resources** library. Keep grammar models close inside the 52-blueprint **Tactical Field Manual**, 4 interactive visual diagrams, and 10 False Friends references.

### Private AI Coaching

Run coaching 100% on-device via Apple Intelligence (`FoundationModels.framework` on macOS 26+). Connect local servers (`Ollama`, `LM Studio`) or cloud providers (`OpenAI`, `Google Gemini`, `OpenRouter`, and OpenAI-compatible endpoints) with live model discovery. An offline CEFR rubric evaluator handles grading whenever no AI backend is active.

---

## Audio & Pronunciation

Playback resolves through a 3-layer `AudioPlaybackChain` with persistent disk caching. Pair any listening clip with `ShadowCompare`: hear the native line, record locally in `Caches`, and replay Native → You back-to-back with an on-device word-match breakdown.

| Layer | Engine | Mode | Highlights |
| :--- | :--- | :--- | :--- |
| `1 · StudioVoicePack` | `Qwen3-TTS` · `Kokoro` · `Piper` | Offline MP3 (`$0`) | SHA-256-verified per-language archives hosted on GitHub Releases (`studio-audio-v1`), `-16 LUFS` mastered |
| `2 · Live Neural` | `mlx-audio` · `Kokoro-FastAPI` · `Piper` | Private Local | Apple Silicon local server (`localhost:8000`) with persistent disk cache |
| `2 · Cloud Neural` | `Gemini 2.5 TTS` · `OpenAI` · `ElevenLabs` | Cloud API | Multi-speaker dialogues, expressive styles, and turn continuity |
| `3 · System Fallback` | `Apple Siri / Premium` · `Web Speech` | Built-in Offline | Filters legacy robotic voices; pure `1.0` pitch on neural voices |

<details>
<summary>Generate offline StudioVoicePack audio or run local MLX-Audio</summary>

Verify the corpus, generate a local MP3 pack, or start the live Apple Silicon server:

```bash
npm run audio:verify
npm run audio:generate -- --lang german
bash scripts/studio-audio/start_live_server.sh
```

Import generated packs from `dist-audio/` in **Voice & Accent Studio → Offline Studio Voice Packs → Import Local Pack…**. Full setup, mastering specs, and publishing notes live in [`scripts/studio-audio/README.md`](./scripts/studio-audio/README.md).

</details>

---

## Architecture

One TypeScript dataset powers both clients. Export scripts compile `src/data/` into `curriculum.json` for SwiftPM so content stays synchronized without a mandatory backend.

```mermaid
flowchart LR
  Data["src/data/ (Single Source of Truth)"] --> Web["Web SPA (React 18 · Vite · Tailwind)"]
  Web --> Pages["GitHub Pages (./dist)"]
  Data --> Sync["export-curriculum.mjs (curriculum.json)"]
  Sync --> Core["LinguaVerveCore (SwiftPM)"]
  Core --> UI["LinguaVerveUI (GoldenGate macOS 14+)"]
  Audio["scripts/studio-audio/ (StudioVoicePack)"] -.-> Core
  Worker["worker/ (Optional Cloudflare D1 Sync)"] <--> Core
```

---

## Quick Start

### Native macOS App

Requires **macOS 14+**, **Xcode** (auto-selected by [`scripts/select-xcode.sh`](./scripts/select-xcode.sh)), and **Node.js**. Local builds are ad-hoc signed and need no paid Apple Developer account.

```bash
npm install
npm run macos:launch:fast   # Build host-arch release & launch dist-macos/LinguaVerve.app
npm run macos:test          # Sync curriculum.json & run 178 Swift XCTests
```

### Web Studio

```bash
npm install
npm run dev                 # Start local Vite dev server
npm test                    # Run 93 Web Vitest tests
npm run build               # Type-check & build ./dist
```

<details>
<summary>Installing prebuilt macOS releases & Gatekeeper note</summary>

Download the latest Universal (Apple Silicon + Intel) `.dmg` or `.zip` from [GitHub Releases](https://github.com/kobenguyent/lingua-verve/releases).

1. **One-click installer:** Open the `.dmg` and run `Install LinguaVerve (No Apple Dev Account).command`.
2. **Manual Gatekeeper clear:** Drag `LinguaVerve.app` to `/Applications`, then run `xattr -cr /Applications/LinguaVerve.app`.
3. **Auto-updater:** Installed copies check GitHub Releases on launch and every 6 hours, verify `SHA256SUMS.txt`, swap atomically with rollback protection, and relaunch.

</details>

---

## Reference

| Command | Purpose |
| :--- | :--- |
| `npm run macos:launch:fast` | Rebuild host-arch release app and launch `dist-macos/LinguaVerve.app` |
| `npm run macos:open` | Launch existing `dist-macos/LinguaVerve.app` without rebuilding |
| `npm run macos:app` | Package Universal (`arm64` + `x86_64`) `.app`, `.dmg`, `.zip`, and `SHA256SUMS.txt` |
| `npm run macos:test` | Sync `curriculum.json` and run native Swift XCTests |
| `npm run macos:sync` | Export `src/data/` to `macos/Sources/LinguaVerveCore/Resources/curriculum.json` |
| `npm run audio:verify` | Dry-run corpus check across all supported `StudioVoicePack` languages |
| `npm run audio:generate` | Generate local offline neural MP3 packs in `dist-audio/` |
| `npm run audio:publish` | Publish packs and index JSON to GitHub Releases (`studio-audio-v1`) |
| `npm run release:next` | Preview the next Conventional Commits release tag |

<details>
<summary>CI, Automated Releases & Optional Cloudflare Sync</summary>

- **Web deployment ([`deploy.yml`](./.github/workflows/deploy.yml)):** Uses `base: './'` from [`vite.config.ts`](./vite.config.ts). Pushes to `main` run `betterleaks`, `npm run test`, and `npm run build`, then publish `./dist` to GitHub Pages.
- **CI checks ([`ci.yml`](./.github/workflows/ci.yml)):** Pull requests and `[skip release]` pushes run Web Vitest, Swift XCTests, Universal macOS packaging, `FoundationModels.framework` linkage verification, and `SHA256SUMS.txt` checks.
- **Automated releases ([`release.yml`](./.github/workflows/release.yml) + [`next-release-version.mjs`](./scripts/next-release-version.mjs)):** App commits on `main` compute the next SemVer tag automatically, build Universal artifacts, tag the tested commit, and publish a GitHub Release. Docs-only pushes skip automatically; use `[force release]` or `[skip release]` to override.
- **Optional sync worker ([`worker/package.json`](./worker/package.json)):** Cloudflare Worker + D1 API for Live League and device-scoped sync using per-device SHA-256 hashed write tokens.

</details>

---

<div align="center"><sub>Built for calm, long-horizon language mastery.</sub></div>
