"""Builds assets/audio/ from the downloaded CC0 packs (see docs/ASSETS.md).
Short SFX: mono ogg, peak-normalised, trailing silence trimmed.
Ambience: 60 s seamless loops (crossfaded tail -> head).
Music: stereo ogg q1.
Usage: python build_audio.py <raw_dir> <extracted_dir> <out_dir>"""
import os, subprocess, sys
import numpy as np

RAW, X, OUT = sys.argv[1:4]
H = X + "/independent_nu_ljudbank-hits_and_punches/hits/"
S = X + "/slurp/"
K = X + "/RPGsounds_Kenney/"
F = X + "/Fantozzi-footsteps/"
U = X + "/UI_SFX_Set/"
M = X + "/melee_sounds/"

def find(root, name):
    for d, _, fs in os.walk(root):
        if name in fs:
            return os.path.join(d, name)
    raise FileNotFoundError(root + name)

SFX = {
    "ui/click1": (U, "click1.wav"), "ui/click2": (U, "click3.wav"),
    "ui/open": (K, "handleSmallLeather.ogg"), "ui/close": (K, "dropLeather.ogg"),
    "steps/grass1": (F, "Fantozzi-SandL1.ogg"), "steps/grass2": (F, "Fantozzi-SandR1.ogg"),
    "steps/grass3": (F, "Fantozzi-SandL2.ogg"), "steps/grass4": (F, "Fantozzi-SandR2.ogg"),
    "steps/stone1": (F, "Fantozzi-StoneL1.ogg"), "steps/stone2": (F, "Fantozzi-StoneR1.ogg"),
    "steps/stone3": (F, "Fantozzi-StoneL2.ogg"), "steps/stone4": (F, "Fantozzi-StoneR2.ogg"),
    "sfx/chop1": (K, "chop.ogg"),
    "sfx/mine1": (H, "hit12.mp3.flac"), "sfx/mine2": (H, "hit09.mp3.flac"), "sfx/mine3": (H, "hit18.mp3.flac"),
    "sfx/gather1": (K, "cloth1.ogg"), "sfx/gather2": (K, "cloth3.ogg"),
    "sfx/tree_fall": (RAW + "/", "chop-tree-fall.ogg"),
    "sfx/pickup1": (K, "handleSmallLeather2.ogg"), "sfx/pickup2": (K, "beltHandle1.ogg"),
    "sfx/craft1": (K, "knifeSlice.ogg"), "sfx/craft2": (K, "beltHandle2.ogg"),
    "sfx/build1": (K, "doorClose_1.ogg"), "sfx/build2": (K, "doorClose_3.ogg"),
    "sfx/eat1": (S, "impactsplat07.mp3.flac"), "sfx/eat2": (S, "impactsplat08.mp3.flac"),
    "sfx/drink": (S, "impactsplat03.mp3.flac"),
    "sfx/swing1": (M, "melee sound.wav"), "sfx/swing2": (M, "sword sound.wav"), "sfx/swing3": (K, "drawKnife2.ogg"),
    "sfx/hit1": (H, "hit20.mp3.flac"), "sfx/hit2": (H, "hit07.mp3.flac"), "sfx/hit3": (M, "animal melee sound.wav"),
    "sfx/hurt1": (H, "hit02.mp3.flac"), "sfx/hurt2": (S, "impactsplat04.mp3.flac"),
    "sfx/jump": (K, "cloth4.ogg"), "sfx/land": (F, "Fantozzi-SandL3.ogg"),
    "sfx/ignite": (RAW + "/", "fire-1_0.ogg"),
}
AMB = {"amb/birds": ("park_ambience_birds.wav", 40), "amb/river": ("park_ambience_river.wav", 60),
       "amb/wind": ("park_ambience_wind.wav", 30), "amb/fire": ("fireplace.wav", 0)}
MUSIC = {"music/exploration": "Exploration_0.mp3", "music/harvest_season": "harvestseason_2.mp3",
         "music/ancient_fairytale": "abf.mp3", "music/beautiful_forest": "beautiful_forest_16bit_44.1khz_1.ogg",
         "music/meditation": "v312.ogg"}
SR = 44100

def read(path, ch=1, start=0.0, dur=None):
    cmd = ["ffmpeg", "-v", "error", "-ss", str(start), "-i", path]
    if dur:
        cmd += ["-t", str(dur)]
    cmd += ["-ac", str(ch), "-ar", str(SR), "-f", "f32le", "-"]
    return np.frombuffer(subprocess.run(cmd, capture_output=True, check=True).stdout, dtype=np.float32).copy()

def write(x, out, ch=1, q=4):
    os.makedirs(os.path.dirname(out), exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(ch), "-i", "-",
                    "-c:a", "libvorbis", "-q:a", str(q), out], input=x.astype(np.float32).tobytes(), check=True)

for name, (d, f) in SFX.items():
    x = read(find(d, f))
    nz = np.where(np.abs(x) > 0.01)[0]
    if len(nz):
        x = x[max(0, nz[0] - 200): min(len(x), nz[-1] + 2000)]
    x = x / (np.abs(x).max() + 1e-6) * 0.7
    fade = min(len(x) // 4, 1500)
    x[-fade:] *= np.linspace(1, 0, fade)
    write(x, f"{OUT}/{name}.ogg")

for name, (f, start) in AMB.items():
    L, Fd = 60.0 if "fire" not in name else 25.0, 3.0
    x = read(f"{RAW}/{f}", 1, start, L + Fd + 2.0)
    assert len(x) >= int((L + Fd) * SR), (name, len(x) / SR)
    n, fd = int(L * SR), int(Fd * SR)
    y = x[:n].copy()
    ramp = np.linspace(0, 1, fd)
    y[:fd] = x[:fd] * ramp + x[n:n + fd] * (1 - ramp)
    y = y / (np.abs(y).max() + 1e-6) * 0.6
    write(y, f"{OUT}/{name}.ogg", 1, 2)

os.makedirs(OUT + "/music", exist_ok=True)
for name, f in MUSIC.items():
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", f"{RAW}/{f}", "-ac", "2", "-ar", "44100",
                    "-c:a", "libvorbis", "-q:a", "1", f"{OUT}/{name}.ogg"], check=True)
print("done")
