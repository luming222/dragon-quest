"""Original looping mountain wind, lapping waves and bronze bell for Mirror Lake."""
from pathlib import Path
import wave
import numpy as np

folder = Path(__file__).resolve().parents[1] / 'assets/earth/sound'
rng = np.random.default_rng(4142)
rate = 24000
t = np.arange(rate*12) / rate
phase = t*np.pi/6


def write(name, audio):
    with wave.open(str(folder/(name+'.wav')), 'wb') as stream:
        stream.setparams((1, 2, rate, 0, 'NONE', 'NONE'))
        stream.writeframes((audio/np.abs(audio).max()*23800).astype('<i2').tobytes())


def band(lo, hi):
    f = np.fft.rfftfreq(len(t), 1/rate)
    signal = np.fft.rfft(rng.normal(size=len(t)))
    signal *= (1-np.exp(-(f/lo)**2))*np.exp(-(f/hi)**2)
    audio = np.fft.irfft(signal)
    return audio/audio.std()


wind = band(85, 389)*(.54+.15*np.sin(phase)+.19*np.sin(phase*3))
wind += band(700, 4200)*(.08+.06*np.sin(phase*4+np.cos(phase*2)))
write('ridge_wind', wind)
shore = band(150, 520)*.3+band(480, 3400)*(.45+.32*np.sin(phase*5+np.cos(phase)))
for i in range(240):
    k = rng.integers(len(t))
    u = t[:3800]
    note = np.sin(rng.uniform(1100, 6400)*(u+u*u))*np.exp(-u*42)
    shore[(k+np.arange(len(u))) % len(t)] += note*rng.uniform(.5, 2.6)
write('lapping', shore)
bell = sum(amp*np.sin(t*np.pi*2*freq)*np.exp(-t*decay) for freq,amp,decay in
           [(137,.67,.64),(203.5,.29,.88),(274,1.,.74),(274.6,.45,.83),
            (371,.48,.9),(545,.38,1.24),(751,.2,2.25),(1205,.23,3.1),(1931,.1,5.1)])
write('bell', ((bell+band(280, 2300)*np.exp(-t*73)*.32)*np.minimum(1,t*135))[:rate*7])
