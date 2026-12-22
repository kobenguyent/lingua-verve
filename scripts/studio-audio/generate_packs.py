#!/usr/bin/env python3
"""
Free, offline Studio Audio Pack generator for LinguaVerve.

Synthesizes per-language MP3 packs from curated curriculum catalogs using open-source
neural TTS (Kokoro-82M via MLX-Audio, Piper VITS, or Qwen3-TTS) — $0 forever, zero
cloud API keys required — masters speech with ffmpeg (-16 LUFS, 96 kbps mono 24 kHz MP3),
and outputs deterministic ZIP archives plus studio-audio-index.json with SHA-256 hashes.
"""

from __future__ import annotations

import argparse
import dataclasses
import datetime as dt
import hashlib
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
import unicodedata
import urllib.request
import zipfile
from typing import Dict, List, Optional, Sequence, Tuple

REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
CURRICULUM_JSON = REPO_ROOT / "macos/Sources/LinguaVerveCore/Resources/curriculum.json"
PRACTICE_JSON = REPO_ROOT / "macos/Sources/LinguaVerveCore/Resources/practice-lounge-catalog.json"
DEFAULT_OUT_DIR = REPO_ROOT / "dist-audio"
RELEASE_BASE_URL = "https://github.com/kobenguyent/lingua-verve/releases/download"
DEFAULT_RELEASE_TAG = "studio-audio-v1"

LANG_META: Dict[str, Dict[str, object]] = {
    "german": {
        "short": "de",
        "accentCode": "de-DE",
        "title": "German Studio Voices",
        "subtitle": "Hochdeutsch · Multi-speaker neural voices",
        "qwen3_language": "German",
        "qwen3_voices": ("Serena", "Ryan"),
        "qwen3_instruct": "Warm, authentic Standard German native speaker with natural conversational prosody and gentle breathing.",
        "kokoro_lang": "d",
        "kokoro_voices": ("df_victoria", "dm_martin"),
        "piper_voices": ("de_DE-kerstin-low", "de_DE-thorsten-high"),
        "say_voices": ("Anna", "Markus"),
    },
    "french": {
        "short": "fr",
        "accentCode": "fr-FR",
        "title": "French Studio Voices",
        "subtitle": "Standard Parisian · Multi-speaker neural voices",
        "qwen3_language": "French",
        "qwen3_voices": ("Vivian", "Ryan"),
        "qwen3_instruct": "Warm, authentic Parisian French native speaker with smooth liaisons and natural everyday rhythm.",
        "kokoro_lang": "f",
        "kokoro_voices": ("ff_siwis", "ff_siwis"),
        "piper_voices": ("fr_FR-siwis-medium", "fr_FR-tom-medium"),
        "say_voices": ("Amélie", "Thomas"),
    },
    "english": {
        "short": "en",
        "accentCode": "en-GB",
        "title": "English Studio Voices",
        "subtitle": "British RP · Multi-speaker neural voices",
        "qwen3_language": "English",
        "qwen3_voices": ("Serena", "Aiden"),
        "qwen3_instruct": "Warm, articulate natural British English speaker with relaxed everyday human cadence.",
        "kokoro_lang": "b",
        "kokoro_voices": ("bf_emma", "bm_george"),
        "piper_voices": ("en_GB-alba-medium", "en_GB-alan-medium"),
        "say_voices": ("Serena", "Daniel"),
    },
    "japanese": {
        "short": "ja",
        "accentCode": "ja-JP",
        "title": "Japanese Studio Voices",
        "subtitle": "Standard Tokyo · Multi-speaker neural voices",
        "qwen3_language": "Japanese",
        "qwen3_voices": ("Ono_Anna", "Aiden"),
        "qwen3_instruct": "Warm, natural Standard Tokyo Japanese speaker with clear pitch accent and relaxed rhythm.",
        "kokoro_lang": "j",
        "kokoro_voices": ("jf_alpha", "jm_kumo"),
        "piper_voices": ("jf_alpha", "jm_kumo"),
        "say_voices": ("Kyoko", "Otoya"),
    },
}

FEMALE_HINTS = {
    "frau", "anna", "hannah", "lena", "clara", "mia", "sara", "sarah", "emma", "maya",
    "sophie", "julia", "petra", "helena", "nina", "laura", "lisa", "katharina", "elena",
    "priya", "chloe", "chloé", "rachel", "amira", "moderatorin", "kritikerin", "ärztin",
    "verkäuferin", "rezeptionistin", "studentin", "autorin", "professorin", "novak",
    "berger", "keller", "meier", "camille", "claire", "élodie", "elodie", "manon", "léa",
    "lea", "nadia", "marie", "céline", "celine", "madame", "mme", "yuki", "haruka",
    "sakura", "yumi", "aiko", "hina", "akiko", "keiko", "mai", "rin",
}

