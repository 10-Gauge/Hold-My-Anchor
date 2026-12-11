"""Cuts, layers and levels the source recordings into the game's sound set.

    python3 tools/build_sounds.py <downloads dir> sounds

Needs numpy and ffmpeg. The downloads dir holds the original files, laid out as:
  bsb/NNNN.ogg     BigSoundBank recordings by number (bigsoundbank.com/UPLOAD/ogg/NNNN.ogg)
  oga/...          the OpenGameArt packs listed in sounds/CREDITS.md, unzipped
                   (seagull wavs in oga/gulls/, grunts in oga/yell/)
  kenney/...       Kenney's Interface Sounds, RPG sounds and jingles, unzipped
  noaa/...         the NOAA humpback clip
Prints the take counts for Sfx.SOUNDS when it's done.
"""
import numpy as np, subprocess, os, sys, json
SR = 44100
D = sys.argv[1].rstrip('/') + '/'
OUT = sys.argv[2]
os.makedirs(OUT, exist_ok=True)

def load(path, ss=0.0, t=None, pitch=1.0, hp=None, lp=None):
    af = []
    if pitch != 1.0:
        af += [f'asetrate={int(SR*pitch)}', f'aresample={SR}']
    if hp: af.append(f'highpass=f={hp}')
    if lp: af.append(f'lowpass=f={lp}')
    cmd = ['ffmpeg', '-v', 'error', '-ss', str(ss)]
    if t: cmd += ['-t', str(t / pitch * 1.0 + 0.0)]
    cmd += ['-i', D + path, '-ac', '1', '-ar', str(SR)]
    if af: cmd += ['-af', ','.join(af)]
    cmd += ['-f', 'f32le', '-']
    x = np.frombuffer(subprocess.run(cmd, capture_output=True, check=True).stdout, np.float32).copy()
    if t: x = x[:int(t * SR)]
    return x

def fade(x, fi=0.003, fo=0.05):
    n = len(x); a = min(int(fi * SR), n // 2); b = min(int(fo * SR), n // 2)
    if a: x[:a] *= np.linspace(0, 1, a)
    if b: x[n - b:] *= np.linspace(1, 0, b) ** 2
    return x

def trim_tail(x, floor_db=-48.0, keep=0.04):
    w = int(0.01 * SR); m = len(x) // w
    if m < 2: return x
    r = np.sqrt((x[:m * w].reshape(m, w) ** 2).mean(1) + 1e-12)
    db = 20 * np.log10(r / r.max())
    loud = np.where(db > floor_db)[0]
    end = min(len(x), (loud[-1] + 1) * w + int(keep * SR))
    return x[:end]

def trim_head(x, floor_db=-40.0, pre=0.01):
    w = int(0.005 * SR); m = len(x) // w
    r = np.sqrt((x[:m * w].reshape(m, w) ** 2).mean(1) + 1e-12)
    db = 20 * np.log10(r / r.max())
    first = np.where(db > floor_db)[0][0]
    return x[max(0, first * w - int(pre * SR)):]

def mix(layers):
    # layers: (array, offset_s, gain_db)
    n = max(int(o * SR) + len(a) for a, o, g in layers)
    y = np.zeros(n, np.float32)
    for a, o, g in layers:
        i = int(o * SR); y[i:i + len(a)] += a * (10 ** (g / 20))
    return y

def active_rms(x):
    w = int(0.05 * SR); m = max(1, len(x) // w)
    r = np.sqrt((x[:m * w].reshape(m, w) ** 2).mean(1) + 1e-12) if len(x) >= w else np.array([np.sqrt((x ** 2).mean())])
    return np.sqrt((r[r > r.max() * 0.1] ** 2).mean())

def norm(x, peak_db=-1.0, target=-16.0):
    # level by loudness of the audible part, then keep peaks under the ceiling
    # with a soft knee so short transients aren't flattened
    x = x * (10 ** (target / 20) / (active_rms(x) + 1e-9))
    ceil = 10 ** (peak_db / 20)
    pk = np.abs(x).max() / ceil
    if pk > 1.4:  # never squash more than ~3 dB; quieter is better than crunchy
        x = x * (1.4 / pk)
    over = np.abs(x) > ceil * 0.7
    if over.any():
        k = ceil * 0.7
        y = x.copy(); a = np.abs(x[over]); s = np.sign(x[over])
        y[over] = s * (k + (ceil - k) * np.tanh((a - k) / (ceil - k)))
        x = y
    return x

def loopify(x, xf=0.6):
    n = int(xf * SR); head = x[:n].copy(); body = x[n:].copy()
    t = np.linspace(0, 1, n)
    body[-n:] = body[-n:] * np.cos(t * np.pi / 2) + head * np.sin(t * np.pi / 2)
    return body

def write(name, x):
    x = np.clip(x, -1, 1).astype(np.float32)
    p = os.path.join(OUT, name + '.ogg')
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-',
                    '-c:a', 'libvorbis', '-q:a', '5', p], input=x.tobytes(), check=True)

