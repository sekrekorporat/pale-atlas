"""Cue 'dungeon' — "The Drowned Belfry". Bells, low choir, dripping pizzicato. C# phrygian, 4/4, 72 bpm, 24 bars.
Original melody. quiet: low drone, bells, pizzicato drips, celesta melody.  full: + low choir chords, tremolo
strings, cello doubling the melody an octave down, timpani/tom swells.  voice: drone + bells + drips, wordless
choir carries the melody."""
import random
from palelib import Song, n, ns, orchestrate, solo_takes, pale_motif

S = Song("dungeon", 72, 4, 24, seed=41)
B = 4
CH = ["C#m", "D", "C#m", "Bm", "A", "D", "F#m", "C#m",
      "C#m", "D", "A", "Bm", "F#m", "D", "D", "C#m"]
VO = {"C#m": ns("C#3 G#3 C#4 E4"), "D": ns("D3 A3 D4 F#4"), "Bm": ns("B2 F#3 B3 D4"),
      "A": ns("A2 E3 A3 C#4"), "F#m": ns("F#2 C#3 F#3 A3")}
MEL = [
    [("G#4", 2), ("A4", 1), ("G#4", 1)], [("F#4", 1.5), ("E4", .5), ("D4", 2)], [("E4", 1), ("G#4", 1), ("C#5", 2)],
    [("B4", 3), (None, 1)], [("C#5", 2), ("D5", 1), ("C#5", 1)], [("A4", 2), ("F#4", 2)],
    [("A4", 1), ("G#4", 1), ("F#4", 1), ("E4", 1)], [("G#4", 4)],
    [("C#5", 2), ("D5", 2)], [("E5", 1.5), ("D5", .5), ("C#5", 1), ("A4", 1)], [("B4", 2), ("C#5", 1), ("E5", 1)],
    [("D5", 3), ("C#5", 1)], [("A4", 2), ("B4", 1), ("A4", 1)], [("F#4", 2), ("D4", 1), ("E4", 1)],
    [("D4", 2), ("E4", 1), ("D4", 1)], [("C#4", 4)],
]
bars = CH[:4] + CH + CH[12:]  # 4 intro + 16 theme + 4 outro = 24
SCALE = ns("C#5 D5 E5 F#5 G#5 A5 B5 C#6")

dr = S.track("drone", 0, 43, {"quiet", "full", "voice"}, vol=74, pan=50)
pad = S.track("pad", 1, 89, {"quiet", "full", "voice"}, vol=58, pan=78, vel_scale={"full": 1.1})
bl = S.track("bells", 2, 14, {"quiet", "full", "voice"}, vol=70, pan=84)
pz = S.track("pizz_drips", 3, 45, {"quiet", "full", "voice"}, vol=72, pan=40)
ce = S.track("celesta", 4, 8, {"quiet", "full"}, vol=88, pan=66, vel_scale={"full": .85})
lc = S.track("low_choir", 5, 52, {"full"}, vol=100, pan=60, gain=3.0)
tr = S.track("tremolo", 6, 44, {"full"}, vol=66, pan=74)
vc = S.track("cello_mel", 7, 42, {"full"}, vol=80, pan=36)
tp = S.track("timpani", 8, 47, {"full"}, vol=74, pan=60)
ch = S.track("choir_mel", 10, 52, {"voice", "full"}, vol=100, pan=64, gain=3.5, vel_scale={"full": .9})
pc = S.track("perc", 9, 0, {"full"}, vol=70)

