# LinguaVerve Free Offline Studio Audio Packs

Generate **\$0 forever**, multi-speaker neural MP3 packs locally on Apple Silicon using open-source models (**Kokoro-82M** via MLX-Audio and **Piper VITS**), master them with `ffmpeg` (`-16 LUFS`, `96 kbps` mono `24 kHz`), and publish them to GitHub Releases without committing binaries to Git.

## 1. One-Time Local Setup
```bash
cd scripts/studio-audio
uv venv --python 3.11
source .venv/bin/activate
uv pip install '.[all]'
```
*(Requires `ffmpeg`: `brew install ffmpeg`.)*

## 2. Verify Corpus (Dry Run)
```bash
npm run audio:verify
```

## 3. Generate Studio Packs
```bash
# Single language (recommended first test)
python3 scripts/studio-audio/generate_packs.py --lang german

# All 4 core packs (~356 clips, ~10-16 MB each)
npm run audio:generate -- --lang all

# Optional: include all 792 keyVocabulary clips
python3 scripts/studio-audio/generate_packs.py --lang all --scope full

# Fast 3-clip smoke test using macOS system voices
python3 scripts/studio-audio/generate_packs.py --lang german --limit 3 --backend macos-say
```
Output lands in `dist-audio/` (gitignored):
- `studio-audio-de-v1.zip`, `studio-audio-fr-v1.zip`, `studio-audio-en-v1.zip`, `studio-audio-ja-v1.zip`
- `studio-audio-index.json` (with exact SHA-256 checksums)

## 4. Test Locally in LinguaVerve (Before Publishing)
Open **Voice & Accent Studio → Offline Studio Voice Packs → Import Local Pack…** and select any generated `studio-audio-*.zip`.

## 5. Publish to GitHub Releases
```bash
npm run audio:publish
```
