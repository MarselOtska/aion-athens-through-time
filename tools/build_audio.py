"""Cuts the CC0 field recordings into game-ready loops and one-shots.

  python3 -I tools/build_audio.py <folder with fs_<id>.mp3> assets/audio

Loops are made seamless by crossfading the tail into the head. Footsteps and
chisel blows are found by peak level, so no cut points are written by hand.
"""
import array, os, subprocess, sys

SRC, OUT = sys.argv[1], sys.argv[2]
RATE = 44100
FADE = 2.0

# name: (freesound id, start s, length s, loudness LUFS, extra filter)
LOOPS = {
    "market_athens": (514624, 2, 44, -24, ""),
    "swifts": (824579, 4, 46, -28, "highpass=f=900,"),
    "cicadas": (536656, 0.3, 9.8, -30, "highpass=f=1500,"),
    "doves": (271038, 1, 13, -28, "highpass=f=200,"),
    "pigeons": (466480, 2, 24, -26, "highpass=f=150,"),
    "torch": (848457, 2, 14, -26, ""),
    "lyre": (191883, 0.8, 12.6, -21, "highpass=f=70,"),
    "stonemason": (812116, 3, 42, -23, ""),
}
SHOTS = {"church_bells": (802078, 0, 14, "highpass=f=150,afade=t=in:d=0.3,afade=t=out:st=11:d=3,"),
         "wings": (689998, 0.45, 2.2, "afade=t=out:st=1.6:d=0.6,"),
         "cat": (756236, 0, 11, "")}
AMBIENT = ("market_athens", "swifts", "cicadas", "doves", "pigeons", "torch")
STEPS = {"step_stone": (784301, 5, 0.32), "step_earth": (836025, 6, 0.38)}


def ff(*args):
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", *args], check=True)


def src(i):
    return os.path.join(SRC, "fs_%d.mp3" % i)


def enc(name):
    # ffmpeg's built-in Vorbis encoder is good enough for ambience at a high
    # rate; plucked strings, blows and steps stay uncompressed and mono.
    if name in AMBIENT:
        return ["-ar", str(RATE), "-ac", "2", "-c:a", "vorbis", "-strict", "-2", "-q:a", "8", os.path.join(OUT, name + ".ogg")]
    return ["-ar", str(RATE), "-ac", "1", os.path.join(OUT, name + ".wav")]


os.makedirs(OUT, exist_ok=True)
for name, (i, start, length, lufs, flt) in LOOPS.items():
    end = start + length
    ff("-i", src(i), "-filter_complex",
       "[0:a]%sasplit[a][b];"
       "[a]atrim=%f:%f,asetpts=PTS-STARTPTS[body];[b]atrim=%f:%f,asetpts=PTS-STARTPTS[head];"
       "[body][head]acrossfade=d=%f:c1=qsin:c2=qsin,loudnorm=I=%f:TP=-2:LRA=11"
       % (flt, start + FADE, end, start, start + FADE, FADE - 0.001, lufs), *enc(name))

for name, (i, start, length, flt) in SHOTS.items():
    ff("-ss", str(start), "-t", str(length), "-i", src(i), "-af", flt + "loudnorm=I=-22:TP=-2", *enc(name))

for name, (i, count, length) in STEPS.items():
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", src(i), "-ac", "1", "-ar", str(RATE), "-f", "s16le", "-"],
                         check=True, stdout=subprocess.PIPE).stdout
    a = array.array("h", raw)
    win = RATE // 100
    level = [max(map(abs, a[k:k + win])) for k in range(0, len(a) - win, win)]
    picks = []
    for lv, k in sorted(((lv, k) for k, lv in enumerate(level)), reverse=True):
        if all(abs(k - q) > 45 for q in picks) and 4 < k < len(level) - 45:
            picks.append(k)
        if len(picks) == count:
            break
    for n, k in enumerate(sorted(picks)):
        gain = 14000.0 / level[k]
        ff("-ss", "%.3f" % (k / 100.0 - 0.035), "-t", str(length), "-i", src(i), "-af",
           "volume=%.4f,afade=t=in:d=0.01,afade=t=out:st=%f:d=0.12" % (gain, length - 0.12), *enc("%s_%d" % (name, n)))
