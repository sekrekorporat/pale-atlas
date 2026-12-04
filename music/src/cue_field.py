"""Cue 'field' — "Saltgrass Downs". Strings + piano ostinato, wide, wind. E aeolian, 4/4, 96 bpm, 32 bars.
Original melody. quiet: piano ostinato, string pad, wind, flute melody.  full: + driving low strings, violins
on the melody, taiko/toms, cymbal swells, plucked basses + bass drum + tambourine (Music B).  voice: ostinato + pad +
wind, wordless choir melody.  Last four bars: the head of the main theme (title cue) on a horn (Music B leitmotif)."""
from palelib import Song, n, ns, orchestrate, solo_takes

S = Song("field", 96, 4, 32, seed=23)
B = 4
CH = ["Em", "C", "G", "D", "Am", "C", "Em", "D",
      "Em", "C", "G", "D", "Am", "C", "D", "Em"]
VO = {"Em": ns("E3 B3 E4 F#4 G4"), "C": ns("C3 G3 C4 D4 E4"), "G": ns("G2 D3 G3 A3 B3"),
      "D": ns("D3 A3 D4 E4 F#4"), "Am": ns("A2 E3 A3 B3 C4")}
MEL = [
    [("B4", 2), ("E5", 1), ("F#5", 1)], [("G5", 3), ("E5", 1)], [("D5", 2), ("B4", 1), ("D5", 1)], [("A4", 4)],
    [("C5", 2), ("B4", 1), ("A4", 1)], [("G4", 2), ("A4", 1), ("B4", 1)], [("B4", 3), ("A4", .5), ("G4", .5)], [("F#4", 4)],
    [("E5", 2), ("F#5", 1), ("G5", 1)], [("A5", 2), ("G5", 1), ("E5", 1)], [("D5", 1.5), ("E5", .5), ("D5", 1), ("B4", 1)],
    [("A4", 2), ("D5", 2)], [("E5", 2), ("D5", 1), ("C5", 1)], [("B4", 1), ("C5", 1), ("D5", 2)],
    [("A4", 1), ("F#4", 1), ("D4", 2)], [("E4", 4)],
]
bars = CH[:8] + CH + CH[8:]

pn = S.track("piano_ost", 0, 0, {"quiet", "full", "voice"}, vol=92, pan=56)
pad = S.track("pad", 1, 49, {"quiet", "full", "voice"}, vol=70, pan=70, vel_scale={"full": 1.15})
wind = S.track("wind", 2, 122, {"quiet", "full", "voice"}, vol=46, pan=64)
fl = S.track("flute", 3, 73, {"quiet"}, vol=90, pan=76)
vn = S.track("violins", 4, 40, {"full"}, vol=100, pan=74, inst="violins")
lo = S.track("low_strings", 5, 48, {"full"}, vol=96, pan=40, inst="strings_spic")
ch = S.track("choir", 6, 52, {"voice"}, vol=104, pan=64)
dr = S.track("perc", 9, 0, {"full"}, vol=92)
tk = S.track("taiko", 7, 116, {"full"}, vol=86, pan=60)

for bar, c in enumerate(bars):
    t = bar * B
    v = VO[c]
    for i, idx in enumerate([0, 1, 2, 3, 4, 3, 2, 1]):
        pn.add(t + i * .5, .45, v[idx], (62 if i in (0, 4) else 50) + (0 if bar >= 4 else -6))
    pad.chord(t, B * .99, [v[1] + 12, v[2] + 12, v[4] + 12], 46)
    if bar % 4 == 0:
        wind.add(t, 4 * B * .98, n("E4") + (bar // 4 % 2) * 7, 50)
    # full: driving low strings in eighths (root/octave), taiko on 1 and the "and" of 2, toms fill every 4th bar
    root = v[0] - 12 if v[0] >= 48 else v[0]
    for i in range(8):
        lo.add(t + i * .5, .4, root + (12 if i in (3, 6) else 0), 70 if i % 2 == 0 else 58)
    if bar >= 8:
        tk.add(t, .6, n("C2"), 76); tk.add(t + 1.5, .6, n("C2"), 60); tk.add(t + 2.5, .4, n("C2"), 54)
        dr.add(t + 1, .2, 42, 34); dr.add(t + 3, .2, 42, 34)
        if bar % 4 == 3:
            for k, p in enumerate([48, 47, 45, 43]):
                dr.add(t + 2 + k * .5, .3, p, 66 + k * 6)
        if bar % 8 == 0:
            dr.add(t, 2, 49, 50)

t0 = 8 * B
for b, seq in enumerate(MEL):
    fl.line(t0 + b * B, seq, vel=78, legato=.92)
    vn.line(t0 + b * B, seq, vel=88, legato=1.0)
    ch.line(t0 + b * B, seq, vel=86, legato=1.0)
# outro: violins/flute hold a high E-B fifth, choir hums the first motif low
fl.line(24 * B, [("B5", 4), ("A5", 2), ("G5", 2), ("F#5", 8), (None, 8), ("E5", 8)], vel=56)
vn.line(24 * B, [("E5", 8), ("D5", 8), ("C5", 8), ("B4", 8)], vel=62, legato=1.0)
ch.line(26 * B, [("B4", 2), ("E5", 1), ("F#5", 1), ("G5", 4), (None, 8), ("E5", 8)], vel=60, legato=1.0)

# Music B (art loop 7) leitmotif: the head of the main theme (cue_title.THEME bars 1-4) moved to E aeolian, in 4/4,
# over the last four bars (Am C D Em): a horn in every stem, the solo voice with it in the voice stem.
HEAD = [("B4", 3), ("E5", 1), ("D5", 2), ("C5", 1), ("B4", 1), ("A4", 3), ("G4", 1), ("F#4", 1), ("E4", 3)]
th = S.track("theme_horn", 12, 60, {"quiet", "full", "voice"}, vol=78, pan=38, inst="horns", vel_scale={"quiet": .85, "voice": .7})
th.line(28 * B, HEAD, vel=66, legato=1.0)
tv = S.track("theme_solo", 13, 53, {"voice"}, vol=90, inst="solo")
tv.line(28 * B, [("B4", 3), ("E5", 1), ("D5", 2), ("C5", 1), ("B4", 1)], vel=72, legato=1.0)
# Music B rhythm section (full stem): plucked basses on 1 and 3, a concert bass drum every other bar, tambourine on
# the backbeats from the theme on. The taiko + spiccato strings keep the eighth-note drive.
bp = S.track("bass_pizz", 14, 32, {"full"}, vol=84, pan=58, inst="basses_pizz")
bd = S.track("bass_drum", 15, 47, {"full"}, vol=80, inst="bassdrum")
for bar, c in enumerate(bars):
    t = bar * B
    r = VO[c][0] - 12 if VO[c][0] >= 43 else VO[c][0]
    bp.add(t, .9, r, 78); bp.add(t + 2, .9, r + 7 if r + 7 <= 50 else r - 5, 64); bp.add(t + 3.5, .4, r, 56)
    if bar >= 8:
        if bar % 2 == 0:
            bd.add(t, 1.5, 36, 70)
        if bar < 28:
            dr.add(t + 1, .2, 54, 38); dr.add(t + 3, .2, 54, 44)

# Music A (art loop 6): full orchestra + choir in the full stem (spiccato low strings drive, horns hold the
# harmony, tutti with the choir on the theme's second half).
orchestrate(S, B, bars, VO, MEL, t0, violins=False)


if __name__ == "__main__":
    import sys
    from palelib import render
    print(render(S, sys.argv[1], sys.argv[2]))