MALE_HINTS = {
    "herr", "lukas", "lucas", "markus", "viktor", "martin", "yannick", "tobias", "jonas",
    "max", "paul", "david", "tom", "ben", "liam", "leo", "daniel", "oliver", "james",
    "noah", "stefan", "felix", "alex", "moderator", "interviewer", "schaffner", "arzt",
    "verkäufer", "kellner", "becker", "steiner", "lindner", "gruber", "weber", "vance",
    "tutor", "host", "guest", "thomas", "julien", "antoine", "hugo", "marc", "nicolas",
    "pierre", "monsieur", "m", "kenji", "takashi", "hiroshi", "ren", "daiki", "kenta",
    "taro", "sato", "tanaka", "suzuki",
}

NON_SPEAKER_LABELS = {
    "angebot", "hinweis", "achtung", "preis", "uhrzeit", "öffnungszeiten", "datum",
    "note", "warning", "tip", "example", "beispiel", "track", "part", "teil", "fazit",
    "ergebnis", "regel", "summary", "context", "focus", "trap",
}

DIALOGUE_TURN_RE = re.compile(
    r"(?:^|\n|(?<=[.!?。！？—–]\s))([A-ZÄÖÜÀÂÆÇÉÈÊËÎÏÔŒÙÛÜŸ][A-Za-zÄÖÜäöüßÀ-ÿ.\- ]{0,22})[:：]\s*"
)

PIPER_VOICE_URLS = {
    "de_DE-thorsten-high": "https://huggingface.co/rhasspy/piper-voices/resolve/main/de/de_DE/thorsten/high/de_DE-thorsten-high.onnx",
    "de_DE-kerstin-low": "https://huggingface.co/rhasspy/piper-voices/resolve/main/de/de_DE/kerstin/low/de_DE-kerstin-low.onnx",
    "fr_FR-siwis-medium": "https://huggingface.co/rhasspy/piper-voices/resolve/main/fr/fr_FR/siwis/medium/fr_FR-siwis-medium.onnx",
    "fr_FR-tom-medium": "https://huggingface.co/rhasspy/piper-voices/resolve/main/fr/fr_FR/tom/medium/fr_FR-tom-medium.onnx",
    "en_GB-alba-medium": "https://huggingface.co/rhasspy/piper-voices/resolve/main/en/en_GB/alba/medium/en_GB-alba-medium.onnx",
    "en_GB-alan-medium": "https://huggingface.co/rhasspy/piper-voices/resolve/main/en/en_GB/alan/medium/en_GB-alan-medium.onnx",
}


@dataclasses.dataclass
class ScriptClip:
    language_id: str
    track_id: str
    category: str
    text: str
    content_hash: str
    speakers: List[str]
    filename: str


def normalize_language_key(raw: str) -> str:
    lower = (raw or "").strip().lower()
    if lower in ("german", "de") or lower.startswith("de-"):
        return "german"
    if lower in ("french", "fr") or lower.startswith("fr-"):
        return "french"
    if lower in ("japanese", "ja") or lower.startswith("ja-"):
        return "japanese"
    return "english"


def compute_content_hash(text: str, language_id: str) -> str:
    """Must stay 100% identical to Swift StudioAudioPackManager.contentHash(text:languageId:)."""
    lang = normalize_language_key(language_id)
    collapsed = re.sub(r"\s+", " ", (text or "").strip())
    nfc = unicodedata.normalize("NFC", collapsed).lower()
    payload = f"{lang}|{nfc}".encode("utf-8")
    return hashlib.sha256(payload).hexdigest()[:24]


def slugify_filename(track_id: str, content_hash: str) -> str:
    safe = re.sub(r"[^a-zA-Z0-9]+", "_", track_id).strip("_").lower()
    if len(safe) > 48:
        safe = safe[:48].rstrip("_")
    return f"{safe}_{content_hash[:8]}.mp3"


def parse_dialogue_turns(text: str) -> List[Tuple[str, str, int]]:
    trimmed = (text or "").strip()
    if not trimmed:
        return []
    matches = list(DIALOGUE_TURN_RE.finditer(trimmed))
    if len(matches) < 2:
        return []

    raw_turns: List[Tuple[str, str]] = []
    for idx, m in enumerate(matches):
        speaker = m.group(1).strip()
        if speaker.lower() in NON_SPEAKER_LABELS:
            continue
        if len(speaker.split()) > 3:
            continue
        start = m.end()
        end = matches[idx + 1].start() if idx + 1 < len(matches) else len(trimmed)
        body = trimmed[start:end].strip()
        if body:
            raw_turns.append((speaker, body))

    speaker_map: Dict[str, int] = {}
    turns: List[Tuple[str, str, int]] = []
    for speaker, body in raw_turns:
        key = speaker.lower()
        if key not in speaker_map:
            speaker_map[key] = len(speaker_map)
        turns.append((speaker, body, speaker_map[key]))

    return turns if len(speaker_map) >= 2 else []


def infer_gender(speaker_name: str) -> str:
    tokens = re.split(r"[\s\-]+", speaker_name.lower().replace(".", ""))
    for tok in tokens:
        if tok in FEMALE_HINTS:
            return "female"
        if tok in MALE_HINTS:
            return "male"
    return "unspecified"


