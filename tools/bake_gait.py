"""Retarget Ian Mason's 100STYLE Neutral BVH takes to the Walker's Y-up, +Z rig."""
from pathlib import Path
import sys

import numpy as np


def rotations(angles):
    """Batched intrinsic YXZ, the channel order in the Xsens export."""
    y, x, z = np.radians(angles).T
    cy, cx, cz = np.cos((y, x, z))
    sy, sx, sz = np.sin((y, x, z))
    return np.stack((cy*cz + sx*sy*sz, sx*sy*cz - cy*sz, cx*sy,
                     cx*sz, cx*cz, -sx,
                     sx*cy*sz - sy*cz, sx*cy*cz + sy*sz, cx*cy), 1).reshape(-1, 3, 3)


def skeleton(path):
    hierarchy, motion = path.read_text().split('MOTION')
    frames = np.loadtxt(motion.strip().splitlines()[2:])
    parent = []
    positions = {}
    bases = {}
    column = 3
    for line in hierarchy.splitlines():
        tag, *args = line.split()
        if tag in ('ROOT', 'JOINT', 'End'):
            parent.append(args[0])
        elif tag == '}':
            parent.pop()
        elif tag == 'OFFSET':
            offset = np.array(args, dtype=float)
        elif tag == 'CHANNELS':
            assert args[-3:] == ['Yrotation', 'Xrotation', 'Zrotation']
            local = rotations(frames[:, column:column+3])
            column += 3
            name = parent[-1]
            if name == 'Hips':
                positions[name], bases[name] = frames[:, :3], local
            else:
                p = parent[-2]
                positions[name] = positions[p] + bases[p] @ offset
                bases[name] = bases[p] @ local
    assert column == frames.shape[1]
    return positions, bases


# Straight intervals in the 60 Hz takes. Clock zero is the +X boot's landing.
TAKES = {'FW': (531, 611, 5), 'FR': (518, 566, 3),
         'BR': (4613, 4655, 6), 'SR': (2914, 2957, 16)}
SAMPLES = 48


def cycle(folder, tag):
    start, stop, shift = TAKES[tag]
    positions, bases = skeleton(folder / f'Neutral_{tag}.bvh')
    hips = positions['Hips']
    f = bases['Chest4'][start:stop, :, 2].mean(axis=0)
    align = rotations(np.array([[-np.degrees(np.arctan2(f[0], f[2])), 0, 0]]))[0]
    v = {name: (p - hips) @ align.T for name, p in positions.items()}
    chest = align @ bases['Chest4']
    offset = (hips - hips[start] - np.outer(np.arange(len(hips))-start,
              (hips[stop]-hips[start]) / (stop-start))) @ align.T
    offset[:, 1] = hips[:, 1]
    offset -= offset[start:stop].mean(axis=0)
    offset[:, 0] *= .45 if tag == 'SR' else 1.
    tilt = np.column_stack((np.arcsin(-chest[:, 1, 2]),
                            np.arctan2(chest[:, 0, 2], chest[:, 2, 2]),
                            np.arctan2(chest[:, 1, 0], chest[:, 1, 1])))
    tilt -= tilt[start:stop].mean(axis=0)
    pelvis = (v['LeftHip'] - v['RightHip'])[:, 2] / 200
    tracks = [offset * .01, tilt]
    feet, pitches = [], []
    # The costume names its sides by model X, opposite to Xsens.
    for side, sign in [('Right', -1), ('Left', 1)]:
        arm = v[side+'Elbow'] - v[side+'Shoulder']
        fore = v[side+'Wrist'] - v[side+'Elbow']
        pitch = np.arctan2(-arm[:, 2], -arm[:, 1])
        flex = np.arctan2(-fore[:, 2], -fore[:, 1]) - pitch
        tracks.append(np.column_stack((pitch, flex, sign*arm[:, 0]/31.)))
        ankle = v[side+'Ankle']
        toe = v[side+'Toe'] - ankle
        pitches.append(np.arctan2(-toe[:, 1], toe[:, 2]) - np.arctan2(9.7, 19.15))
        y = positions[side+'Ankle'][:, 1]
        feet.append(np.column_stack((ankle[:, 0], y-y[start:stop].min(), ankle[:, 2]))*.01)
    tracks.extend(feet)
    tracks.append(np.column_stack((*pitches, pelvis)))
    raw = np.stack(tracks, axis=1)
    # Crossfade adjacent strides across the splice, then decimate to a shared clock.
    span = stop - start
    t = (np.arange(SAMPLES)*span/SAMPLES + shift + 4) % span - 4
    def sample(t):
        i = np.floor(t).astype(int)
        return raw[i] + (raw[i+1]-raw[i]) * (t-i)[:, None, None]
    mix = np.clip((4-t)/8, 0, 1)[:, None, None]
    keys = sample(start+t)*(1-mix) + sample(stop+t)*mix
    # Center the arm channels; the game's stance supplies the rest angles.
    keys[:, 2:4] -= keys[:, 2:4].mean(axis=0)
    return (np.roll(keys, 1, axis=0)+2*keys+np.roll(keys, -1, axis=0))*.25


if __name__ == '__main__':
    # python tools/bake_gait.py path/to/100STYLE/Neutral
    out = Path(__file__).resolve().parents[1] / 'assets/earth/steps.tres'
    with out.open('w', encoding='ascii', newline='\n') as file:
        print('[gd_resource type="Resource" load_steps=2 format=3]\n', file=file)
        print('[ext_resource type="Script" path="res://scripts/stride_data.gd" id="1"]\n', file=file)
        print('[resource]\nscript = ExtResource("1")', file=file)
        for tag, attr in zip(TAKES, ('walk', 'run', 'back', 'side')):
            data = cycle(Path(sys.argv[1]), tag)
            print(attr + ' = PackedVector3Array(' +
                  ', '.join(str(round(float(x), 5)) for x in data.flat) + ')', file=file)
