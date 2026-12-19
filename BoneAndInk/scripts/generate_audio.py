#!/usr/bin/env python3
"""Batch-render glyph pronunciation clips for Bone & Ink (offline, no network at runtime).

Requires: pip install kokoro soundfile misaki[zh]   (or adapt `render` to MeloTTS)
macOS `afconvert` is used to produce AAC m4a.

Usage:
  python3 scripts/generate_audio.py --engine system --force --out Resources/Audio
  python3 scripts/generate_audio.py --voice zf_xiaoxiao --out Resources/Audio
  python3 scripts/generate_audio.py --poem --out Resources/Audio

--lead / --tail pad silence around each clip: without breathing room a lone
syllable (~0.5 s) is over before the ear can register the tone. Measured:
Tingting -r 150 with no padding gave 木 = 0.32 s, 川 = 0.48 s on device.

"""
from __future__ import annotations

import argparse
import json
import subprocess
import tempfile
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GLYPHS = ROOT / "Packages/BoneAndInkData/Sources/BoneAndInkData/Resources/glyphs.json"


def render_pipeline():
    from kokoro import KPipeline  # type: ignore
    import soundfile as sf  # type: ignore

    pipeline = KPipeline(lang_code="z")

    def render(text: str, voice: str, wav_path: Path) -> None:
        chunks = []
        for _, _, audio in pipeline(text, voice=voice):
            chunks.append(audio)
        if not chunks:
            raise RuntimeError(f"no audio for {text!r}")
        audio = chunks[0] if len(chunks) == 1 else __import__("numpy").concatenate(chunks)
        sf.write(str(wav_path), audio, 24000)

    return render


def pad_wav(src: Path, dst: Path, lead: float, tail: float) -> None:
    """前后垫静音。单字录音本身只有 0.3-0.5 秒，声调（尤其三声的降升）没有呼吸空间就听不出来。"""
    with wave.open(str(src), "rb") as reader:
        channels, width, rate, frames = reader.getnchannels(), reader.getsampwidth(), reader.getframerate(), reader.readframes(reader.getnframes())
    with wave.open(str(dst), "wb") as writer:
        writer.setnchannels(channels)
        writer.setsampwidth(width)
        writer.setframerate(rate)
        writer.writeframes(b"\x00" * int(lead * rate) * channels * width + frames + b"\x00" * int(tail * rate) * channels * width)


def to_m4a(wav: Path, out: Path) -> None:
    subprocess.run(
        ["afconvert", "-f", "m4af", "-d", "aac", "-b", "64000", str(wav), str(out)],
        check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--voice", default="zf_xiaoxiao")
    ap.add_argument("--out", default=str(ROOT / "Resources/Audio"))
    ap.add_argument("--poem", action="store_true", help="also render poem_<id>.m4a")
    ap.add_argument("--ids", default="", help="comma-separated glyph ids (default all)")
    ap.add_argument("--engine", choices=["kokoro", "system"], default="kokoro")
    ap.add_argument("--lead", type=float, default=0.30, help="leading silence in seconds")
    ap.add_argument("--tail", type=float, default=0.80, help="trailing silence in seconds")
    ap.add_argument("--force", action="store_true", help="re-render clips that already exist")
    args = ap.parse_args()
    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    glyphs = json.loads(GLYPHS.read_text(encoding="utf-8"))
    wanted = {s.strip() for s in args.ids.split(",") if s.strip()}
    if wanted:
        glyphs = [g for g in glyphs if g["id"] in wanted]
    render = None if args.engine == "system" else render_pipeline()
    for glyph in glyphs:
        jobs = [("glyph", glyph["hanzi"])]
        if args.poem:
            jobs.append(("poem", glyph["poemEcho"]["chinese"]))
        for kind, text in jobs:
            target = out_dir / f"{kind}_{glyph['id']}.m4a"
            if target.exists() and not args.force:
                continue
            with tempfile.TemporaryDirectory() as tmp:
                raw = Path(tmp) / "raw.wav"
                wav = Path(tmp) / "clip.wav"
                if render is not None:
                    render(text, args.voice, raw)
                else:
                    subprocess.run(["say", "-v", "Tingting", "-r", "115", "-o", str(raw), "--data-format=LEI16@24000", text], check=True)
                pad_wav(raw, wav, args.lead, args.tail)
                to_m4a(wav, target)
                print("wrote", target.name)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
