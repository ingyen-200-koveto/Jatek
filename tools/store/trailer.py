"""Cuts the trailer from the movie-maker renders of each shot (see scripts/director.gd):
captions in the game's lettering, fades between shots, the menu song under the game's own sound,
and an end card with the logo. Makes a Hungarian and an English version.
python3 tools/store/trailer.py <renders dir> <key art png> <out dir>
Each shot's renders live in <renders dir>/<shot>/f########.png with f.wav, and <shot>.log holds
the director's "start <shot> at frame N" line."""
import os, re, subprocess, sys
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from logo import logo, font, INK

FPS = 30
W, H = 1920, 1080
MUSIC = "assets/music/menu.ogg"
SHOTS = [  # name, seconds used, caption hu, caption en
    ("dusk", 6.0, "Esik az eső. Előjönnek a csigák.", "It's raining. The snails are out."),
    ("lamps", 5.5, "Fejlámpa, vödör, vizes rét.", "Headlamp, bucket, wet meadow."),
    ("fp", 7.6, "Mind mehet a vödörbe. Csak rá ne lépj!", "They all go in the bucket. Just don't step on one!"),
    ("hog", 8.6, "A süni is éhes.", "The hedgehog is hungry too."),
    ("team", 4.8, "Legfeljebb 4 fős co-op, közelségi hangchattel.", "Up to 4-player co-op with proximity voice chat."),
    ("gear", 4.8, "Nagyobb vödör, jobb szerszám…", "Bigger buckets, better tools…"),
    ("cart", 5.2, "…több csiga, több pénz.", "…more snails, more money."),
]
END = {"hu": ("Csigaszedő", "Kívánságlistára a Steamen!"), "en": ("Snail Pickers", "Wishlist it on Steam!")}
END_SECS = 4.5
FADE = 0.35


def run(cmd):
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        print(" ".join(cmd))
        print(r.stderr[-2000:])
        raise SystemExit(1)


def caption(text, path, size=58):
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    f = font(size, 640)
    d = ImageDraw.Draw(im)
    x, y = 110, H - 170
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(sh).text((x, y + 5), text, font=f, fill=(0, 0, 0, 170), stroke_width=7, stroke_fill=(0, 0, 0, 170))
    im = Image.alpha_composite(im, sh.filter(ImageFilter.GaussianBlur(6)))
    d = ImageDraw.Draw(im)
    d.text((x, y), text, font=f, fill=(255, 241, 214), stroke_width=6, stroke_fill=INK)
    im.save(path)


