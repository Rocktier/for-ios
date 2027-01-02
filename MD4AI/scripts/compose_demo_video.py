#!/usr/bin/env python3
"""Compose the 1080x1920 20.5s md4ai demo video from a simulator recording.

Reads wall-clock DEMO_MARK timestamps written by All2MDDemoVideoUITests and
the recording start epoch (/tmp/rec_start.txt), cuts six raw clips, renders
two static cards (AI reply transition + brand end card), burns English
subtitles into a bottom safe band, and writes:
  demo-20s-9x16.mp4, raw-sim.mp4, contact-sheet.png
"""
import argparse
import json
import os
import shutil
import subprocess
import sys

W, H, FPS = 1080, 1920, 30
BG = "0xF0F3F5"
INK = "0x16202B"
STEEL = "0x2B5B9E"
WHITE = "0xFFFFFF"
HAIR = "0xDCE2E8"
SOFT = "0xE8EEF6"
MUTED = "0x44505E"

FONT_ARIAL_BOLD = "/System/Library/Fonts/Supplemental/Arial Bold.ttf"
FONT_COURIER_BOLD = "/System/Library/Fonts/Supplemental/Courier New Bold.ttf"

# final timeline (seconds): 0.8+1.7 = S1 2.5, S2 4.0, S3 2.0, S4 2.5, S5 4.5, S6 2.0, S7 3.0 -> 20.5s
RAW_CLIPS = [
    # name, mark, start offset relative to mark (pre-roll), duration.
    # S2/S3/S5_SHEET anchor on marks emitted right after tap() returns, i.e.
    # once the resulting UI state is on screen (the first redact tap blocks
    # ~12s in the on-device NER scan before placeholders render).
    ("s1a", "S1_HOME", -0.2, 0.8),
    ("s1b", "S1_READ", 0.0, 1.7),
    ("s2", "S2_SHOWN", -0.3, 4.0),
    ("s3", "S3_SHOWN", -0.3, 2.0),
    ("s5", "S5_SHEET", -0.2, 4.5),
    ("s6", "S6_START", -0.1, 2.0),
]
CARD_CLIPS = [("s4", 2.5), ("s7", 3.0)]
ORDER = ["s1a", "s1b", "s2", "s3", "s4", "s5", "s6", "s7"]
EXPECTED_TOTAL = 20.5


class ComposeError(RuntimeError):
    pass


def run(cmd, label):
    print(f"[compose] {label}", flush=True)
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.returncode != 0:
        raise ComposeError(
            f"{label} failed rc={proc.returncode}\ncmd: {' '.join(cmd[:8])} ...\nstderr tail:\n{proc.stderr[-3000:]}"
        )
    return proc.stdout


def q(s):
    # single-quote protection for values embedded in a filtergraph
    return "'" + s.replace("'", "\\'") + "'"


class Work:
    def __init__(self, workdir):
        self.dir = workdir
        self.text_dir = os.path.join(workdir, "txt")
        self.seg_dir = os.path.join(workdir, "seg")
        os.makedirs(self.text_dir, exist_ok=True)
        os.makedirs(self.seg_dir, exist_ok=True)
        self.font_arial = self._copy_font(FONT_ARIAL_BOLD, "ArialBold.ttf")
        self.font_courier = self._copy_font(FONT_COURIER_BOLD, "CourierBold.ttf")
        self._text_n = 0

    def _copy_font(self, src, name):
        if not os.path.exists(src):
            raise ComposeError(f"font missing: {src}")
        dst = os.path.join(self.dir, name)
        shutil.copyfile(src, dst)
        return dst

    def textfile(self, text):
        self._text_n += 1
        path = os.path.join(self.text_dir, f"t{self._text_n:02d}.txt")
        with open(path, "w", encoding="utf-8") as fh:
            fh.write(text)
        return path

    def draw(self, text, size, color, x, y, font=None, center=False):
        tf = self.textfile(text)
        fontfile = font or self.font_arial
        x_expr = "(w-text_w)/2" if center else str(x)
        return (
            f"drawtext=fontfile={q(fontfile)}:textfile={q(tf)}:expansion=none:"
            f"fontsize={size}:fontcolor={color}:x={x_expr}:y={y}"
        )