def natural_turn_pause_seconds(prev_text: str) -> float:
    t = prev_text.strip()
    if t and (len(t) <= 28 or t.endswith("!") or t.endswith("—")):
        return 0.14
    if t.endswith("?"):
        return 0.22
    if len(t) >= 95:
        return 0.30
    return 0.22


def extract_clips(languages: Sequence[str], scope: str = "core") -> Dict[str, List[ScriptClip]]:
    curriculum = json.loads(CURRICULUM_JSON.read_text(encoding="utf-8"))
    practice = json.loads(PRACTICE_JSON.read_text(encoding="utf-8"))

    target_langs = set(languages)
    by_lang: Dict[str, List[ScriptClip]] = {lang: [] for lang in languages}
    seen_ids: Dict[str, set] = {lang: set() for lang in languages}

    def add_clip(lang_raw: str, track_id: str, category: str, text: str) -> None:
        lang = normalize_language_key(lang_raw)
        if lang not in target_langs:
            return
        cleaned = (text or "").strip()
        if not cleaned:
            return
        if track_id in seen_ids[lang]:
            return
        seen_ids[lang].add(track_id)
        turns = parse_dialogue_turns(cleaned)
        speakers: List[str] = []
        for sp, _, _ in turns:
            if sp not in speakers:
                speakers.append(sp)
        chash = compute_content_hash(cleaned, lang)
        by_lang[lang].append(
            ScriptClip(
                language_id=lang,
                track_id=track_id,
                category=category,
                text=cleaned,
                content_hash=chash,
                speakers=speakers,
                filename=slugify_filename(track_id, chash),
            )
        )

    # 1. Mock Exam listening tracks
    for exam in curriculum.get("mockExams", []):
        lang = exam.get("languageId", "")
        exam_id = exam.get("id", "exam")
        listening = exam.get("listening", {}) or {}
        tracks = listening.get("tracks") or []
        if tracks:
            for idx, track in enumerate(tracks, start=1):
                tid = track.get("id") or f"{exam_id}-listen-t{idx}"
                add_clip(lang, f"exam:{tid}", "exam_track", track.get("audioScript", ""))
        elif listening.get("audioScript"):
            add_clip(lang, f"exam:{exam_id}-listen", "exam_track", listening["audioScript"])

    # 2. Pre-Test listening items
    for q in curriculum.get("preTestQuestions", []):
        if q.get("audioScript"):
            add_clip(q.get("languageId", ""), f"pretest:{q.get('id', 'q')}", "pre_test", q["audioScript"])

    # 3. Unit Lesson listening audioScripts
    for course in curriculum.get("intensiveCourses", []):
        lang = course.get("languageId", "")
        for mod in course.get("modules", []):
            mod_id = mod.get("id", "mod")
            lesson = mod.get("lesson", {}) or {}
            for q in lesson.get("practiceQuestions", []):
                if q.get("audioScript"):
                    add_clip(lang, f"unit:{mod_id}:{q.get('id', 'q')}", "unit_listening", q["audioScript"])
            for idx, sec in enumerate(lesson.get("sections", []), start=1):
                if isinstance(sec, dict) and sec.get("audioScript"):
                    add_clip(lang, f"unit:{mod_id}:sec-{idx}", "unit_listening", sec["audioScript"])

    # 4. Practice Lounge Funny Graded Readings (mirrors Swift PracticeStoryEpisode.spokenFullText)
    for reading in practice.get("funnyReadings", []):
        rid = reading.get("id", "reading")
        lang = reading.get("languageId", "")
        token_sep = "" if lang == "japanese" else " "
        paras = reading.get("paragraphs") or []
        parts = []
        for p in paras:
            if isinstance(p, list):
                tokens = [str(tok.get("text", "")).strip() for tok in p if isinstance(tok, dict) and tok.get("text")]
                if tokens:
                    parts.append(token_sep.join(tokens))
            elif isinstance(p, dict):
                parts.append((p.get("targetText") or p.get("text") or "").strip())
            elif isinstance(p, str):
                parts.append(p.strip())
        full_text = " ".join(x for x in parts if x)
        add_clip(lang, f"story:{rid}", "funny_reading", full_text)

    # 5. Practice Lounge Crossword clues & Connections words
    for cw in practice.get("crosswords", []):
        cw_id = cw.get("id", "cw")
        lang = cw.get("languageId", "")
        for idx, clue in enumerate(cw.get("clues", []), start=1):
            spoken = clue.get("spokenTarget") or clue.get("answer") or ""
            add_clip(lang, f"crossword:{cw_id}:{idx}", "crossword_clue", spoken)

    for conn in practice.get("connections", []):
        conn_id = conn.get("id", "conn")
        lang = conn.get("languageId", "")
        for g_idx, grp in enumerate(conn.get("groups", []), start=1):
            for w_idx, word in enumerate(grp.get("words", []), start=1):
                add_clip(lang, f"conn:{conn_id}:{g_idx}-{w_idx}", "connection_word", word)

    # 6. Optional full vocabulary & complete course packs
    if scope in ("full", "complete"):
        for course in curriculum.get("intensiveCourses", []):
            lang = course.get("languageId", "")
            for mod in course.get("modules", []):
                mod_id = mod.get("id", "mod")
                for v_idx, vocab in enumerate(mod.get("keyVocabulary", []), start=1):
                    term = (vocab.get("word") or vocab.get("term") or "") if isinstance(vocab, dict) else str(vocab)
                    add_clip(lang, f"vocab:{mod_id}:{v_idx}", "key_vocab", term)

    if scope == "complete":
        for exam in curriculum.get("mockExams", []):
            lang = exam.get("languageId", "")
            exam_id = exam.get("id", "exam")
            for p_idx, part in enumerate((exam.get("speaking", {}) or {}).get("parts") or [], start=1):
                add_clip(lang, f"exam-speak:{exam_id}:p{p_idx}", "exam_track", part.get("modelResponseScript", ""))
        for course in curriculum.get("intensiveCourses", []):
            lang = course.get("languageId", "")
            for mod in course.get("modules", []):
                mod_id = mod.get("id", "mod")
                les = mod.get("lesson", {}) or {}
                for c_idx, vc in enumerate(les.get("vocabCards", []), start=1):
                    add_clip(lang, f"vcard:{mod_id}:{c_idx}", "key_vocab", vc.get("term", ""))
                    add_clip(lang, f"vcard-ex:{mod_id}:{c_idx}", "unit_listening", vc.get("example", ""))
                for s_idx, sec in enumerate(les.get("sections", []), start=1):
                    if isinstance(sec, dict):
                        for e_idx, ex in enumerate(sec.get("examples", []), start=1):
                            if isinstance(ex, dict):
                                add_clip(lang, f"uex:{mod_id}:{s_idx}-{e_idx}", "unit_listening", ex.get("target", ""))
                if les.get("checkpointModelAnswer"):
                    add_clip(lang, f"umodel:{mod_id}", "unit_listening", les["checkpointModelAnswer"])
        for ff in curriculum.get("falseFriends", []):
            add_clip(ff.get("languageId", ""), f"ff:{ff.get('id', ff.get('word', 'w'))}", "key_vocab", ff.get("word", ""))
        for reading in practice.get("funnyReadings", []):
            rid = reading.get("id", "reading")
            lang = reading.get("languageId", "")
            for p_idx, para in enumerate(reading.get("paragraphs") or [], start=1):
                if isinstance(para, list):
                    for t_idx, tok in enumerate(para, start=1):
                        if isinstance(tok, dict) and tok.get("baseWord"):
                            add_clip(lang, f"rword:{rid}:{p_idx}-{t_idx}", "key_vocab", tok["baseWord"])

    return by_lang


