"""Write the tiny kits the score-render tests use (run from this folder).

Every sample is a constant: the left channel holds +value and the right -value, so a test
can read which sample landed on a frame from the rendered number alone.

tiny_kit:      Kick (layer 64: 1000, 2000; layer 127: 3000, 4000; 100 frames each),
               Hi-hat open (5000, half a second), Hi-hat closed (6000, 100 frames), Snare
               played through Kick (an alias).
tiny_kit_bad:  a kit.txt whose first line is wrong.
"""
import os
import struct
import wave

RATE = 44100


def sample(path, value, frames):
    with wave.open(path, 'wb') as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(struct.pack('<hh', value, -value) * frames)


os.makedirs('tiny_kit', exist_ok=True)
sample('tiny_kit/kick_v064_r1.wav', 1000, 100)
sample('tiny_kit/kick_v064_r2.wav', 2000, 100)
sample('tiny_kit/kick_v127_r1.wav', 3000, 100)
sample('tiny_kit/kick_v127_r2.wav', 4000, 100)
sample('tiny_kit/hh_open.wav', 5000, RATE // 2)
sample('tiny_kit/hh_closed.wav', 6000, 100)
with open('tiny_kit/kit.txt', 'w', newline='\n') as f:
    f.write('simple_drums kit 1\n'
            'name Tiny test kit\n'
            'credit simple_drums tests, MIT\n'
            'rate 44100\n'
            'voice Kick\n'
            'layer 64 kick_v064_r1.wav kick_v064_r2.wav\n'
            'layer 127 kick_v127_r1.wav kick_v127_r2.wav\n'
            'voice Hi-hat open\n'
            'layer 100 hh_open.wav\n'
            'voice Hi-hat closed\n'
            'layer 100 hh_closed.wav\n'
            'alias Snare|Kick\n')
os.makedirs('tiny_kit_bad', exist_ok=True)
with open('tiny_kit_bad/kit.txt', 'w', newline='\n') as f:
    f.write('some other kit\nrate 44100\n')
print('tiny kits written')