def box(x, y, w, h, color, fill=True, t=0):
    if fill:
        return f"drawbox=x={x}:y={y}:w={w}:h={h}:color={color}:t=fill"
    return f"drawbox=x={x}:y={y}:w={w}:h={h}:color={color}:t={t}"


def subtitle_filters(work, key):
    bar = "0x101318@0.86"

    def single(text):
        return [
            box(80, 1750, 920, 104, bar),
            work.draw(text, 46, WHITE, 0, 1779, center=True),
        ]

    def double(line1, line2):
        return [
            box(80, 1712, 920, 168, bar),
            work.draw(line1, 46, WHITE, 0, 1738, center=True),
            work.draw(line2, 46, WHITE, 0, 1799, center=True),
        ]

    if key in ("s1a", "s1b"):
        return single("A contract PDF. Zero cloud.")
    if key == "s2":
        return double("Scrub names & amounts on-device", "→ [PERSON_1]")
    if key == "s3":
        return single("Nothing sensitive left your phone.")
    if key == "s4":
        return single("AI replies using placeholders only.")
    if key == "s5":
        return double("Paste the AI reply back —", "Unmask in 1 tap.")
    if key == "s6":
        return single("Real names back, instantly, locally.")
    return []


def render_s4_card(work, out_png):
    f = [
        work.draw("STEP 3 · PASTE TO ANY AI", 36, STEEL, 96, 300),
        work.draw("Paste to any AI", 92, INK, 96, 352),
        box(96, 556, 888, 660, WHITE),
        box(96, 556, 888, 660, HAIR, fill=False, t=3),
        work.draw("AI REPLY", 34, STEEL, 144, 604),
        work.draw("Review summary", 54, INK, 144, 664),
        work.draw("Please confirm the parties,", 38, INK, 144, 772, font=work.font_courier),
        work.draw("contacts and payment terms:", 38, INK, 144, 830, font=work.font_courier),
    ]
    chips = [("[PERSON_1]", 144, 928), ("[COMPANY_1]", 484, 928), ("[AMOUNT_1]", 144, 1048), ("[EMAIL_1]", 484, 1048)]
    mono_size = 42
    for text, x, y in chips:
        w = int(round(len(text) * 0.6 * mono_size)) + 64
        f.append(box(x, y, w, 88, SOFT))
        f.append(box(x, y, w, 88, STEEL, fill=False, t=2))
        f.append(work.draw(text, mono_size, STEEL, f"{x}+({w}-text_w)/2", y + 21, font=work.font_courier))
    f.append(work.draw("Simulated reply — placeholders only", 36, MUTED, 0, 1300, center=True))
    f.extend(subtitle_filters(work, "s4"))
    cmd = [
        "ffmpeg", "-y", "-loglevel", "error",
        "-f", "lavfi", "-i", f"color=c={BG}:s={W}x{H}:r={FPS}:d=1",
        "-vf", ",".join(f),
        "-frames:v", "1", out_png,
    ]
    run(cmd, "render s4-card.png")


def render_s7_card(work, icon_path, out_png):
    f = [
        box(440, 440, 240, 240, HAIR, fill=False, t=2),
        work.draw("md4ai", 128, INK, 0, 750, center=True),
        box(480, 944, 120, 8, STEEL),
        work.draw("Offline PDF & Office → Markdown", 52, INK, 0, 1000, center=True),
        work.draw("One-time $9.99 · No subscription · No account", 40, STEEL, 0, 1170, center=True),
        box(160, 1310, 760, 110, INK),
        work.draw("apps.apple.com/app/id6852696109", 42, WHITE, 0, 1344, center=True),
    ]
    graph = (
        f"[1:v]scale=240:240:flags=lanczos[ic];"
        f"[0:v][ic]overlay=440:440,"
        + ",".join(f)
        + ",format=rgb24[out]"
    )
    cmd = [
        "ffmpeg", "-y", "-loglevel", "error",
        "-f", "lavfi", "-i", f"color=c={BG}:s={W}x{H}:r={FPS}:d=1",
        "-i", icon_path,
        "-filter_complex", graph,
        "-map", "[out]",
        "-frames:v", "1", out_png,
    ]
    run(cmd, "render s7-card.png")


