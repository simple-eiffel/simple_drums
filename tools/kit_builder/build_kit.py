"""Build a simple_drums sample kit from an SFZ drum kit.

sfizz (the reference SFZ player, built in WSL at ~/src/sfizz) plays every voice of the
kit at several velocities, several times each (so round robins come out), with the
controller settings the spec gives (the hi-hat pedal on controller 4, for instance).
Each hit is cut from the render at its note-on, its tail trimmed where it falls below
-60 dB of its peak, faded over 20 milliseconds, and written as 16-bit stereo WAV. The
kit folder gets kit.txt, which simple_drums reads:

    simple_drums kit 1
    name <kit name>
    credit <author, URL, license>
    rate 44100
    voice <DRUM_VOICE name>
    layer <velocity> <file> <file> ...     (one line per velocity, quietest first)
    alias <DRUM_VOICE name>|<DRUM_VOICE name>   (the first plays the second's samples)

usage (Windows, a Python with mido, numpy, soundfile):
    python build_kit.py <spec.json> <out folder>
"""
import json
import os
import subprocess
import sys

import mido
import numpy as np
import soundfile as sf

SFIZZ = '~/src/sfizz/build/library/bin/sfizz_render'
RATE = 44100
TPQ = 480
TEMPO = 500000              # 120 BPM: 960 ticks a second


def wsl_path(p):
    p = os.path.abspath(p).replace('\\', '/')
    return '/mnt/' + p[0].lower() + p[2:]


def ticks(seconds):
    return int(round(seconds * TPQ * 1e6 / TEMPO))


def main():
    spec_path, out = sys.argv[1], sys.argv[2]
    spec = json.load(open(spec_path, encoding='utf-8'))
    base = os.path.dirname(os.path.abspath(spec_path))
    sfz = os.path.normpath(os.path.join(base, spec['sfz']))
    if spec.get('sfz_edits'):
        # A copy of the program beside it (so its includes still resolve), with text edits
        text = open(sfz, encoding='utf-8').read()
        for old, new in spec['sfz_edits']:
            if text.count(old) != 1:
                sys.exit('edit not found exactly once in %s: %r' % (sfz, old))
            text = text.replace(old, new)
        sfz = os.path.join(os.path.dirname(sfz), 'zz-simple-drums-' + os.path.basename(sfz))
        open(sfz, 'w', encoding='utf-8', newline=chr(10)).write(text)
    os.makedirs(out, exist_ok=True)
    velocities = spec['velocities']
    repeats = spec['round_robins']

    # 1. One MIDI file: every voice, every velocity, every repeat, spaced by its length.
    m = mido.MidiFile(ticks_per_beat=TPQ)
    tr = mido.MidiTrack()
    m.tracks.append(tr)
    tr.append(mido.MetaMessage('set_tempo', tempo=TEMPO, time=0))
    plan = []                  # (voice, velocity, repeat, start seconds, length seconds)
    now = 1.0
    last_tick = 0
    for v in spec['voices']:
        for vel in velocities:
            for r in range(repeats):
                t = ticks(now)
                for cc, value in v.get('controllers', {}).items():
                    tr.append(mido.Message('control_change', channel=9, control=int(cc), value=value, time=max(0, t - last_tick - 1)))
                    last_tick = max(last_tick, t - 1)
                tr.append(mido.Message('note_on', channel=9, note=v['key'], velocity=vel, time=t - last_tick))
                tr.append(mido.Message('note_off', channel=9, note=v['key'], velocity=0, time=ticks(0.1)))
                last_tick = t + ticks(0.1)
                plan.append((v['voice'], vel, r + 1, t * TEMPO / 1e6 / TPQ, v['seconds']))
                now += v['seconds'] + spec.get('gap_seconds', 0.5)
    tr.append(mido.MetaMessage('end_of_track', time=ticks(now + 1.0) - last_tick))
    midi = os.path.join(out, '_render.mid')
    m.save(midi)

    # 2. One render.
    wav = os.path.join(out, '_render.wav')
    cmd = "%s --sfz '%s' --midi '%s' --wav '%s' -s %d --use-eot" % (SFIZZ, wsl_path(sfz), wsl_path(midi), wsl_path(wav), RATE)
    r = subprocess.run(['wsl.exe', '-e', 'bash', '-lc', cmd], capture_output=True, text=True)
    if r.returncode != 0 or not os.path.exists(wav):
        sys.exit('sfizz failed: ' + r.stdout[-500:] + r.stderr[-500:])
    audio, rate = sf.read(wav, dtype='float32', always_2d=True)
    assert rate == RATE

    # 3. Cut, trim, fade, write.
    gain = spec.get('gain', 1.0)
    layers = {}
    total = 0
    for voice, vel, rr, start, length in plan:
        a = int(round(start * RATE))
        x = audio[a:a + int(length * RATE)] * gain
        env = np.abs(x).max(axis=1)
        peak = env.max()
        if peak <= 1e-5:
            sys.exit('silent: %s velocity %d' % (voice, vel))
        loud = np.nonzero(env > peak * 1e-3)[0]          # -60 dB
        end = min(len(x), loud[-1] + int(0.02 * RATE) + 1)
        x = x[:end].copy()
        fade = min(int(0.02 * RATE), len(x))
        x[-fade:] *= np.linspace(1.0, 0.0, fade)[:, None]
        name = '%s_v%03d_r%d.wav' % (voice.lower().replace(' ', '_').replace('-', '_'), vel, rr)
        sf.write(os.path.join(out, name), np.clip(x, -1.0, 1.0), RATE, subtype='PCM_16')
        total += os.path.getsize(os.path.join(out, name))
        layers.setdefault(voice, {}).setdefault(vel, []).append(name)

    # 4. The manifest.
    lines = ['simple_drums kit 1', 'name ' + spec['name'], 'credit ' + spec['credit'], 'rate %d' % RATE]
    for v in spec['voices']:
        if v['voice'] in layers:
            lines.append('voice ' + v['voice'])
            for vel in sorted(layers[v['voice']]):
                lines.append('layer %d %s' % (vel, ' '.join(layers[v['voice']][vel])))
            layers.pop(v['voice'])
    for a, b in spec.get('aliases', {}).items():
        lines.append('alias %s|%s' % (a, b))
    open(os.path.join(out, 'kit.txt'), 'w', encoding='utf-8', newline='\n').write('\n'.join(lines) + '\n')
    os.remove(wav)
    os.remove(midi)
    print('kit written to %s: %d samples, %.1f MB, peak level %.3f' % (out, len(plan), total / 1e6, float(np.abs(audio).max()) * gain))


main()