manifest = {}
def emit(key, variants, peak=-1.0, tail=True, head=False, loud=-16.0, loop=False):
    for i, v in enumerate(variants, 1):
        if head: v = trim_head(v)
        if tail: v = trim_tail(v)
        write(f'{key}_{i}', norm(v if loop else fade(v), peak, loud))
    manifest[key] = len(variants)

def one(path, ss=0.0, t=None, pitch=1.0, fo=0.05, fi=0.003, **k):
    return fade(load(path, ss, t, pitch, **k), fi, fo)

B = 'bsb/'; O = 'oga/'; K = 'kenney/'
MUD = O + '25-CC0-mud-sfx/mud_%02d.ogg'
SL = O + 'water-splash-slime-sfx/%s.ogg'
WM = O + '100-CC0-wood-metal-SFX/%s.ogg'
KI = K + 'kenney_interfaceSounds/Audio/%s.ogg'
KR = K + 'RPGsounds_Kenney/OGG/%s.ogg'
KJ = K + 'jingleSounds_Kenney/OGG/jingles_%s/jingles_%s.ogg'
GU = O + 'gulls/%s.wav'

# --- digging and the flats -------------------------------------------------------
digs = []
for j, t in enumerate([16.34, 24.44, 28.70, 32.48, 38.92, 45.04, 49.20, 60.62]):
    # soft and wet, not the crunch of a spade in gravel: the top's cut off
    stab = one(B + '1305.ogg', t - 0.03, 0.8, hp=60, lp=2200, fo=0.25)
    wet = one(MUD % [3, 4, 12, 16, 18, 19, 13, 5][j], 0, None, 0.85)
    digs.append(mix([(stab, 0, 0), (wet, 0.02, -7)]))
emit('dig', digs, loud=-18.0)

steps = [one(B + '0495.ogg', t - 0.02, 0.42, fo=0.12, hp=80, lp=1300) for t in [0.44, 1.18, 2.50, 3.88, 4.54, 6.48, 7.06, 7.84]]
steps += [one(MUD % n, 0, None, 1.0, hp=80, lp=2600) for n in (6, 8, 10, 11, 22, 25)]
emit('step_mud', steps, peak=-3.0, loud=-20.0)
deck = [one(B + '1845.ogg', t - 0.02, 0.32, fo=0.12, hp=70) for t in [0.34, 1.60, 2.80, 4.06, 4.70, 5.36]]
deck += [one(B + '0165.ogg', t - 0.02, 0.30, fo=0.12, hp=70) for t in [1.12, 1.74, 2.96, 3.58, 4.20, 4.86]]
emit('step_deck', deck, peak=-3.0)
emit('land_deck', [one(B + '1841.ogg', 0, 1.0, hp=60, fo=0.2), one(B + '1842.ogg', 0, 1.0, hp=60, fo=0.2)], head=True)
emit('land_mud', [mix([(one(B + '1837.ogg', 0, 1.0, hp=60, fo=0.2), 0, -3), (one(MUD % 17), 0.0, 0)]),
                  mix([(one(B + '1838.ogg', 0, 1.0, hp=60, fo=0.2), 0, -3), (one(MUD % 19), 0.0, 0)])], head=True)

emit('pop', [mix([(one(MUD % n, 0, None, 1.15), 0, 0), (one(KR % 'cloth1', 0, 0.3), 0.03, -10)]) for n in (10, 24, 11, 15)])
emit('schlorp', [mix([(one(MUD % a, 0, None, 0.62), 0, 0), (one(SL % b, 0, None, 0.7), 0.15, -5)])
                 for a, b in ((17, 'slime_09'), (19, 'slime_03'), (4, 'slime_05'))])