def render_raw_segment(work, key, raw_path, start, dur, out_mp4):
    subs = subtitle_filters(work, key)
    chain = [
        box(171, 71, 738, 1602, HAIR, fill=False, t=2),
        *subs,
    ]
    graph = (
        f"[1:v]trim=start={start:.3f}:duration={dur:.3f},setpts=PTS-STARTPTS,fps={FPS},"
        f"scale=-2:1600:flags=lanczos,tpad=stop_mode=clone:stop_duration={dur:.3f},"
        f"trim=duration={dur:.3f},setpts=PTS-STARTPTS[ph];"
        f"[0:v][ph]overlay=x=(W-w)/2:y=72:shortest=1,"
        + ",".join(chain)
        + ",format=yuv420p[v]"
    )
    cmd = [
        "ffmpeg", "-y", "-loglevel", "error",
        "-f", "lavfi", "-i", f"color=c={BG}:s={W}x{H}:r={FPS}:d={dur:.3f}",
        "-i", raw_path,
        "-filter_complex", graph,
        "-map", "[v]",
        "-t", f"{dur:.3f}", "-r", str(FPS),
        "-c:v", "libx264", "-preset", "veryfast", "-crf", "14",
        "-pix_fmt", "yuv420p", "-an", "-video_track_timescale", "30000",
        out_mp4,
    ]
    run(cmd, f"render seg {key} (start={start:.3f}s dur={dur:.3f}s)")


def render_card_segment(card_png, dur, out_mp4):
    cmd = [
        "ffmpeg", "-y", "-loglevel", "error",
        "-loop", "1", "-framerate", str(FPS), "-t", f"{dur:.3f}", "-i", card_png,
        "-vf", f"fps={FPS},format=yuv420p",
        "-r", str(FPS), "-t", f"{dur:.3f}",
        "-c:v", "libx264", "-preset", "veryfast", "-crf", "14",
        "-pix_fmt", "yuv420p", "-an", "-video_track_timescale", "30000",
        out_mp4,
    ]
    run(cmd, f"render card {os.path.basename(card_png)} ({dur:.1f}s)")


def ffprobe_json(path):
    out = run(
        [
            "ffprobe", "-v", "error", "-print_format", "json",
            "-show_format", "-show_streams", path,
        ],
        f"ffprobe {os.path.basename(path)}",
    )
    return json.loads(out)


