"""Render an original pentatonic loop and combat cues to PCM, using NumPy."""
import wave
from pathlib import Path
import numpy as np

folder = Path(__file__).resolve().parents[1] / "assets" / "earth" / "sound"
folder.mkdir(parents=True, exist_ok=True)
rate = 24000
rng = np.random.default_rng(730)


def save(name, data, gain):
    with wave.open(str(folder / (name + ".wav")), "wb") as out:
        out.setparams((1, 2, rate, 0, "NONE", "NONE"))
        out.writeframes((np.clip(data * gain, -.92, .92) * 32767).astype("<i2").tobytes())


def axis(length):
    return np.arange(round(length*rate)) / rate


def pluck(freq, length, fall):
    t = axis(length)
    signal = np.zeros_like(t)
    for i, amt in enumerate([1, .44, .35, .2, .07, .12], 1):
        signal += amt*np.sin(2*np.pi*freq*i*(1+.00045*i*i)*t)*np.exp(-t*fall*i**.55)
    return signal*np.minimum(1,t*330)*np.minimum(1, (length-t)*8)


def noise(t, smooth):
    x = rng.normal(0, 1, t.shape)
    return np.convolve(x, np.ones(smooth)/np.sqrt(smooth), "same")


t = axis(32)
song = .056*noise(t, 580)*(.78+.22*np.sin(t*np.pi*.25))
for f in [73,110,146.81,220.15]:
    song += .09*np.sin(2*np.pi*f*t)*np.sin(np.pi*t/8)**2
for step, note in enumerate([0,7,12,16,14,7,9,4, -3,4,7,14,9,7,4,2,
                             -5,2,7,9,14,16,19,21, 0,4,7,9,12,9,4,2]):
    for delay, gain in [(0,.26),(.35,.089),(.7,.054),(1.3,.029)]:
        pos = int((step+delay)*rate)
        sound = pluck(146.83*2**(note/12), 3.4, 1.66)
        song[(pos+np.arange(sound.size)) % song.size] += sound*gain
    if step%4==0:
        sound = pluck(73.415*2**(note/12),3,.97)
        song[step*rate:step*rate+len(sound)] += sound*.34
save("pass",song,.35)
for name, pitch, length, grit, gain in [
        ("dash",240,.32,1,.21),("swing",540,.19,1,.16),("fire",146,.68,.9,.24),
        ("water",440,.79,.66,.18),("earth",85,.64,.4,.34),("hurt",122,.36,.5,.26),
        ("step",155,.125,.66,.11)]:
    t = axis(length)
    env = (t/length)*14*np.exp(-7*t/length)
    thud = np.sin(2*np.pi*pitch*np.log(1+6*t)/6)
    save(name, (thud*(1-grit)+noise(t,42)*grit)*env,gain)
for name, f, decay in [("guard",570,8),("clash",854,4),("select",587,6),
                       ("warning",220,5),("deny",165,10),("victory",392,1.4)]:
    t = axis(2.4)
    sound = pluck(f,2.4,decay)+.39*pluck(f*1.504,2.4,decay)
    if name=="clash":
        sound += noise(t,2)*np.exp(-48*t)+pluck(98,2.4,6)
    if name=="victory":
        for i,r in enumerate([1.25,1.5,2.],1):
            start = i*rate//5
            sound[start:] += pluck(f*r,2.4-i*.2,decay)
    save(name,sound,.19 if name=="clash" else .12)
