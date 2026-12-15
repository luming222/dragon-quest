"""Render the wooden waterwheel loop and two footfall surfaces. Requires NumPy."""
from pathlib import Path
import wave
import numpy as np

out = Path(__file__).resolve().parents[1] / 'assets/earth/sound'
rate = 24000
rng = np.random.default_rng(235)


def write(name, audio):
    with wave.open(str(out / (name+'.wav')), 'wb') as clip:
        clip.setparams((1, 2, rate, 0, 'NONE', 'NONE'))
        clip.writeframes((audio / np.abs(audio).max() * 22400).astype('<i2').tobytes())


def noise(t, center, width):
    bins = np.fft.rfftfreq(t.size, 1/rate)
    spectrum = np.fft.rfft(rng.normal(size=t.size))
    wavelet = np.fft.irfft(spectrum*np.exp(-((bins-center)/width)**2))
    return wavelet/wavelet.std()


t = np.arange(rate//2) / rate
attack = np.minimum(t*310., 1.)
plank = sum(a*np.sin(2*np.pi*f*t)*np.exp(-t*d) for f,a,d in
            [(108,1.,21),(207,.56,29),(334,.38,33),(570,.23,45)])
write('board_step', attack*(plank+noise(t,830,680)*.46*np.exp(-85*t)))
splash = (noise(t,430,315)*.6+noise(t,2140,1540)*.42)*np.exp(-t*12.)
for i in range(26):
    u = np.maximum(0., t-rng.uniform(0.,.26))
    splash += np.sin(rng.uniform(2040,16000)*u*(1.+u*3.))*np.exp(-u*64.)*.33
write('ford_step', attack*splash)

# One loop per rotation. Wrap the tails across the join.
time = np.arange(8*rate) / rate
loop = noise(time,370,312)*.11+noise(time,1950,1510)*.048
for i in range(32):
    start = i*rate//4
    knock = plank*np.exp(-t*7.)*.58 if i%4==0 else 0.
    stroke = knock+np.roll(splash, rng.integers(10,510))*.7
    loop[(start+np.arange(t.size)) % loop.size] += stroke*rng.uniform(.59,1.)*attack
write('mill_turn', loop)
