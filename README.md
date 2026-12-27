<div align="center">

<img src="./docs/screenshots/brand-logo.png" alt="LinguaVerve" width="76" />

# LinguaVerve

**A calm, scholarly CEFR A1–C2 language academy for macOS and Web.**

Flagship native SwiftUI app (`PlayPath`, `PracticeLounge`, `News & Stories`, `StudioVoicePack`) alongside a zero-backend React Web Studio — for English, German, French, and Japanese.

<p>
  <a href="https://github.com/kobenguyent/lingua-verve/releases"><img src="https://img.shields.io/github/v/release/kobenguyent/lingua-verve?style=flat-square&color=111827&label=release" alt="Latest release" /></a>
  <a href="./macos/Package.swift"><img src="https://img.shields.io/badge/macOS-14%2B%20Universal-111827?style=flat-square&logo=apple" alt="macOS 14+ Universal" /></a>
  <a href="./.github/workflows/ci.yml"><img src="https://img.shields.io/badge/Tests-271%20passing-10B981?style=flat-square" alt="271 tests passing" /></a>
  <a href="https://kobenguyent.github.io/lingua-verve/"><img src="https://img.shields.io/badge/Web-GitHub%20Pages-0284C7?style=flat-square" alt="Web Studio on GitHub Pages" /></a>
</p>

<p>
  <a href="#overview">Overview</a> ·
  <a href="#native-macos-app">Native macOS</a> ·
  <a href="#audio--pronunciation">Audio</a> ·
  <a href="#web-studio">Web Studio</a> ·
  <a href="#architecture">Architecture</a> ·
  <a href="#quick-start">Quick Start</a> ·
  <a href="#reference">Reference</a>
</p>

</div>

---

<table>
  <tr>
    <td width="50%" align="center">
      <img src="./docs/screenshots/macos-workspace.png" alt="LinguaVerve native macOS PlayPath orbital A1-C2 curriculum" />
      <br />
      <sub><strong>Native macOS · PlayPath</strong> — 288 orbital A1–C2 topics in GoldenGate UI</sub>
    </td>
    <td width="50%" align="center">
      <img src="./docs/screenshots/macos-practice-lounge.png" alt="LinguaVerve native macOS PracticeLounge with 4 cozy mini-games" />
      <br />
      <sub><strong>Native macOS · PracticeLounge</strong> — 4 cozy mini-games &amp; StealthWeakWord review</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="./docs/screenshots/macos-detail-phonetics.png" alt="LinguaVerve interactive articulatory phonetics cross-section" />
      <br />
      <sub><strong>Native macOS · Interactive Phonetics</strong> — Live articulatory cross-section &amp; waveform</sub>
    </td>
    <td width="50%" align="center">
      <img src="./docs/screenshots/web-desktop-hero.png" alt="LinguaVerve Web Studio Intensive Courses" />
      <br />
      <sub><strong>Web Studio · Intensive Courses</strong> — Zero-backend React A1–C2 curriculum</sub>
    </td>
  </tr>
</table>

<details>
<summary>More screenshots — Web Field Manual, Mobile &amp; Menu Bar</summary>

<table>
  <tr>
    <td width="40%" align="center">
      <img src="./docs/screenshots/web-desktop-cards.png" alt="LinguaVerve Web Studio Field Manual" />
      <br />
      <sub><strong>Web Field Manual</strong> — 52 blueprints across A1–C2</sub>
    </td>
    <td width="30%" align="center">
      <img src="./docs/screenshots/web-mobile.png" alt="LinguaVerve Web Studio mobile layout" width="220" />
      <br />
      <sub><strong>Web Mobile</strong> — Responsive study layout</sub>
    </td>
    <td width="30%" align="center">
      <img src="./docs/screenshots/macos-menubar.png" alt="LinguaVerve macOS Menu Bar quick-study popover" width="240" />
      <br />
      <sub><strong>macOS Menu Bar</strong> — Quick-study popover</sub>
    </td>
  </tr>
</table>

</details>

---

## Overview

