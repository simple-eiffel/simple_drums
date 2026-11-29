"""Spike S9 (simple_drums): name the drum patterns of a song, bar by bar, and draw them.

Question: can a song's drum part be cut into bars and each bar given a teaching name (money beat,
four on the floor, shuffle, jazz ride, one drop, fills...) reliably enough to show a learner the
pattern by name and by picture?

Input: MDB Drums hand annotations (every hit labeled by instrument, every beat numbered in its
bar), so naming is tested without transcription errors. Output, per song: a text report (every
bar, its name and count, merged sections) and a PNG sheet: the song map colored by pattern, and a
card per pattern with its name, count, a step grid and one bar of drum notation.

This is a spike: the rules and drawing are prototypes for the Eiffel views of Phase 2.

Usage: python s9_patterns.py <mdb_drums folder> <output folder>
"""
import os
import sys
import math
from collections import Counter, OrderedDict

import cairo

TICKS = 12          # per beat: 16ths are every 3 ticks, triplets every 4

# instrument labels of MDB Drums (subclass files) -> voice
VOICE_OF = {
    'KD': 'kick',
    'SD': 'snare', 'SDB': 'brush', 'SDF': 'snare', 'SDD': 'snare',
    'SDG': 'ghost', 'SST': 'stick',
    'CHH': 'hihat', 'OHH': 'open', 'PHH': 'foot',
    'RDC': 'ride', 'RDB': 'ride',
    'CRC': 'crash', 'CHC': 'crash', 'SPC': 'crash',
    'HIT': 'tom1', 'MHT': 'tom2', 'HFT': 'floor', 'LFT': 'floor', 'LMT': 'tom2', 'LT': 'floor',
}
# grid rows, top to bottom (the order of a drum chart)
ROWS = [('crash', 'Crash'), ('ride', 'Ride'), ('hihat', 'Hi-hat'), ('open', 'Hi-hat open'),
        ('tom1', 'High tom'), ('tom2', 'Mid tom'), ('snare', 'Snare'), ('ghost', 'Snare ghost'),
        ('stick', 'Side stick'), ('brush', 'Snare brush'), ('floor', 'Floor tom'), ('kick', 'Kick'), ('foot', 'Hi-hat foot')]


# ---------------------------------------------------------------- reading

def read_hits(path):
    hits = []
    for line in open(path, encoding='utf-8'):
        parts = line.split()
        if len(parts) >= 2:
            voice = VOICE_OF.get(parts[1].strip())
            if voice:
                hits.append((float(parts[0]), voice))
    return hits


def read_beats(path):
    beats = []
    for line in open(path, encoding='utf-8'):
        parts = line.split()
        if len(parts) >= 2:
            beats.append((float(parts[0]), int(float(parts[1]))))
    return beats


def beat_position(t, times):
    """Continuous beat index of time t (linear between beats, extrapolated at the ends)."""
    n = len(times)
    if t <= times[0]:
        return (t - times[0]) / (times[1] - times[0])
    if t >= times[-1]:
        return (n - 1) + (t - times[-1]) / (times[-1] - times[-2])
    lo, hi = 0, n - 1
    while hi - lo > 1:
        mid = (lo + hi) // 2
        if times[mid] <= t:
            lo = mid
        else:
            hi = mid
    return lo + (t - times[lo]) / (times[lo + 1] - times[lo])


class Bar:
    def __init__(self, number, start_beat, meter, time):
        self.number = number          # 1-based
        self.start_beat = start_beat  # index into the beat list
        self.meter = meter            # beats in the bar
        self.time = time              # seconds at its downbeat
        self.ticks = {}               # voice -> set of tick positions in the bar (0 .. meter*TICKS-1)
        self.name = ''
        self.detail = ''
        self.modifiers = []
        self.swing = False
        self.steps = 4                # display steps per beat (4: 16ths, 3: triplets)