emit('splash', [one(B + '1519.ogg', 0.1, 1.6, fo=0.5), one(B + '1521.ogg', 0.08, 2.2, fo=0.6),
                one(B + '1520.ogg', 0.08, 2.0, fo=0.6), one(SL % 'splash_05'), one(SL % 'splash_07'), one(SL % 'splash_11')], head=True)
emit('splash_small', [one(B + '%s.ogg' % i, 0.03, 1.0, fo=0.4) for i in ('1529', '1530', '1531')] + [one(SL % 'splash_14'), one(SL % 'splash_15')], head=True)

# --- money ------------------------------------------------------------------------
emit('coin', [one(B + '%s.ogg' % i, 0.02, 0.6, fo=0.2, hp=400) for i in ('0339', '0340', '0341')], head=True)
cash = []
for c in ('handleCoins', 'handleCoins2'):
    bell = one(B + '2531.ogg', 0.12, 1.4, fo=0.8, hp=300)
    cash.append(mix([(one(WM % 'lock_open_01', 0, 0.3, 0.8), 0, -6), (one(KR % c), 0.02, -3), (bell, 0.07, 0)]))
emit('cash', cash)

# --- impacts, chains, the crane and the ramp --------------------------------------
emit('thud', [one(WM % n) for n in ('wood_falling_01', 'wood_falling_03', 'wood_falling_04', 'wood_falling_05', 'wood_slam_03')])
emit('clunk', [one(WM % 'metal_slam_01'), one(WM % 'metal_hit_03', 0, None, 0.85), one(WM % 'metal_hit_01', 0, None, 0.8),
               one(B + '1773.ogg', 0.02, 1.0, fo=0.4), one(B + '1771.ogg', 0.02, 0.8, fo=0.3)], head=True)
emit('chain', [one(B + '0359.ogg', 2.18, 0.9, fo=0.3), one(B + '0359.ogg', 3.26, 0.9, fo=0.3),
               one(B + '0361.ogg', 0.03, 0.75, fo=0.2), one(B + '0361.ogg', 0.75, 0.65, fo=0.2), one(B + '0360.ogg', 0.12, 0.95, fo=0.3)])
emit('groan', [one(B + '3426.ogg', 21.4, 1.6, fo=0.5), one(B + '3426.ogg', 25.0, 1.6, fo=0.5), one(B + '3426.ogg', 28.6, 1.6, fo=0.5),
               one(B + '0616.ogg', 0.04, 1.9, fo=0.5), one(B + '0605.ogg', 0.18, 1.2, fo=0.4)], tail=False)
emit('lever', [one(B + '%s.ogg' % i, 0, 1.4, fo=0.5) for i in ('3061', '3062', '3063')], head=True)
# ramp gear: the motor winds up and drags the ramp round, the drive chain
# rattles through the sprockets and it lands with a heavy clank (~2 s travel)
motor = one(B + '0708.ogg', 5.2, 2.3, 0.75, fi=0.0, fo=0.25, hp=50)
motor[:int(0.2 * SR)] *= np.linspace(0, 1, int(0.2 * SR))
rattle = one(B + '1133.ogg', 2.0, 2.0, 0.8, fo=0.3)
emit('ramp_motor', [mix([(motor, 0, 0), (rattle, 0.1, -10), (one(B + '1772.ogg', 0.05, 1.2, 0.7, fo=0.4), 2.05, 1),
                         (one(WM % 'metal_slam_01', 0, None, 0.7), 2.07, -4)])], tail=False)
emit('winch', [loopify(one(B + '0708.ogg', 12.0, 7.0, 0.8, hp=50, fo=0.0) + 0.3 * one(B + '1133.ogg', 5.0, 7.0, 0.7, fo=0.0))], tail=False, peak=-3, loop=True, loud=-18)

# --- engines ----------------------------------------------------------------------
emit('engine', [loopify(one(B + '2147.ogg', 14.0, 7.0, fo=0.0, hp=40))], tail=False, peak=-3, loop=True, loud=-18)
emit('barge_engine', [loopify(one(B + '0967.ogg', 18.0, 8.0, 0.72, fo=0.0, hp=30))], tail=False, peak=-3, loop=True, loud=-18)
emit('drone', [loopify(one(B + '3546.ogg', 12.0, 5.0, fo=0.0, hp=150))], tail=False, peak=-3, loop=True, loud=-18)