rng = random.Random(41)
for bar, c in enumerate(bars):
    t = bar * B
    v = VO[c]
    dr.add(t, B * .99, n("C#2"), 50)  # the belfry floor: C# never leaves
    pad.chord(t, B * .99, [v[1] + 12, v[3]], 40)
    if bar % 2 == 0:
        bl.add(t, 3.5, v[3] + 12, 52)
        bl.add(t + 2.5, 1.5, v[2] + 12, 34)
    # drips: 2-3 soft high plucks per bar on off-beats, seeded so every render is the same
    for k in range(rng.choice((2, 2, 3))):
        pos = rng.choice((0.5, 1.25, 1.75, 2.5, 3.0, 3.25, 3.75))
        pz.add(t + pos, .3, rng.choice(SCALE), rng.randint(30, 46))
    # full: low choir (no 3rd in the bass), tremolo strings, timpani on 1 from bar 4, rumble at phrase ends
    lc.chord(t, B * .98, [v[0], v[1]], 50 if 4 <= bar < 20 else 40)
    tr.chord(t, B * .98, [v[2], v[3]], 42 + (bar % 4) * 3)
    if 4 <= bar < 20:
        tp.add(t, .8, n("C#2"), 58)
        if bar % 4 == 3:
            for k in range(6):
                pc.add(t + 2.5 + k * .25, .2, 41, 34 + k * 6)

t0 = 4 * B
for b, seq in enumerate(MEL):
    ce.line(t0 + b * B, seq, vel=70, legato=.9)
    vc.line(t0 + b * B, [(p and n(p) - 12, d) for p, d in seq], vel=66, legato=1.0)
    ch.line(t0 + b * B, seq, vel=82, legato=1.0)
# outro: bells alone toll the b2 -> 1 (D -> C#), choir hums the first motif low
bl.line(20 * B, [("D5", 4), ("C#5", 4), ("D5", 4), ("C#5", 4)], vel=46)
ch.line(20 * B, [("G#3", 2), ("A3", 1), ("G#3", 1), ("E3", 4), (None, 4), ("C#3", 4)], vel=54, legato=1.0)
ce.line(21 * B, [("G#5", 2), ("A5", 1), ("G#5", 1), (None, 4), ("E5", 4)], vel=44)

# Music B (art loop 7) leitmotif: the Pale motif (b2-1, b6-5: D C# A G#). The bells toll it over the two C# minor
# bars of the intro; in the outro the low men answer with it at half speed (full + voice stems).
pm_ = S.track("pale_bells", 12, 14, {"quiet", "full", "voice"}, vol=74, pan=80, inst="bells")
pale_motif(pm_, 0 * B, n("C#5"), vel=58)
pale_motif(pm_, 2 * B, n("C#4"), vel=50)
pl = S.track("pale_men", 13, 52, {"full", "voice"}, vol=80, inst="choir_low")
pale_motif(pl, 22 * B, n("C#3"), vel=60, scale=2.0)

# Music A (art loop 6): the Belfry's full stem gets horns + low brass under the low men's choir; the mixed choir
# takes the theme in its second half (no extra timpani: the C# timpani is already there).
T = orchestrate(S, B, bars, VO, MEL, t0, timp=False, violins=False, level=-1.0)

# Parvez, 4 Dec 18:37 (msg 36898, on this cue): "more choirs/solo opera". The choir now sings the Belfry tune through
# the whole full stem (choir_mel was voice-stem only), the men's drone choir and the tutti choir are louder, and a
# solo soprano takes the second half of the tune over the choir (full + voice stems): at pitch for five bars
# (A4-E5), then an octave above the falling close, so the line climbs to F#5 instead of sinking.
T["choir"].gain += 4.0
so = S.track("solo_voice", 18, 53, {"full", "voice"}, vol=100, pan=64, inst="solo", gain=3.0)
for b, seq in enumerate(MEL):
    if b >= 8:
        up = 12 if b >= 13 else 0
        so.line(t0 + b * B, [(p and n(p) + up, d) for p, d in seq], vel=88, legato=1.0)


S.eq = "equalizer=f=170:t=o:w=1.5:g=-4.5"  # Music A mix: drone basses + men's choir + timpani pile up at 100-250 Hz

if __name__ == "__main__":
    import sys
    from palelib import render
    print(render(S, sys.argv[1], sys.argv[2]))