def make_bars(hits, beats):
    times = [b[0] for b in beats]
    starts = [i for i, b in enumerate(beats) if b[1] == 1]
    bars = []
    for k, s in enumerate(starts):
        end = starts[k + 1] if k + 1 < len(starts) else len(beats)
        bars.append(Bar(k + 1, s, end - s, times[s]))
    for t, voice in hits:
        p = beat_position(t, times)
        q = round(p * TICKS)                     # snapped to the tick grid
        beat = q // TICKS
        # the bar holding that beat
        for bar in bars:
            if bar.start_beat <= beat < bar.start_beat + bar.meter:
                bar.ticks.setdefault(voice, set()).add(q - bar.start_beat * TICKS)
                break
    return bars


# ---------------------------------------------------------------- naming

def steps_of(bar, voice, per_beat):
    """Display steps (per_beat a beat) holding a hit of `voice'."""
    unit = TICKS // per_beat
    return {round(t / unit) % (bar.meter * per_beat) for t in bar.ticks.get(voice, ())}


def count_text(step, per_beat):
    beat = step // per_beat + 1
    sub = step % per_beat
    if per_beat == 4:
        return str(beat) + ['', 'e', '&', 'a'][sub]
    if per_beat == 3:
        return str(beat) + ['', 'trip', 'let'][sub]
    return str(beat)


def song_swing(bars):
    """Does the song swing? Off-beat notes on the third triplet outnumber those on the straight and."""
    straight = swung = 0
    for bar in bars:
        for voice, ticks in bar.ticks.items():
            for t in ticks:
                straight += t % TICKS == 6
                swung += t % TICKS == 8
    return swung > straight