# MARK: - Pluggable Free Local TTS Backends

class TTSBackend:
    name: str = "base"

    def voices_used(self, lang: str) -> List[str]:
        return []

    def synthesize(self, text: str, lang: str, voice: str, out_wav: pathlib.Path) -> None:
        raise NotImplementedError


class Qwen3TTSMLXBackend(TTSBackend):
    """State-of-the-art Apache 2.0 expressive multilingual neural TTS on Apple Silicon MLX."""
    name = "qwen3-tts-mlx"

    def __init__(self, model_id: str = "mlx-community/Qwen3-TTS-12Hz-0.6B-CustomVoice-bf16") -> None:
        import numpy as np  # type: ignore
        import soundfile as sf  # type: ignore
        from mlx_audio.tts.utils import load_model  # type: ignore

        self._np = np
        self._sf = sf
        self.model_id = model_id
        print(f"  [qwen3-tts] Loading {model_id} on Apple Silicon GPU ...")
        self._model = load_model(model_id)

    def voices_used(self, lang: str) -> List[str]:
        pair = LANG_META[lang]["qwen3_voices"]  # type: ignore
        return sorted(set(pair))

    def synthesize(self, text: str, lang: str, voice: str, out_wav: pathlib.Path) -> None:
        meta = LANG_META[lang]
        qwen_lang = str(meta["qwen3_language"])
        instruct = str(meta["qwen3_instruct"])
        results = list(
            self._model.generate_custom_voice(
                text=text,
                speaker=voice,
                language=qwen_lang,
                instruct=instruct,
            )
        )
        if not results:
            raise RuntimeError(f"Qwen3-TTS returned empty audio for {text[:40]!r}")
        chunks = [self._np.asarray(r.audio, dtype=self._np.float32).reshape(-1) for r in results]
        audio = self._np.concatenate(chunks) if len(chunks) > 1 else chunks[0]
        sr = int(getattr(results[0], "sample_rate", 24000) or 24000)
        self._sf.write(str(out_wav), audio, sr)