def end_card(key_art, lang, path):
    bg = Image.open(key_art).convert("RGB").resize((W, H), Image.LANCZOS)
    bg = ImageEnhance.Brightness(bg.filter(ImageFilter.GaussianBlur(10))).enhance(0.45)
    im = bg.convert("RGBA")
    lg = logo(END[lang][0], 900)
    lw = 1100
    lg = lg.resize((lw, int(lg.height * lw / lg.width)), Image.LANCZOS)
    im.alpha_composite(lg, ((W - lw) // 2, int(H * 0.47 - lg.height / 2)))
    f = font(64, 600)
    d = ImageDraw.Draw(im)
    t = END[lang][1]
    tw = d.textlength(t, font=f)
    d.text(((W - tw) / 2, H * 0.47 + lg.height / 2 + 40), t, font=f, fill=(246, 196, 104), stroke_width=5, stroke_fill=INK)
    im.convert("RGB").save(path)


# Frames to skip after a shot starts. The night sky takes about ten frames to settle after the
# world switches from its default time, so the night shots start a little later.
LEAD = {"lamps": 13, "hog": 12, "team": 13, "gear": 13, "cart": 13}


def start_frame(log):
    shot = os.path.basename(log)[:-4].removesuffix("_en")
    m = re.search(r"start \w+ at frame (\d+)", open(log, encoding="utf-8", errors="ignore").read())
    return int(m.group(1)) + LEAD.get(shot, 3) if m else 6


def main():
    src, key_art, out = sys.argv[1], sys.argv[2], sys.argv[3]
    tmp = os.path.join(out, "tmp")
    os.makedirs(tmp, exist_ok=True)
    for lang in ("hu", "en"):
        parts = []
        for i, (name, secs, hu, en) in enumerate(SHOTS):
            d = os.path.join(src, name)
            if lang == "en" and os.path.isdir(d + "_en"):
                d, name = d + "_en", name + "_en"      # shots with the HUD showing have an English take
            if not os.path.isdir(d):
                print("missing shot", name)
                continue
            s0 = start_frame(os.path.join(src, name + ".log"))
            cap = os.path.join(tmp, f"cap_{lang}_{name}.png")
            caption(hu if lang == "hu" else en, cap)
            clip = os.path.join(tmp, f"{lang}_{i}_{name}.mp4")
            wav = os.path.join(d, "f.wav")
            audio_in = ["-ss", f"{s0 / FPS:.3f}", "-t", f"{secs:.3f}", "-i", wav] if os.path.exists(wav) else \
                ["-f", "lavfi", "-t", f"{secs:.3f}", "-i", "anullsrc=r=48000:cl=stereo"]
            run(["ffmpeg", "-y", "-v", "error", "-framerate", str(FPS), "-start_number", str(s0), "-i", os.path.join(d, "f%08d.png"),
                 "-loop", "1", "-t", f"{secs:.3f}", "-i", cap] + audio_in + [
                 "-filter_complex",
                 f"[0:v]scale={W}:{H},trim=duration={secs:.3f},setpts=PTS-STARTPTS[v];"
                 f"[1:v]format=rgba,fade=in:st=0.5:d=0.4:alpha=1,fade=out:st={secs - 0.9:.2f}:d=0.4:alpha=1[c];"
                 f"[v][c]overlay=0:0,fade=in:st=0:d={FADE},fade=out:st={secs - FADE:.2f}:d={FADE},format=yuv420p[vo];"
                 f"[2:a]aresample=48000,aformat=channel_layouts=stereo,apad,atrim=duration={secs:.3f},"
                 f"afade=in:st=0:d={FADE},afade=out:st={secs - FADE:.2f}:d={FADE}[ao]",
                 "-map", "[vo]", "-map", "[ao]", "-r", str(FPS), "-c:v", "libx264", "-crf", "17", "-preset", "medium",
                 "-c:a", "aac", "-b:a", "192k", clip])
            parts.append(clip)
        card = os.path.join(tmp, f"end_{lang}.png")
        end_card(key_art, lang, card)
        endc = os.path.join(tmp, f"{lang}_end.mp4")
        run(["ffmpeg", "-y", "-v", "error", "-loop", "1", "-t", str(END_SECS), "-i", card, "-f", "lavfi", "-t", str(END_SECS),
             "-i", "anullsrc=r=48000:cl=stereo", "-filter_complex",
             f"[0:v]scale={W}:{H},fade=in:st=0:d=0.6,fade=out:st={END_SECS - 0.8}:d=0.8,format=yuv420p[vo]",
             "-map", "[vo]", "-map", "1:a", "-r", str(FPS), "-c:v", "libx264", "-crf", "17", "-c:a", "aac", "-b:a", "192k", endc])
        parts.append(endc)
        lst = os.path.join(tmp, f"list_{lang}.txt")
        with open(lst, "w") as f:
            for p in parts:
                f.write(f"file '{os.path.abspath(p)}'\n")
        joined = os.path.join(tmp, f"joined_{lang}.mp4")
        run(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-i", lst, "-c", "copy", joined])
        total = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", joined],
                                     capture_output=True, text=True).stdout.strip())
        final = os.path.join(out, f"Csigaszedo_trailer_{lang}.mp4")
        run(["ffmpeg", "-y", "-v", "error", "-i", joined, "-i", MUSIC, "-filter_complex",
             f"[1:a]atrim=duration={total:.3f},volume=0.75,afade=in:st=0:d=1.0,afade=out:st={total - 3.0:.2f}:d=3.0[m];"
             f"[0:a]volume=0.9[g];[g][m]amix=inputs=2:duration=first:normalize=0,alimiter=limit=0.95[a]",
             "-map", "0:v", "-map", "[a]", "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", final])
        print(final, f"{total:.1f}s")


if __name__ == "__main__":
    main()