def name_bar(bar, song_swings=None):
    m = bar.meter
    keeper_voices = ['hihat', 'open', 'ride', 'brush']
    all_ticks = lambda v: bar.ticks.get(v, set())
    if sum(len(all_ticks(v)) for v in keeper_voices) < 4:
        keeper_voices = ['hihat', 'open', 'ride', 'brush', 'snare', 'ghost', 'stick', 'tom1', 'tom2', 'floor', 'kick']
    # swing: off-beat notes on the third triplet rather than the straight "and"
    straight = sum(1 for v in keeper_voices for t in all_ticks(v) if t % TICKS == 6)
    swung = sum(1 for v in keeper_voices for t in all_ticks(v) if t % TICKS == 8)
    bar.swing = swung > straight
    if song_swings is not None and abs(swung - straight) <= 1:
        bar.swing = song_swings          # too few off-beat notes to tell: the song's feel
    per = 3 if bar.swing else 4
    bar.steps = per
    beats = {b * per for b in range(m)}
    ands = {b * per + per // 2 for b in range(m)} if per == 4 else {b * per + 2 for b in range(m)}
    kick = steps_of(bar, 'kick', per)
    snare = steps_of(bar, 'snare', per) | steps_of(bar, 'stick', per)
    ghost = steps_of(bar, 'ghost', per)
    toms = steps_of(bar, 'tom1', per) | steps_of(bar, 'tom2', per) | steps_of(bar, 'floor', per)
    crash = steps_of(bar, 'crash', per)
    hat = steps_of(bar, 'hihat', per) | steps_of(bar, 'open', per)
    opened = steps_of(bar, 'open', per)
    ride = steps_of(bar, 'ride', per)
    brush = steps_of(bar, 'brush', per)
    foot = steps_of(bar, 'foot', per)
    keeper, keeper_name = max([(hat, 'hi-hat'), (ride, 'ride'), (brush, 'brush')], key=lambda kv: len(kv[0]))
    total = m * per

    mods = []
    if 0 in crash:
        mods.append('crash on 1')
    if opened and not bar.swing and opened <= ands and len(opened) < 3:
        mods.append('open hi-hat on ' + ', '.join(count_text(s, per) for s in sorted(opened)))
    if ghost and len(ghost) >= 2:
        mods.append('ghost notes')
    # a fill in the last beat: time-keeping stops, toms or snare carry on
    last = set(range((m - 1) * per, m * per))
    if not (keeper & last) and len((toms | snare) & last) >= 2:
        mods.append('fill on beat ' + str(m))
    bar.modifiers = mods

    kick_text = ', '.join(count_text(s, per) for s in sorted(kick)) or 'none'
    snare_text = ', '.join(count_text(s, per) for s in sorted(snare)) or 'none'
    bar.detail = 'kick ' + kick_text + '; snare ' + snare_text

    if m != 4:
        bar.name = str(m) + '/4 bar'
        return
    if keeper_name == 'brush' and len(brush) >= m:
        bar.name = 'Brush pattern (' + ('swing' if bar.swing else 'straight') + ' time on the snare)'
        if {per, 3 * per} <= foot:
            bar.name += ', hi-hat foot on 2 and 4'
        return
    if len(keeper) <= 2 and len(toms | snare) >= 6:
        dense = len(toms | snare)
        kind = 'triplet' if bar.swing else ('16th-note' if dense >= 10 else '8th-note')
        bar.name = 'Fill (' + kind + ', toms and snare)' if toms else 'Fill (' + kind + ', snare)'
        return
    if not keeper and not snare and not kick:
        bar.name = 'Rest (no drums)'
        return
    # reggae one drop: nothing on 1, kick with snare (or side stick) on 3
    if 0 not in kick and (2 * per) in kick and snare <= {2 * per} and snare:
        bar.name = 'One drop (reggae)'
        return
    if beats <= snare:
        bar.name = 'Motown beat (snare on every beat)'
        return
    if bar.swing and keeper_name == 'ride' and beats <= ride and len(ride & {per + 2, 3 * per + 2}) >= 1:
        bar.name = 'Jazz ride pattern (spang-a-lang)'
        if {per, 3 * per} <= foot:
            bar.name += ', hi-hat foot on 2 and 4'
        return
    if bar.swing and len(keeper) < m and {per, 3 * per} <= foot:
        bar.name = 'Jazz comping (free snare and kick, hi-hat foot on 2 and 4)'
        return
    backbeat = {per, 3 * per} <= snare
    if bar.swing and backbeat:
        bar.name = 'Shuffle (swung, backbeat on 2 and 4)'
        return
    if beats <= kick:
        if len(opened & ands) >= 3:
            bar.name = 'Four on the floor, disco (open hi-hat on the ands)'
        else:
            bar.name = 'Four on the floor'
        return
    if per == 4 and ands <= snare and beats & kick and not backbeat:
        bar.name = 'Punk / polka beat (snare on every and)'
        return
    if per == 4 and snare & {0, 4, 8, 12} == {8} and keeper:
        bar.name = 'Half-time feel (snare on 3)'
        return
    if backbeat:
        eighths = {s for s in range(0, total, 2)}
        if per == 4 and len(keeper) >= 14:
            bar.name = '16th-note groove (' + keeper_name + ' 16ths, backbeat)'
        elif per == 4 and len(keeper & eighths) >= 7:
            bar.name = 'Rock beat, 8th notes ("money beat")'
        elif keeper and keeper <= beats:
            bar.name = 'Quarter-note groove (backbeat)'
        elif keeper:
            bar.name = 'Backbeat groove (' + keeper_name + ' pattern of its own)'
        else:
            bar.name = 'Backbeat, no time-keeping'
        return
    bar.name = 'Groove of its own (no stock name)'


def signature(bar):
    """What makes two bars the same pattern: the name and the hands and feet on the display grid."""
    per = bar.steps
    parts = [bar.name]
    for voice, _ in ROWS:
        parts.append(voice + ':' + ','.join(str(s) for s in sorted(steps_of(bar, voice, per))))
    return '|'.join(parts)


# ---------------------------------------------------------------- drawing

PALETTE = [(0.36, 0.55, 0.90), (0.95, 0.60, 0.20), (0.40, 0.75, 0.45), (0.85, 0.35, 0.40),
           (0.65, 0.45, 0.85), (0.30, 0.75, 0.80), (0.85, 0.75, 0.30), (0.60, 0.60, 0.65),
           (0.90, 0.50, 0.70), (0.50, 0.65, 0.35)]
INK = (0.12, 0.12, 0.14)
FONT = 'Segoe UI'
MUSIC_FONT = 'Segoe UI Symbol'

# drum notation: staff position (0 = bottom line, steps of a half space up) and head kind
STAFF = {'kick': (1, 'note', 'down'), 'floor': (3, 'note', 'up'), 'snare': (5, 'note', 'up'),
         'ghost': (5, 'ghost', 'up'), 'stick': (5, 'x', 'up'), 'brush': (5, 'slash', 'up'), 'tom2': (6, 'note', 'up'),
         'tom1': (7, 'note', 'up'), 'ride': (8, 'x', 'up'), 'hihat': (9, 'x', 'up'),
         'open': (9, 'xo', 'up'), 'crash': (10, 'x', 'up'), 'foot': (-1, 'x', 'down')}


def text(c, x, y, s, size, bold=False, color=INK, family=FONT):
    c.select_font_face(family, cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD if bold else cairo.FONT_WEIGHT_NORMAL)
    c.set_font_size(size)
    c.set_source_rgb(*color)
    c.move_to(x, y)
    c.show_text(s)
    return c.text_extents(s).x_advance


def draw_grid(c, bar, x, y, cell):
    per = bar.steps
    n = bar.meter * per
    rows = [(v, label) for v, label in ROWS if steps_of(bar, v, per)]
    label_w = 92
    # count line
    for s in range(n):
        cx = x + label_w + s * cell + cell / 2
        t = count_text(s, per)
        bold = s % per == 0
        size = 11 if bold else 9
        w = text(c, 0, 0, '', size)  # select font
        c.select_font_face(FONT, cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD if bold else cairo.FONT_WEIGHT_NORMAL)
        c.set_font_size(size)
        tw = c.text_extents(t).x_advance
        text(c, cx - tw / 2, y + 11, t, size, bold, (0.25, 0.25, 0.3) if bold else (0.5, 0.5, 0.55))
    y0 = y + 16
    for r, (voice, label) in enumerate(rows):
        ry = y0 + r * cell
        text(c, x, ry + cell * 0.7, label, 10, color=(0.3, 0.3, 0.35))
        hit = steps_of(bar, voice, per)
        for s in range(n):
            cx = x + label_w + s * cell
            if s % per == 0:
                c.set_source_rgb(0.86, 0.87, 0.90)
            else:
                c.set_source_rgb(0.93, 0.94, 0.96)
            c.rectangle(cx + 1, ry + 1, cell - 2, cell - 2)
            c.fill()
            if s in hit:
                c.set_source_rgb(*((0.55, 0.55, 0.6) if voice == 'ghost' else (0.15, 0.35, 0.75) if voice in ('kick', 'foot') else (0.85, 0.30, 0.25) if voice in ('snare', 'stick', 'tom1', 'tom2', 'floor') else (0.95, 0.60, 0.15)))
                c.arc(cx + cell / 2, ry + cell / 2, cell * 0.33, 0, 2 * math.pi)
                c.fill()
    return y0 + len(rows) * cell


def draw_notation(c, bar, x, y, width):
    """One bar of drum notation: hands stems up, feet stems down, beamed by beat."""
    per = bar.steps
    n = bar.meter * per
    gap = 7.0                      # space between staff lines
    bottom = y + 4 * gap + 26      # y of the bottom line
    pos_y = lambda p: bottom - p * gap / 2
    left = x + 34
    right = x + width - 10
    c.set_source_rgb(*INK)
    c.set_line_width(1)
    for i in range(5):
        c.move_to(x, pos_y(2 * i))
        c.line_to(right, pos_y(2 * i))
    c.stroke()
    for bx in (x, right):
        c.move_to(bx, pos_y(0))
        c.line_to(bx, pos_y(8))
    c.stroke()
    # percussion clef: two thick bars
    c.rectangle(x + 8, pos_y(6), 3, gap * 2)
    c.rectangle(x + 14, pos_y(6), 3, gap * 2)
    c.fill()
    step_w = (right - left) / n
    sx = lambda s: left + s * step_w + step_w * 0.3
    for layer in ('up', 'down'):
        voices = [v for v, (p, k, d) in STAFF.items() if d == layer]
        for b in range(bar.meter):
            notes = []   # (step, [positions and kinds])
            for s in range(b * per, (b + 1) * per):
                heads = [(STAFF[v][0], STAFF[v][1]) for v in voices if s in steps_of(bar, v, per)]
                if heads:
                    notes.append((s, heads))
            if not notes:
                if layer == 'up':
                    text(c, sx(b * per), pos_y(4) + 6, '\U0001D13D', 20, family=MUSIC_FONT)   # quarter rest
                continue
            # duration of each note: to the next note in the beat, or the beat's end
            stems = []
            for i, (s, heads) in enumerate(notes):
                nxt = notes[i + 1][0] if i + 1 < len(notes) else (b + 1) * per
                dur = nxt - s                    # in display steps
                hx = sx(s)
                for p, kind in heads:
                    hy = pos_y(p)
                    if p > 8 or p < 0:          # ledger lines
                        for lp in (range(10, p + 1, 2) if p > 8 else range(-2, p - 1, -2)):
                            c.move_to(hx - 6, pos_y(lp))
                            c.line_to(hx + 6, pos_y(lp))
                            c.stroke()
                    if kind == 'slash':
                        c.set_line_width(2.2)
                        c.move_to(hx - 4, hy + 4); c.line_to(hx + 4, hy - 4)
                        c.stroke()
                        c.set_line_width(1)
                    elif kind in ('x', 'xo'):
                        c.set_line_width(1.6)
                        c.move_to(hx - 3.5, hy - 3.5); c.line_to(hx + 3.5, hy + 3.5)
                        c.move_to(hx - 3.5, hy + 3.5); c.line_to(hx + 3.5, hy - 3.5)
                        c.stroke()
                        if kind == 'xo':
                            c.arc(hx, pos_y(12), 3, 0, 2 * math.pi)
                            c.stroke()
                        c.set_line_width(1)
                    else:
                        c.save()
                        c.translate(hx, hy)
                        c.scale(1.25, 0.95)
                        c.arc(0, 0, 3.4, 0, 2 * math.pi)
                        c.restore()
                        c.fill()
                        if kind == 'ghost':
                            text(c, hx - 9, hy + 4, '(', 11)
                            text(c, hx + 5, hy + 4, ')', 11)
                tops = [pos_y(p) for p, _ in heads]
                if layer == 'up':
                    stem_x, y1, y2 = hx + 4, max(tops), min(min(tops), pos_y(10)) - 24
                else:
                    stem_x, y1, y2 = hx - 4, min(tops), max(max(tops), pos_y(0)) + 24
                c.move_to(stem_x, y1)
                c.line_to(stem_x, y2)
                c.stroke()
                stems.append((stem_x, y2, dur))
            # a lone note holding the whole beat is a quarter note: no beam
            if len(stems) == 1 and stems[0][2] == per and notes[0][0] == b * per:
                continue
            # leading rest when the beat starts empty
            if notes[0][0] != b * per and layer == 'up':
                lead = notes[0][0] - b * per
                glyph = '\U0001D13F' if (per == 4 and lead == 1) else '\U0001D13E'
                text(c, sx(b * per) - 2, pos_y(4) + 5, glyph, 18, family=MUSIC_FONT)
            direction = 1 if layer == 'up' else -1
            if len(stems) >= 2:
                c.set_line_width(3)
                c.move_to(stems[0][0], stems[0][1])
                c.line_to(stems[-1][0], stems[-1][1])
                c.stroke()
                # second beam where notes are 16ths
                if per == 4:
                    for i, (stx, sty, dur) in enumerate(stems):
                        if dur == 1:
                            to = stems[i + 1][0] if i + 1 < len(stems) else stx - step_w * 0.5
                            c.move_to(stx, sty + 5 * direction)
                            c.line_to(to, sty + 5 * direction)
                            c.stroke()
                c.set_line_width(1)
            else:
                stx, sty, dur = stems[0]
                c.set_line_width(1.5)
                c.move_to(stx, sty)
                c.curve_to(stx + 7, sty + 8 * direction, stx + 9, sty + 14 * direction, stx + 4, sty + 20 * direction)
                c.stroke()
                c.set_line_width(1)
            if per == 3 and layer == 'up' and len(stems) == 3:
                text(c, (stems[0][0] + stems[-1][0]) / 2 - 3, stems[0][1] - 4, '3', 10, True)
    if bar.swing:
        text(c, right - 40, y + 10, 'Swing', 11, True)
    return pos_y(-4) + 10


def difference(main, other):
    """How `other' differs from `main', in counts: 'kick adds 4let; snare drops 2'."""
    if main.steps != other.steps:
        return 'swung' if other.swing else 'straight'
    per = main.steps
    out = []
    for voice, label in ROWS:
        a, b = steps_of(main, voice, per), steps_of(other, voice, per)
        if b - a:
            out.append(label.lower() + ' adds ' + ', '.join(count_text(x, per) for x in sorted(b - a)))
        if a - b:
            out.append(label.lower() + ' drops ' + ', '.join(count_text(x, per) for x in sorted(a - b)))
    return '; '.join(out) or 'same'


def sections_of(bars):
    out = []
    for bar in bars:
        if out and out[-1][2] == bar.name:
            out[-1][1] = bar.number
        else:
            out.append([bar.number, bar.number, bar.name])
    return out


def draw_sheet(song, bars, patterns, colors, path):
    card_w, width = 560, 1180
    cards = list(patterns.items())[:8]
    heights = []
    for key, (bar, numbers, variations) in cards:
        per = bar.steps
        rows = len([v for v, _ in ROWS if steps_of(bar, v, per)])
        heights.append(118 + 16 + rows * 18 + 40 + 14 * min(4, len(variations)) + (14 if variations else 0))
    col_h = [0, 0]
    place = []
    for h in heights:
        k = 0 if col_h[0] <= col_h[1] else 1
        place.append((k, col_h[k]))
        col_h[k] += h + 14
    height = 150 + max(col_h) + 20
    surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, width, int(height))
    c = cairo.Context(surface)
    c.set_source_rgb(0.98, 0.98, 0.99)
    c.paint()
    text(c, 24, 38, song, 24, True)
    text(c, 24, 60, str(len(bars)) + ' bars; ' + str(len(patterns)) + ' distinct patterns; colors show where each one plays', 12, color=(0.4, 0.4, 0.45))
    # map: one block per bar
    mx, my, mw = 24, 76, width - 48
    bw = mw / max(1, len(bars))
    for bar in bars:
        c.set_source_rgb(*colors.get(bar.name, (0.8, 0.8, 0.8)))
        c.rectangle(mx + (bar.number - 1) * bw, my, max(1, bw - 1), 26)
        c.fill()
    for b in range(0, len(bars), 8):
        text(c, mx + b * bw, my + 40, str(b + 1), 9, color=(0.45, 0.45, 0.5))
    # legend
    lx, ly = 24, 134
    for name, color in colors.items():
        c.set_source_rgb(*color)
        c.rectangle(lx, ly - 9, 10, 10)
        c.fill()
        w = text(c, lx + 14, ly, name, 10)
        lx += w + 30
        if lx > width - 250:
            lx, ly = 24, ly + 15
    top = ly + 16
    for index, ((key, (bar, numbers, variations)), (k, oy)) in enumerate(zip(cards, place)):
        x0 = 24 + k * (card_w + 36)
        y0 = top + oy
        c.set_source_rgb(1, 1, 1)
        c.rectangle(x0 - 8, y0 - 4, card_w + 16, heights[index])
        c.fill()
        c.set_source_rgb(*colors.get(bar.name, (0.8, 0.8, 0.8)))
        c.rectangle(x0 - 8, y0 - 4, 5, heights[index])
        c.fill()
        title = bar.name
        text(c, x0, y0 + 16, title, 14, True)
        sub = bar.detail + ('; ' + '; '.join(bar.modifiers) if bar.modifiers else '')
        text(c, x0, y0 + 32, sub[:95], 10, color=(0.35, 0.35, 0.4))
        where = 'bars ' + compress(numbers)
        text(c, x0, y0 + 46, (str(len(numbers)) + ' times: ' + where)[:100], 10, color=(0.35, 0.35, 0.4))
        ny = draw_notation(c, bar, x0, y0 + 52, card_w)
        gy = draw_grid(c, bar, x0, ny, 18)
        if variations:
            text(c, x0, gy + 16, 'Variations of it:', 10, True, (0.3, 0.3, 0.35))
            for i, (what, where) in enumerate(variations[:4]):
                text(c, x0 + 8, gy + 30 + i * 14, ('bars ' + compress(where) + ': ' + what)[:100], 10, color=(0.35, 0.35, 0.4))
    surface.write_to_png(path)