| Pillar | Included | Surface |
| :--- | :--- | :--- |
| **Languages** | 4 active tracks — English, German, French (`DELF`/`DALF`), Japanese (`JLPT N5–N1`) | `macOS · Web` |
| **PlayPath** | 288 `A1–C2` topics · 1,728 nodes · 3-step `SubLessonTier` · `BossQuest` · Jump Tests · Live Leagues | `macOS` |
| **PracticeLounge** | 4 cozy mini-games · `CozyPace` · `StealthWeakWord` · Playable Words Bank · `DailyStampConstellation` | `macOS` |
| **News, Resources & Progress** | Graded News & Stories · Resources `PDFKit` & MasterClass Studio · 3-tab Progress & Learning Hours · Memory Palace | `macOS` |
| **StudioVoicePack & ShadowCompare** | Offline `$0` neural MP3 packs (`AudioPlaybackChain`) · Native → You recording & word-match diff | `macOS` |
| **Intensive Courses & Exam Arena** | 24 courses · 144 units · 24 timed 4-skill exams + AI generator · 48 pre-tests · 52 Field Manual blueprints | `macOS · Web` |
| **Automated Tests** | 271 passing (`178` Swift XCTest across 20 files + `93` Web Vitest across 10 files) | `CI` |

---

## Native macOS App

### PlayPath

- **Orbital `A1–C2` map:** 288 topics and 1,728 nodes across English, German, French, and Japanese (12 topics × 6 nodes per CEFR level).
- **6 interactive node types:** Audio Cloze, Sentence Builder, Story Episode, Milestone Chest, 60s Vocabulary Blitz, and live multi-turn AI `BossQuest` roleplays.
- **3-step `SubLessonTier` mastery:** Progress through `Learn → Practice → Master` powered by the offline 0ms `PlayVariationBank` (`play-variations.json`).
- **Guidebooks, Jump Tests & AI Mix:** Per-topic grammar guidebooks, CEFR Level Jump-Ahead Tests, and adaptive AI Mix Workouts.
- **Collector progression & Live Leagues:** 14 3D collector avatars, 4 prestige frames, Daily Quests, Streak Shields, and Bronze-to-Diamond Live Leagues.

### PracticeLounge

- **4 cozy mini-games:** Mini Crossword, Audio Bingo, Word Connections, and Story Lounge (graded funny readings with tap-to-gloss words + Mad Libs).
- **`CozyPace` & `StealthWeakWord`:** Untimed, zero-heart-penalty default with optional Arcade Rush timer; missed words weave back in quietly.
- **Words Bank & `DailyStampConstellation`:** Tap any vocabulary tile to hear native audio, launch custom games from your bank, and track daily play via 4 quiet stamps.

### Immersion, Resources & Analytics

- **News & Stories:** Graded `A1–C2` rapid-immersion articles and cultural stories with tap-to-gloss definitions, live audio read-along, and offline caching.
- **Learning Resources & MasterClass Studio:** Curated German `A1–C2` library, YouTube MasterClass Episode Studio, native `PDFKit` reader, and local-first study notes.
- **3-Tab Progress, Learning Hours & Memory Palace:** Dual-ring `Next Milestone` hero, deep-linked study actions, hourly analytics, and Memory Palace recall.
- **macOS `GoldenGate` craft:** Translucent SwiftUI (`macOS 14+`), Menu Bar quick-study popover, `85%–160%` anti-squint typography scaling (`⌘+`/`⌘-`/`⌘0`), automatic local JSON backups, and SHA-256 GitHub Releases auto-updater.

### Intensive Courses, Exam Arena & Private AI

- **Structured certification track:** 24 `A1–C2` courses (144 five-step units), 48-item Placement Pre-Test, 40 official exam portals, and 52-blueprint Tactical Field Manual with 4 interactive diagrams and 10 False Friends.
- **High-pressure Exam Arena:** 24 timed 4-skill simulations (`Goethe`/`telc`/`TestDaF`, `Cambridge`/`IELTS`/`TOEFL`, `DELF`/`DALF`, `JLPT`), AI Exam Generator, Readiness Advisor, and `PNG`/`SVG`/`PDF` archival diplomas.
- **On-device, local & cloud AI:** Apple Intelligence (`FoundationModels.framework` on macOS 26+), `Ollama`, `LM Studio`, `OpenAI`, `Google Gemini`, `OpenRouter`, custom OpenAI-compatible endpoints, and offline CEFR rubric fallback.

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

## Web Studio

The zero-backend React 18 + TypeScript + Tailwind SPA runs live at [kobenguyent.github.io/lingua-verve](https://kobenguyent.github.io/lingua-verve/). It includes Intensive Courses (`A1–C2`), Placement Pre-Test, 4-Skill Exam Arena, AI Coach, Progress Dashboard, Field Manual, and the Multi-Accent Voice Studio.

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
