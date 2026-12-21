"""Render the original Bridge Tycoon score and effects with Python 3."""
import array
import math
import random
import wave
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "assets/audio"
OUT.mkdir(parents=True, exist_ok=True)
R = 22050
sin, tau, exp = math.sin, math.tau, math.exp
random.seed(742)


def render(name, samples, peak=.7):
    gain = peak * 32767 / max(map(abs, samples))
    data = array.array('h', (round(s * gain) for s in samples))
    with wave.open(str(OUT / (name + ".wav")), "wb") as file:
        file.setparams((1, 2, R, 0, 'NONE', ''))
        file.writeframes(data.tobytes())


def tone(buffer, at, freq, gain, decay, attack=.005, color=.22, bend=0):
    start = int(at * R)
    for i in range(int(R * decay * 5)):
        t = i / R
        p = tau * (freq * t + bend * (1 - exp(-t * 15)))
        body = sin(p) + color * (sin(2.003*p) + .36*sin(3.01*p) + .17*sin(5*p))
        buffer[(start+i) % len(buffer)] += body * gain * min(1, t/attack) * exp(-t/decay)


def noise(buf, at, duration, gain, smooth, decay=0, attack=.004):
    v = 0
    for i in range(int(R * duration)):
        t = i/R
        v += smooth * (random.uniform(-1, 1) - v)
        buf[(int(at*R)+i) % len(buf)] += v * gain * min(1, t/attack, (duration-t)/attack) * exp(-t*decay)


# 32 bars in D major. Soft felt keys, bowed bass and a high answering motif.
beat = .75
score = [0.] * (96 * R)
chords = [(38,57,61,64,66), (33,57,61,64,71), (35,54,57,62,66), (31,55,59,62,69),
          (40,55,59,62,66), (42,57,61,64,69), (31,55,59,62,66), (33,57,62,64,71)]
motifs = [[(0,74),(1.5,73),(2,69),(3,66)],[(.5,64),(2,69)],[(0,71),(1,69),(1.5,66),(3,62)],[],
          [(0,67),(1,69),(2.5,71)],[(0,73),(2,69),(3.5,64)],[(0,66),(1,62)],[(2,64),(3,61)]]
hz = lambda n: 440 * 2**((n-69)/12)
for bar in range(32):
    section, k = divmod(bar, 8)
    chord = chords[k]
    start = bar * 3
    tone(score, start, hz(chord[0]), .62, .99, .16)
    for j, note in enumerate(chord[1:]):
        tone(score, start+.025*j, hz(note)*.999, .155, 1.12, .32, .055)
    pattern = [[1,3,2,4,3], [2,3,4,2,3], [1,2,4,3,2], [1,3,2]][section]
    for j, note in enumerate(pattern):
        at = start + beat * [0, .51, 1.52, 2.5, 3.51][j]
        tone(score, at, hz(chord[note]), .4 if j==0 else .25, .48, .012)
    if section != 0 or k in (0, 3, 6):
        for offset, note in motifs[(k+4 if section==2 else k)%8]:
            if section==2:
                note = chord[1+(note%4)] + 12
            tone(score, start+beat*offset+.022, hz(note), .39, .59, .018, .125)
    if section in (1, 2):
        for tick in (1, 3):
            noise(score, start+beat*tick, .32, .09, .38, 17)
for delay, gain in [(.375,.12), (.57,.08), (.037,.16)]:
    shift = int(delay*R)
    score = [v + gain*score[i-shift] for i,v in enumerate(score)]
render("valley", score, .64)


def cue(name, seconds, notes, bursts=()):
    buf = [0.] * int(seconds * R)
    for params in notes:
        tone(buf, *params)
    for params in bursts:
        noise(buf, *params)
    render(name, buf)


cue("tap", .14, [(0,640,1,.022,.001,.12,3)])
cue("coin", .52, [(0,988,.7,.062),(.075,1480,.9,.085)])
cue("buy", .92, [(i*.084,f,1,.13) for i,f in enumerate((587,740,880,1175))])
cue("weld", .65, [(0,215,1,.04),(.04,861,.4,.11),(.04,1468,.18,.09)],[(0,.16,1,.65,23)])
cue("wood", .4, [(0,182,1,.068),(.016,355,.43,.048)],[(0,.09,1,.36,35)])
cue("joint", .39, [(0,95,1,.05),(.14,106,.67,.046)],[(0,.07,1,.24,27),(.14,.08,.8,.2,28)])
cue("horn", .6, [(0,349,1,.11,.025,.5),(0,440,.7,.11,.025,.45)])
cue("strain", 1.3, [(i*.074,290+i*21,.6,.11,.02,.23,-4) for i in range(8)],
    [(i*.108,.17,1,.22,14) for i in range(7)])
cue("snap", .72, [(0,111,1,.13,.004,.3,9)],[(0,.44,2,.75,12),(.08,.38,3,.12,11)])
cue("fall", 2.4, [(0,47,1,.45,.023,.55,13),(.23,72,.72,.36,.01,.46,7),
     (.17,327,.34,.29,.007,.62,-6),(.36,488,.28,.26,.013,.35,-7)],
    [(0,2.1,6,.037,2.3)]+[(t,.55,a,.44,8) for t,a in [(0,2.),(.068,.84),(.19,.62),(.38,1.),(.415,.65),(.76,.42)]])
cue("splash", 1.8, [(0,63,1,.21,.03,.24,5)],[(0,1.74,4,.2,2.9,.12),(.17,1.5,1,.87,3.8,.15)])
cue("bird", 1.25, [(i*.208,2130-i*96,1,.077,.03,.06,-46) for i in range(4)])
cue("alert", .9, [(0,587,1,.12),(.15,880,.9,.14)])
for name, smooth in [('river',.094),('rain',.64)]:
    buf = [0.] * (R*8)
    for i in range(16):
        noise(buf, .5*i, 1.6, 1, smooth, 0, .68)
        noise(buf, .5*i, 2, 1.75, .018, 0, .93)
    for i in range(260):
        tone(buf, random.random()*8, random.randint(500,1800), .12,.016,.005,.12, -9)
    render(name, buf)
for name, freq in [('truck',54),('engine',91)]:
    buf = [0.] * (R*4)
    for i in range(len(buf)):
        p = tau*freq*i/R + .7*sin(tau*i/R)
        buf[i] = sin(p)+.68*sin(2*p)+.33*sin(4*p)+.14*sin(7*p)
    for i in range(8):
        noise(buf, i*.5, 1.25, 2, .19, 0, .54)
    render(name, buf)