def compress(numbers):
    out, start, prev = [], None, None
    for n in numbers:
        if start is None:
            start = prev = n
        elif n == prev + 1:
            prev = n
        else:
            out.append(str(start) if start == prev else str(start) + '-' + str(prev))
            start = prev = n
    if start is not None:
        out.append(str(start) if start == prev else str(start) + '-' + str(prev))
    return ', '.join(out)


# ---------------------------------------------------------------- main

def main():
    root, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    summary = []
    for name in sorted(os.listdir(os.path.join(root, 'annotations', 'beats'))):
        song = name.replace('MusicDelta_', '').replace('_MIX.beats', '')
        base = name.replace('.beats', '')
        hits = read_hits(os.path.join(root, 'annotations', 'subclass', name.replace('_MIX.beats', '') + '_subclass.txt'))
        beats = read_beats(os.path.join(root, 'annotations', 'beats', name))
        if len(beats) < 8 or not hits:
            continue
        bars = make_bars(hits, beats)
        swings = song_swing(bars)
        for bar in bars:
            name_bar(bar, swings)
        names = Counter(bar.name for bar in bars)
        colors = OrderedDict()
        for i, (n, _) in enumerate(names.most_common()):
            colors[n] = PALETTE[i % len(PALETTE)]
        forms = OrderedDict()
        for bar in bars:
            key = signature(bar)
            if key not in forms:
                forms[key] = (bar, [])
            forms[key][1].append(bar.number)
        # one card per name: its most common form, the other forms as variations
        patterns = OrderedDict()
        for key, (bar, numbers) in sorted(forms.items(), key=lambda kv: -len(kv[1][1])):
            if bar.name not in patterns:
                patterns[bar.name] = (bar, list(numbers), [])
            else:
                main = patterns[bar.name][0]
                patterns[bar.name][1].extend(numbers)
                patterns[bar.name][2].append((difference(main, bar), numbers))
        for v in patterns.values():
            v[1].sort()
        with open(os.path.join(out, song + '.txt'), 'w', encoding='utf-8') as f:
            f.write(song + ': ' + str(len(bars)) + ' bars\n\nSections:\n')
            for a, b, n in sections_of(bars):
                f.write('  bars ' + (str(a) if a == b else str(a) + '-' + str(b)) + ': ' + n + '\n')
            f.write('\nBars:\n')
            for bar in bars:
                f.write('  %3d  %7.2f s  %-48s %s%s\n' % (bar.number, bar.time, bar.name, bar.detail,
                        ('; ' + '; '.join(bar.modifiers)) if bar.modifiers else ''))
        draw_sheet(song, bars, patterns, colors, os.path.join(out, song + '.png'))
        top = names.most_common(3)
        summary.append((song, len(bars), len(forms), top))
    with open(os.path.join(out, 'SUMMARY.txt'), 'w', encoding='utf-8') as f:
        for song, n, k, top in summary:
            line = '%-12s %3d bars %3d forms  ' % (song, n, k) + '; '.join('%s x%d' % (a, b) for a, b in top)
            f.write(line + '\n')
            print(line)


if __name__ == '__main__':
    main()