def verify_final(path):
    info = ffprobe_json(path)
    v = next((s for s in info["streams"] if s.get("codec_type") == "video"), None)
    if v is None:
        raise ComposeError("final video has no video stream")
    dur = float(info["format"]["duration"])
    size = int(info["format"]["size"])
    checks = [
        ("codec_name", v.get("codec_name"), "h264"),
        ("pix_fmt", v.get("pix_fmt"), "yuv420p"),
        ("width", int(v.get("width", 0)), W),
        ("height", int(v.get("height", 0)), H),
    ]
    bad = [f"{k}={got} expected {want}" for k, got, want in checks if got != want]
    if not (18.0 <= dur <= 23.0):
        bad.append(f"duration={dur:.2f}s outside 18-23s")
    if size >= 20 * 1024 * 1024:
        bad.append(f"size={size} bytes >= 20MB")
    if bad:
        raise ComposeError("final video gate failed: " + "; ".join(bad))
    print(
        f"[compose] gate ok codec={v.get('codec_name')} pix_fmt={v.get('pix_fmt')} "
        f"{v.get('width')}x{v.get('height')} duration={dur:.2f}s size={size} bytes",
        flush=True,
    )


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--raw", required=True)
    ap.add_argument("--marks", required=True)
    ap.add_argument("--rec-start", required=True)
    ap.add_argument("--icon", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--work", default="/tmp/md4ai-demo-work")
    args = ap.parse_args()

    for path in (args.raw, args.marks, args.rec_start, args.icon):
        if not os.path.exists(path):
            raise ComposeError(f"missing input: {path}")

    rec_start = float(open(args.rec_start, encoding="utf-8").read().strip())
    with open(args.marks, encoding="utf-8") as fh:
        marks = json.load(fh)
    print(f"[compose] rec_start={rec_start:.3f} marks={sorted(marks)}", flush=True)

    raw_info = ffprobe_json(args.raw)
    raw_stream = next((s for s in raw_info["streams"] if s.get("codec_type") == "video"), None)
    if raw_stream is None:
        raise ComposeError("raw recording has no video stream")
    raw_dur = float(raw_info["format"]["duration"])
    print(
        f"[compose] raw {raw_stream.get('width')}x{raw_stream.get('height')} "
        f"codec={raw_stream.get('codec_name')} duration={raw_dur:.2f}s",
        flush=True,
    )

    if os.path.isdir(args.work):
        shutil.rmtree(args.work)
    os.makedirs(args.work, exist_ok=True)
    work = Work(args.work)
    os.makedirs(args.out, exist_ok=True)

    offsets = {}
    for name, ts in sorted(marks.items()):
        offsets[name] = ts - rec_start
        print(f"[compose] mark {name} raw_t={offsets[name]:.2f}s", flush=True)
    for required in ("S5_RESTORED", "S6_END"):
        if required not in marks:
            raise ComposeError(f"missing mark {required} in {args.marks} (have {sorted(marks)})")
    restored_delay = marks["S5_RESTORED"] - marks["S5_SHEET"]
    if not (0.2 <= restored_delay <= 3.2):
        raise ComposeError(
            f"S5_RESTORED landed {restored_delay:.2f}s after S5_SHEET; restored preview "
            "dwell inside the 4.5s s5 clip would be too short or out of order"
        )

    seg_files = {}
    for key, mark, pre, dur in RAW_CLIPS:
        if mark not in marks:
            raise ComposeError(f"missing mark {mark} in {args.marks} (have {sorted(marks)})")
        start = marks[mark] - rec_start + pre
        if start < 0:
            start = 0.0
        if start > raw_dur:
            raise ComposeError(f"mark {mark} offset {start:.2f}s beyond raw duration {raw_dur:.2f}s")
        seg_path = os.path.join(work.seg_dir, f"seg_{key}.mp4")
        render_raw_segment(work, key, args.raw, start, dur, seg_path)
        seg_files[key] = seg_path

    s4_png = os.path.join(work.dir, "s4-card.png")
    s7_png = os.path.join(work.dir, "s7-card.png")
    render_s4_card(work, s4_png)
    render_s7_card(work, args.icon, s7_png)
    seg_files["s4"] = os.path.join(work.seg_dir, "seg_s4.mp4")
    seg_files["s7"] = os.path.join(work.seg_dir, "seg_s7.mp4")
    render_card_segment(s4_png, 2.5, seg_files["s4"])
    render_card_segment(s7_png, 3.0, seg_files["s7"])

    list_path = os.path.join(work.dir, "concat.txt")
    with open(list_path, "w", encoding="utf-8") as fh:
        for key in ORDER:
            fh.write(f"file '{seg_files[key]}'\n")

    final_path = os.path.join(args.out, "demo-20s-9x16.mp4")
    run(
        [
            "ffmpeg", "-y", "-loglevel", "error",
            "-f", "concat", "-safe", "0", "-i", list_path,
            "-c:v", "libx264", "-preset", "medium", "-crf", "19",
            "-pix_fmt", "yuv420p", "-r", str(FPS), "-an",
            "-movflags", "+faststart", "-video_track_timescale", "30000",
            final_path,
        ],
        "concat final video",
    )
    verify_final(final_path)

    shutil.copyfile(args.raw, os.path.join(args.out, "raw-sim.mp4"))

    # 3x2 contact sheet at t=0.6,2.0,4.5,9.5,13.5,19.0 (home, reader, redacted, AI card, restored, tail card)
    sheet_path = os.path.join(args.out, "contact-sheet.png")
    run(
        [
            "ffmpeg", "-y", "-loglevel", "error",
            "-i", final_path,
            "-vf",
            "select='eq(n,18)+eq(n,60)+eq(n,135)+eq(n,285)+eq(n,405)+eq(n,570)',scale=540:-1,tile=3x2",
            "-frames:v", "1", "-fps_mode", "vfr", sheet_path,
        ],
        "contact sheet",
    )
    print(
        f"[compose] done total={EXPECTED_TOTAL:.1f}s out={args.out} "
        f"files={sorted(os.listdir(args.out))}",
        flush=True,
    )
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except ComposeError as exc:
        print(f"[compose] ERROR: {exc}", file=sys.stderr)
        sys.exit(1)
