"""Spike S10: which recorded drum kit should simple_drums play scores through?

Renders real Groove MIDI Dataset performances (Roland TD-11) through three openly
licensed multisampled kits with sfizz (the reference SFZ player, built from source in
WSL at ~/src/sfizz), beside the TD-11's own recorded audio, loudness-matched, so Larry
can choose by ear.

usage (Windows, the scratchpad venv that has mido):
    python render_compare.py <kits folder> <pairs folder> <out folder>
"""
import os
import subprocess
import sys

import mido
import numpy as np
import soundfile as sf

KITS, PAIRS, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
os.makedirs(OUT, exist_ok=True)
SFIZZ = '~/src/sfizz/build/library/bin/sfizz_render'
RATE = 44100

# Roland TD-11 keys that mean something else in General MIDI (magenta.tensorflow.org/datasets/groove)
TD_TO_GM = {22: 42, 26: 46, 58: 43, 55: 49, 52: 57}

# What each kit needs on top of that (from each kit's keymap file); None drops the note.
KIT_REMAP = {
    'virtuosity': {45: 50, 43: 41, 57: 49, 59: 51},
    'big_rusty': {48: 47},
    'muldjord': {45: 47, 43: 41, 40: 37, 37: 38, 44: None},
}


def wsl_path(p):
    p = os.path.abspath(p).replace('\\', '/')
    return '/mnt/' + p[0].lower() + p[2:]


def remapped_midi(src, kit, dst):
    m = mido.MidiFile(src)
    extra = KIT_REMAP[kit]
    for tr in m.tracks:
        carry = 0
        out = []
        for msg in tr:
            if msg.type in ('note_on', 'note_off'):
                k = TD_TO_GM.get(msg.note, msg.note)
                if k in extra:
                    k = extra[k]
                if k is None:
                    carry += msg.time
                    continue
                msg = msg.copy(note=k, time=msg.time + carry)
            elif carry:
                msg = msg.copy(time=msg.time + carry)
            carry = 0
            out.append(msg)
        tr[:] = out
    m.save(dst)


def render(sfz, midi, wav):
    cmd = "%s --sfz '%s' --midi '%s' --wav '%s' -s %d --use-eot" % (SFIZZ, wsl_path(sfz), wsl_path(midi), wsl_path(wav), RATE)
    r = subprocess.run(['wsl.exe', '-e', 'bash', '-lc', cmd], capture_output=True, text=True)
    if r.returncode != 0 or not os.path.exists(wav):
        raise RuntimeError('sfizz failed on %s: %s %s' % (sfz, r.stdout[-400:], r.stderr[-400:]))


def read(wav):
    x, rate = sf.read(wav, always_2d=True)
    assert rate == RATE, (wav, rate)
    if x.shape[1] == 1:
        x = np.repeat(x, 2, axis=1)
    return x[:, :2]


def pan(x, p):
    """p from -1 (left) to 1 (right), constant power."""
    mono = x.mean(axis=1)
    a = (p + 1) * np.pi / 4
    return np.stack([mono * np.cos(a), mono * np.sin(a)], axis=1) * np.sqrt(2)


def muldjord_mix(midi, tmp):
    base = os.path.join(KITS, 'DrumGizmo.MuldjordKit', 'DrumGizmo', 'MuldjordKit', 'Multi')
    # README: ambience and overheads hard left/right, toms left to right, hi-hat a bit left, ride a bit right
    mics = {'Ambience left': -1.0, 'Ambience right': 1.0, 'Overhead left': -1.0, 'Overhead right': 1.0,
            'Kickdrum left': 0.0, 'Kickdrum right': 0.0, 'Snare top': 0.0, 'Snare bottom': 0.0,
            'Hihat': -0.35, 'Ride left': 0.35, 'Ride right': 0.35,
            'Rack tom 1': -0.3, 'Rack tom 2': -0.1, 'Rack tom 3': 0.1, 'Floor tom': 0.3}
    total = None
    for name, p in mics.items():
        wav = os.path.join(tmp, 'mul_%s.wav' % name.replace(' ', '_'))
        render(os.path.join(base, name + '.sfz'), midi, wav)
        x = pan(read(wav), p)
        if total is None:
            total = x
        else:
            n = max(len(total), len(x))
            total = np.pad(total, ((0, n - len(total)), (0, 0))) + np.pad(x, ((0, n - len(x)), (0, 0)))
    return total


def loudness_match(x, target_rms=0.08):
    rms = np.sqrt(np.mean(x ** 2)) or 1.0
    y = x * (target_rms / rms)
    peak = np.abs(y).max()
    if peak > 0.98:
        y = y * (0.98 / peak)
    return y


def main():
    tmp = os.path.join(OUT, 'tmp')
    os.makedirs(tmp, exist_ok=True)
    # Big Rusty in e-kit mode: the TD-11 sends the hi-hat pedal on controller 4, e-kit direction
    rusty = os.path.join(KITS, 'karoryfer.big-rusty-drums', 'Programs')
    s = open(os.path.join(rusty, '01-full.sfz'), encoding='utf-8').read()
    s = s.replace('#include "mappings/hihat_14/hihat_cc_ranges_kb.sfz"\n#define $ht_lo_hi_init 127',
                  '//#include "mappings/hihat_14/hihat_cc_ranges_kb.sfz"\n//#define $ht_lo_hi_init 127')
    s = s.replace('//#include "mappings/hihat_14/hihat_cc_ranges_ekit.sfz"\n//#define $ht_lo_hi_init 0',
                  '#include "mappings/hihat_14/hihat_cc_ranges_ekit.sfz"\n#define $ht_lo_hi_init 0')
    assert 'hihat_cc_ranges_ekit.sfz"\n#define $ht_lo_hi_init 0' in s
    rusty_sfz = os.path.join(rusty, 'zz-full-ekit-simple-drums-spike.sfz')
    open(rusty_sfz, 'w', encoding='utf-8', newline='\n').write(s)
    virt_sfz = os.path.join(KITS, 'virtuosity_drums', 'Programs', '02-full-kit.sfz')

    for stem in sorted(n[:-4] for n in os.listdir(PAIRS) if n.endswith('.mid')):
        src = os.path.join(PAIRS, stem + '.mid')
        orig = read(os.path.join(PAIRS, stem + '.wav')) if os.path.exists(os.path.join(PAIRS, stem + '.wav')) else None
        outs = {}
        if orig is not None:
            outs['0_TD-11_original'] = orig
        for kit, sfz in (('virtuosity', virt_sfz), ('big_rusty', rusty_sfz), ('muldjord', None)):
            midi = os.path.join(tmp, '%s_%s.mid' % (stem, kit))
            remapped_midi(src, kit, midi)
            if kit == 'muldjord':
                outs['3_Muldjord'] = muldjord_mix(midi, tmp)
            else:
                wav = os.path.join(tmp, '%s_%s.wav' % (stem, kit))
                render(sfz, midi, wav)
                outs['1_Virtuosity' if kit == 'virtuosity' else '2_Big_Rusty'] = read(wav)
        for name, x in outs.items():
            target = os.path.join(OUT, '%s__%s.wav' % (stem, name))
            sf.write(target, loudness_match(x), RATE, subtype='PCM_16')
            print(target, '%.1f s' % (len(x) / RATE))


main()