class KokoroMLXBackend(TTSBackend):
    name = "kokoro-mlx"

    def __init__(self) -> None:
        from mlx_audio.tts.generate import generate_audio  # type: ignore
        self._generate = generate_audio

    def voices_used(self, lang: str) -> List[str]:
        pair = LANG_META[lang]["kokoro_voices"]  # type: ignore
        return sorted(set(pair))

    def synthesize(self, text: str, lang: str, voice: str, out_wav: pathlib.Path) -> None:
        lang_code = str(LANG_META[lang]["kokoro_lang"])
        prefix = str(out_wav.with_suffix(""))
        self._generate(
            text=text,
            model="mlx-community/Kokoro-82M-bf16",
            voice=voice,
            speed=0.98,
            lang_code=lang_code,
            file_prefix=prefix,
            audio_format="wav",
            verbose=False,
        )
        # mlx-audio writes `<prefix>_000.wav` or `<prefix>.wav`
        direct = pathlib.Path(f"{prefix}.wav")
        indexed = pathlib.Path(f"{prefix}_000.wav")
        if indexed.exists() and not direct.exists():
            indexed.rename(direct)
        elif not direct.exists():
            matches = sorted(out_wav.parent.glob(f"{out_wav.stem}_*.wav"))
            if not matches:
                raise RuntimeError(f"Kokoro did not produce audio for {text[:40]!r}")
            if len(matches) == 1:
                matches[0].rename(direct)
            else:
                concat_wavs(matches, direct, pause_seconds=0.10)


class PiperBackend(TTSBackend):
    name = "piper-vits"

    def __init__(self, models_dir: pathlib.Path) -> None:
        self.models_dir = models_dir
        self.models_dir.mkdir(parents=True, exist_ok=True)
        self._piper_bin = shutil.which("piper")
        if not self._piper_bin:
            raise RuntimeError("piper CLI not found. Install with: uv pip install piper-tts")

    def voices_used(self, lang: str) -> List[str]:
        pair = LANG_META[lang]["piper_voices"]  # type: ignore
        return sorted(set(pair))

    def _ensure_model(self, voice: str) -> pathlib.Path:
        onnx = self.models_dir / f"{voice}.onnx"
        cfg = self.models_dir / f"{voice}.onnx.json"
        if onnx.exists() and cfg.exists():
            return onnx
        base_url = PIPER_VOICE_URLS.get(voice)
        if not base_url:
            raise RuntimeError(f"No auto-download URL configured for Piper voice '{voice}'.")
        print(f"  [piper] Downloading free voice model {voice} ...")
        urllib.request.urlretrieve(base_url, onnx)
        urllib.request.urlretrieve(f"{base_url}.json", cfg)
        return onnx

    def synthesize(self, text: str, lang: str, voice: str, out_wav: pathlib.Path) -> None:
        model_path = self._ensure_model(voice)
        subprocess.run(
            [self._piper_bin, "--model", str(model_path), "--output_file", str(out_wav)],
            input=text.encode("utf-8"),
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.PIPE,
        )