# --- the shotgun ------------------------------------------------------------------
emit('bang', [one(B + '2853.ogg', 0, 1.1, fo=0.4), one(B + '2854.ogg', 0, 1.1, fo=0.4), one(B + '0532.ogg', 1.29, 1.1, fo=0.4)], head=True)
emit('rack', [one(O + 'shotgunsounds/ShotgunSounds/Rack.mp3', 0.55, 0.6, fo=0.1)], head=True)

# --- gulls, the whale ------------------------------------------------------------
emit('squawk', [one(GU % n, fo=0.15, hp=300) for n in ('Seagull_Hit_3', 'Seagull_Hit_4', 'Seagull_Hit_5', 'Seaguall_Hit_1', 'Seagull_Hit_2')], head=True)
emit('gull', [one(GU % 'Seagull_Ambient_1', 0, 2.6, fo=0.4, hp=300)] + [one(GU % n, fo=0.2, hp=300) for n in ('Seagull_Ambient_4', 'Seagull_Ambient_5', 'Seagull_Ambient_6', 'Seagull_Ambient_3')]
     + [one(GU % 'Seagull_Big_Ambient_2', 0.2, 2.6, fo=0.4, hp=300)], head=True)
emit('splat', [one(SL % n, 0, None, 0.9) for n in ('slime_07', 'slime_01', 'slime_04')])
emit('peck', [one(WM % n, 0, None, 1.45, fo=0.05) for n in ('wood_hit_02', 'wood_hit_06', 'wood_hit_04')])
NW = 'noaa/Meno-song-NOAA-PAGroup-13-humpback-clip.mp3'
emit('whale', [one(NW, 6.5, 4.4, hp=70, lp=4000, fo=0.8), one(NW, 17.1, 2.4, hp=70, lp=4000, fo=0.6), one(NW, 30.9, 2.4, hp=70, lp=4000, fo=0.6)], tail=False)

# --- crew --------------------------------------------------------------------------
emit('grunt', [one(O + 'yell/3grunt%d.wav' % i, fo=0.1, hp=90) for i in (1, 3, 4, 5)], head=True)
emit('heal', [mix([(one(B + '0629.ogg', 0.2, 0.6, fo=0.15), 0, 0), (one(KI % 'confirmation_002'), 0.35, -9)]),
              mix([(one(B + '0629.ogg', 3.05, 0.45, fo=0.15), 0, 0), (one(KI % 'confirmation_002'), 0.3, -9)])], head=True)

# --- bells, horns, weather ---------------------------------------------------------
emit('bell', [one(B + '2703.ogg', 0.02, 3.2, fo=1.2)], head=True, tail=False)
emit('horn', [one(B + '3507.ogg', 0, 4.4, fo=0.8)], head=True)
emit('whistle', [one(B + '1105.ogg', 0.08, 1.45, fo=0.25)], head=True)
emit('thunder', [one(B + '3113.ogg', 0.9, 4.0, fo=1.2), one(B + '3114.ogg', 0.5, 8.0, fo=2.0), one(B + '3115.ogg', 0.8, 8.0, fo=2.0)], head=True, tail=False)
emit('rain', [loopify(one(B + '1290.ogg', 10.0, 21.0, fo=0.0, hp=120), 1.0)], tail=False, peak=-3, loop=True, loud=-18)
emit('waves', [loopify(one(B + '1046.ogg', 20.0, 31.0, fo=0.0, hp=50), 1.5)], tail=False, peak=-3, loop=True, loud=-18)

# --- UI ------------------------------------------------------------------------------
emit('click', [one(KI % 'click_003', fo=0.005), one(KI % 'click_005', fo=0.005)], tail=False)
emit('hover', [one(KI % 'tick_004', fo=0.01)], tail=False)
emit('toast', [one(KR % 'bookFlip2', fo=0.1)])
emit('buy', [one(KJ % ('STEEL', 'STEEL10'), fo=0.2)], tail=False)
emit('fanfare', [one(KJ % ('STEEL', 'STEEL02'), fo=0.3)], tail=False)

print(json.dumps(manifest, indent=1))