class MacOSSayBackend(TTSBackend):
    """Zero-dependency smoke-test backend using installed macOS system voices."""
    name = "macos-say-smoke"

    def __init__(self) -> None:
        if not shutil.which("say"):
            raise RuntimeError("macOS 'say' command not available.")

    def voices_used(self, lang: str) -> List[str]:
        pair = LANG_META[lang]["say_voices"]  # type: ignore
        return list(pair)

    def synthesize(self, text: str, lang: str, voice: str, out_wav: pathlib.Path) -> None:
        aiff = out_wav.with_suffix(".aiff")
        cmd = ["say", "-o", str(aiff), text]
        # Use voice only if installed locally; otherwise let macOS pick default for smoke test
        installed = subprocess.check_output(["say", "-v", "?"], text=True, stderr=subprocess.DEVNULL)
        if any(line.startswith(f"{voice} ") for line in installed.splitlines()):
            cmd = ["say", "-v", voice, "-o", str(aiff), text]
        subprocess.run(cmd, check=True)
        subprocess.run(
            ["ffmpeg", "-y", "-i", str(aiff), "-ar", "24000", "-ac", "1", str(out_wav)],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        aiff.unlink(missing_ok=True)


def resolve_backend(requested: str, lang: str, models_dir: pathlib.Path, qwen_model: str) -> TTSBackend:
    if requested == "macos-say":
        return MacOSSayBackend()
    if requested == "qwen3":
        return Qwen3TTSMLXBackend(model_id=qwen_model)
    if requested == "piper":
        return PiperBackend(models_dir)
    if requested == "kokoro":
        return KokoroMLXBackend()
    if requested == "auto":
        # Prefer expressive Qwen3-TTS MLX (natively supports DE/FR/EN/JA with zero espeak-ng dependency)
        try:
            return Qwen3TTSMLXBackend(model_id=qwen_model)
        except Exception as exc_qwen:
            print(f"  [warn] Qwen3-TTS unavailable ({exc_qwen}); trying Kokoro / Piper...")
        if lang == "german":
            try:
                return PiperBackend(models_dir)
            except Exception as exc:
                print(f"  [warn] Piper unavailable for {lang} ({exc}); trying Kokoro MLX...")
        try:
            return KokoroMLXBackend()
        except Exception as exc:
            try:
                return PiperBackend(models_dir)
            except Exception:
                raise RuntimeError(
                    "No open-source neural TTS backend installed yet. Run:\n"
                    "  cd scripts/studio-audio && uv venv --python 3.11 && source .venv/bin/activate && uv pip install '.[qwen3]'\n"
                    f"(Original error: {exc})"
                )
    raise ValueError(f"Unsupported backend: {requested}")


def choose_voice(backend: TTSBackend, lang: str, speaker_name: Optional[str], speaker_idx: int) -> str:
    meta = LANG_META[lang]
    if isinstance(backend, Qwen3TTSMLXBackend):
        female, male = meta["qwen3_voices"]  # type: ignore
    elif isinstance(backend, KokoroMLXBackend):
        female, male = meta["kokoro_voices"]  # type: ignore
    elif isinstance(backend, PiperBackend):
        female, male = meta["piper_voices"]  # type: ignore
    else:
        female, male = meta["say_voices"]  # type: ignore
    if speaker_name:
        gender = infer_gender(speaker_name)
        if gender == "male":
            return male
        if gender == "female":
            return female
    return female if speaker_idx % 2 == 0 else male


def concat_wavs(wavs: List[pathlib.Path], out_wav: pathlib.Path, pause_seconds: float = 0.20) -> None:
    if len(wavs) == 1:
        shutil.copy2(wavs[0], out_wav)
        return
    with tempfile.TemporaryDirectory() as td:
        silence = pathlib.Path(td) / "silence.wav"
        subprocess.run(
            [
                "ffmpeg", "-y", "-f", "lavfi",
                "-i", f"anullsrc=r=24000:cl=mono:d={pause_seconds:.2f}",
                str(silence),
            ],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        list_file = pathlib.Path(td) / "list.txt"
        lines: List[str] = []
        for idx, w in enumerate(wavs):
            lines.append(f"file '{w.as_posix()}'")
            if idx < len(wavs) - 1:
                lines.append(f"file '{silence.as_posix()}'")
        list_file.write_text("\n".join(lines), encoding="utf-8")
        subprocess.run(
            ["ffmpeg", "-y", "-f", "concat", "-safe", "0", "-i", str(list_file), "-ar", "24000", "-ac", "1", str(out_wav)],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )


def master_to_mp3(in_wav: pathlib.Path, out_mp3: pathlib.Path) -> float:
    out_mp3.parent.mkdir(parents=True, exist_ok=True)
    # Trim dead leading/trailing silence before broadcast loudness mastering
    af = (
        "silenceremove=start_periods=1:start_silence=0.1:start_threshold=-45dB,"
        "areverse,silenceremove=start_periods=1:start_silence=0.15:start_threshold=-45dB,areverse,"
        "highpass=f=60,acompressor=threshold=-20dB:ratio=2.5:attack=10:release=120,"
        "loudnorm=I=-16:TP=-1.5:LRA=11"
    )
    subprocess.run(
        [
            "ffmpeg", "-y", "-i", str(in_wav),
            "-af", af,
            "-ar", "24000", "-ac", "1",
            "-codec:a", "libmp3lame", "-b:a", "96k",
            str(out_mp3),
        ],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    return probe_duration(out_mp3)


def sha256_file(path: pathlib.Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def probe_duration(mp3_path: pathlib.Path) -> float:
    out = subprocess.check_output(
        [
            "ffprobe", "-v", "error",
            "-show_entries", "format=duration",
            "-of", "default=noprint_wrappers=1:nokey=1",
            str(mp3_path),
        ],
        text=True,
    ).strip()
    return round(float(out or "0"), 2)


def build_language_pack(
    lang: str,
    clips: List[ScriptClip],
    out_dir: pathlib.Path,
    backend_name: str,
    qwen_model: str,
    version: str,
    release_tag: str,
    limit: Optional[int],
    shared_backend: Optional[TTSBackend] = None,
) -> Dict[str, object]:
    if not shutil.which("ffmpeg") or not shutil.which("ffprobe"):
        raise RuntimeError("ffmpeg/ffprobe not found. Install via: brew install ffmpeg")

    selected = clips[:limit] if limit else clips
    work_dir = out_dir / ".work" / f"{lang}-{backend_name}"
    work_dir.mkdir(parents=True, exist_ok=True)
    models_dir = out_dir / ".models"

    backend = shared_backend or resolve_backend(backend_name, lang, models_dir, qwen_model)
    manifest_clips: List[Dict[str, object]] = []
    total_duration = 0.0

    print(f"\n[{lang}] Rendering {len(selected)} clip(s) via {backend.name} ...")
    for idx, clip in enumerate(selected, start=1):
        cached_mp3 = work_dir / f"{clip.content_hash}.mp3"
        max_sane_dur = max(6.0, len(clip.text) * 0.45)
        use_cache = False
        if cached_mp3.exists() and cached_mp3.stat().st_size > 200:
            cached_dur = probe_duration(cached_mp3)
            if cached_dur <= max_sane_dur:
                dur = cached_dur
                status = "cache"
                use_cache = True
            else:
                cached_mp3.unlink(missing_ok=True)

        if not use_cache:
            for attempt in range(2):
                with tempfile.TemporaryDirectory() as td:
                    td_path = pathlib.Path(td)
                    turns = parse_dialogue_turns(clip.text)
                    final_wav = td_path / "final.wav"
                    if turns:
                        turn_wavs: List[pathlib.Path] = []
                        for t_idx, (speaker, line_text, sp_idx) in enumerate(turns):
                            v = choose_voice(backend, lang, speaker, sp_idx)
                            tw = td_path / f"turn_{t_idx:02d}.wav"
                            backend.synthesize(line_text, lang, v, tw)
                            turn_wavs.append(tw)
                        avg_pause = sum(natural_turn_pause_seconds(t[1]) for t in turns[:-1]) / max(1, len(turns) - 1)
                        concat_wavs(turn_wavs, final_wav, pause_seconds=avg_pause)
                    else:
                        # Alternate female/male voices deterministically across short Play Path & Bingo drills
                        # so learners train their ear on varied real native speakers (keep stories on one narrator).
                        sp_idx = 0 if clip.category in ("funny_reading", "exam_track") else (int(clip.content_hash[:4], 16) % 2)
                        v = choose_voice(backend, lang, None, sp_idx)
                        # Adding a trailing period stabilizes autoregressive TTS on single-word inputs
                        synth_text = clip.text if (len(clip.text) > 18 or clip.text[-1:] in ".!?。！？") else f"{clip.text}."
                        backend.synthesize(synth_text, lang, v, final_wav)
                    dur = master_to_mp3(final_wav, cached_mp3)
                if dur <= max_sane_dur or attempt == 1:
                    break
                print(f"    [retry] {clip.track_id} exceeded sane duration ({dur:.1f}s > {max_sane_dur:.1f}s)")
            status = "new"

        total_duration += dur
        manifest_clips.append(
            {
                "trackId": clip.track_id,
                "contentHash": clip.content_hash,
                "category": clip.category,
                "relativePath": f"clips/{clip.filename}",
                "durationSeconds": dur,
                "speakers": clip.speakers,
                "bytes": cached_mp3.stat().st_size,
                "_sourcePath": str(cached_mp3),
            }
        )
        print(f"  ({idx}/{len(selected)}) [{status}] {clip.track_id} ({dur:.1f}s)", flush=True)

    short = str(LANG_META[lang]["short"])
    zip_name = f"studio-audio-{short}-v{version.split('.')[0]}.zip"
    zip_path = out_dir / zip_name

    public_clips = [{k: v for k, v in c.items() if k != "_sourcePath"} for c in manifest_clips]
    manifest = {
        "schemaVersion": 1,
        "languageId": lang,
        "accentCode": LANG_META[lang]["accentCode"],
        "version": version,
        "format": "mp3",
        "sampleRateHz": 24000,
        "bitrateKbps": 96,
        "clips": public_clips,
    }

    with zipfile.ZipFile(zip_path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as zf:
        zf.writestr("manifest.json", json.dumps(manifest, ensure_ascii=False, indent=2))
        for item in sorted(manifest_clips, key=lambda x: str(x["relativePath"])):
            zf.write(str(item["_sourcePath"]), arcname=str(item["relativePath"]))

    archive_bytes = zip_path.stat().st_size
    archive_sha = sha256_file(zip_path)
    print(f"[{lang}] Packed {zip_path.name} ({archive_bytes / (1024*1024):.2f} MB, sha256={archive_sha[:12]}...)")

    return {
        "languageId": lang,
        "accentCode": LANG_META[lang]["accentCode"],
        "version": version,
        "title": LANG_META[lang]["title"],
        "subtitle": LANG_META[lang]["subtitle"],
        "generatorEngine": backend.name,
        "voicesUsed": backend.voices_used(lang),
        "clipCount": len(public_clips),
        "durationSeconds": round(total_duration, 1),
        "archiveBytes": archive_bytes,
        "sha256": archive_sha,
        "downloadURL": f"{RELEASE_BASE_URL}/{release_tag}/{zip_name}",
    }


def main(argv: Optional[Sequence[str]] = None) -> int:
    parser = argparse.ArgumentParser(description="Generate free offline Studio Audio Packs for LinguaVerve.")
    parser.add_argument("--lang", default="all", help="german, french, english, japanese, or all")
    parser.add_argument("--scope", choices=["core", "full", "complete"], default="core", help="core (~356 clips), full (+key vocab), or complete (all curated speech)")
    parser.add_argument("--backend", choices=["auto", "qwen3", "kokoro", "piper", "macos-say"], default="auto")
    parser.add_argument("--qwen-model", default="mlx-community/Qwen3-TTS-12Hz-1.7B-CustomVoice-8bit", help="Qwen3-TTS MLX model repo")
    parser.add_argument("--version", default="1.0.0")
    parser.add_argument("--release-tag", default=DEFAULT_RELEASE_TAG)
    parser.add_argument("--out-dir", type=pathlib.Path, default=DEFAULT_OUT_DIR)
    parser.add_argument("--categories", default="", help="Optional comma-separated categories to include (e.g. exam_track,funny_reading)")
    parser.add_argument("--extra-corpus", type=pathlib.Path, default=None, help="Optional JSON exported by PlayAudioCorpusExporter to merge into pack")
    parser.add_argument("--limit", type=int, default=None, help="Render only first N clips per language (smoke test)")
    parser.add_argument("--dry-run", action="store_true", help="Extract & verify corpus counts without synthesizing audio")
    args = parser.parse_args(argv)

    languages = list(LANG_META.keys()) if args.lang == "all" else [normalize_language_key(args.lang)]
    by_lang = extract_clips(languages, scope=args.scope)

    if args.extra_corpus and args.extra_corpus.exists():
        extra = json.loads(args.extra_corpus.read_text(encoding="utf-8"))
        extra_lang = normalize_language_key(extra.get("languageId", ""))
        if extra_lang in by_lang:
            existing_ids = {c.track_id for c in by_lang[extra_lang]}
            existing_hashes = {c.content_hash for c in by_lang[extra_lang]}
            added = 0
            for item in extra.get("clips", []):
                tid = str(item.get("trackId", "")).strip()
                txt = str(item.get("text", "")).strip()
                cat = str(item.get("category", "unit_listening")).strip() or "unit_listening"
                if not tid or not txt:
                    continue
                chash = compute_content_hash(txt, extra_lang)
                if tid in existing_ids or chash in existing_hashes:
                    continue
                existing_ids.add(tid)
                existing_hashes.add(chash)
                turns = parse_dialogue_turns(txt)
                speakers: List[str] = []
                for sp, _, _ in turns:
                    if sp not in speakers:
                        speakers.append(sp)
                by_lang[extra_lang].append(
                    ScriptClip(
                        language_id=extra_lang,
                        track_id=tid,
                        category=cat,
                        text=txt,
                        content_hash=chash,
                        speakers=speakers,
                        filename=slugify_filename(tid, chash),
                    )
                )
                added += 1
            print(f"[{extra_lang}] Merged {added} unique Play Path & Practice Lounge clip(s) from {args.extra_corpus.name}")
    if args.categories.strip():
        allowed_cats = {c.strip() for c in args.categories.split(",") if c.strip()}
        for lang in languages:
            by_lang[lang] = [c for c in by_lang[lang] if c.category in allowed_cats]

    if args.dry_run:
        total_clips = 0
        total_chars = 0
        collisions = 0
        for lang in languages:
            clips = by_lang[lang]
            hashes = [c.content_hash for c in clips]
            dup_count = len(hashes) - len(set(hashes))
            chars = sum(len(c.text) for c in clips)
            dialogues = sum(1 for c in clips if c.speakers)
            est_mb = (chars / 14.0) * (96 * 1000 / 8) / (1024 * 1024)
            cats: Dict[str, int] = {}
            for c in clips:
                cats[c.category] = cats.get(c.category, 0) + 1
            print(
                f"[{lang}] {len(clips)} clips ({dialogues} multi-speaker), {chars} chars, "
                f"~{est_mb:.1f} MB est, dup_hashes={dup_count}, breakdown={cats}"
            )
            total_clips += len(clips)
            total_chars += chars
            collisions += dup_count
        print(f"TOTAL: {total_clips} clips, {total_chars} chars, hash_collisions={collisions}")
        return 0

    args.out_dir.mkdir(parents=True, exist_ok=True)
    packs = []
    shared_backend: Optional[TTSBackend] = None
    if args.backend in ("auto", "qwen3"):
        try:
            shared_backend = resolve_backend(args.backend, languages[0], args.out_dir / ".models", args.qwen_model)
        except Exception:
            shared_backend = None

    for lang in languages:
        entry = build_language_pack(
            lang=lang,
            clips=by_lang[lang],
            out_dir=args.out_dir,
            backend_name=args.backend,
            qwen_model=args.qwen_model,
            version=args.version,
            release_tag=args.release_tag,
            limit=args.limit,
            shared_backend=shared_backend if isinstance(shared_backend, Qwen3TTSMLXBackend) else None,
        )
        packs.append(entry)

    index_payload = {
        "schemaVersion": 1,
        "releaseTag": args.release_tag,
        "generatedAt": dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "packs": packs,
    }
    index_path = args.out_dir / "studio-audio-index.json"
    index_path.write_text(json.dumps(index_payload, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"\nWrote pack index: {index_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
