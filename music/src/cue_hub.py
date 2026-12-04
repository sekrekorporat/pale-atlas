"""Cue 'hub' — "Thistlecombe". Nylon guitar + recorder, warm but faded. G mixolydian, 6/8 (dotted quarter = 84,
written as quarter = 126, 3 quarter beats per bar), 32 bars. Original melody.
quiet: guitar picking, bass, recorder melody.  full: + frame-drum pulse, strings, harder picking.
voice: guitar + bass, wordless oohs carry the melody, glockenspiel echoes.
Last four bars: the head of the main theme (title cue) on a horn / the solo voice (Music B leitmotif)."""
from palelib import Song, n, ns, orchestrate, solo_takes

S = Song("hub", 126, 3, 32, seed=11)
B = 3
E = 0.5  # one eighth
CH = ["G", "F", "C", "G", "Em", "F", "Csus", "G",
      "C", "G", "Am", "F", "Dm", "F", "C", "G"]
VO = {"G": ns("G2 D3 G3 B3 D4"), "F": ns("F2 C3 F3 A3 C4"), "C": ns("C3 G3 C4 E4 G4"),
      "Em": ns("E2 B2 E3 G3 B3"), "Csus": ns("C3 G3 C4 F4 G4"), "Am": ns("A2 E3 A3 C4 E4"),
      "Dm": ns("D3 A3 D4 F4 A4")}
MEL = [  # (pitch, eighths)
    [("D5", 3), ("B4", 1), ("C5", 1), ("D5", 1)], [("F5", 2), ("E5", 1), ("D5", 2), ("C5", 1)],
    [("E5", 2), ("D5", 1), ("C5", 3)], [("B4", 6)],
    [("G4", 2), ("A4", 1), ("B4", 2), ("D5", 1)], [("C5", 2), ("A4", 1), ("F4", 3)],
    [("G4", 2), ("C5", 1), ("B4", 2), ("A4", 1)], [("G4", 6)],
    [("E5", 2), ("F5", 1), ("G5", 3)], [("F5", 2), ("E5", 1), ("D5", 3)],
    [("C5", 2), ("D5", 1), ("E5", 2), ("C5", 1)], [("A4", 6)],
    [("D5", 2), ("F5", 1), ("E5", 2), ("D5", 1)], [("C5", 3), ("A4", 3)],
    [("G4", 2), ("A4", 1), ("C5", 2), ("B4", 1)], [("G4", 6)],
]
bars = CH[:8] + CH + CH[8:]

gt = S.track("guitar", 0, 24, {"quiet", "full", "voice"}, vol=104, pan=50, vel_scale={"full": 1.12})
bs = S.track("bass", 1, 32, {"quiet", "full", "voice"}, vol=88, pan=64)
rc = S.track("recorder", 2, 74, {"quiet", "full"}, vol=96, pan=74)
st = S.track("strings", 3, 49, {"full"}, vol=80, pan=84)
oo = S.track("oohs", 4, 53, {"voice"}, vol=106, pan=64)
gl = S.track("glock", 5, 9, {"voice"}, vol=60, pan=96)
dr = S.track("drum", 9, 0, {"full"}, vol=90)

for bar, c in enumerate(bars):
    t = bar * B
    v = VO[c]
    for i, idx in enumerate([0, 2, 3, 4, 3, 2]):  # travis-like 6/8 picking
        gt.add(t + i * E, .9 if i == 0 else .55, v[idx], (66 if i in (0, 3) else 52) + (0 if bar >= 8 else -6))
    bs.add(t, 1.4, v[0] - 12 if v[0] >= 43 else v[0], 64)
    bs.add(t + 1.5, 1.4, v[1] - 12 if v[1] >= 43 else v[1], 54)
    st.chord(t, B * .98, [v[2] + 12, v[3] + 12, v[4] + 12], 50 + (bar % 4) * 3)
    # frame-drum style pulse: low tom on 1 and 4, hand-clap-ish rim on 6, tambourine shimmer
    if bar >= 4:
        dr.add(t, .4, 45, 74); dr.add(t + 3 * E, .4, 45, 60)
        dr.add(t + 5 * E, .2, 37, 40)
        dr.add(t + 3 * E, .2, 54, 24)  # one soft tambourine on the second pulse (all-eighths was too hissy)

t0 = 8 * B
for b, seq in enumerate(MEL):
    s2 = [(p, d * E) for p, d in seq]
    rc.line(t0 + b * B, s2, vel=82, legato=.9)
    oo.line(t0 + b * B, s2, vel=88, legato=1.0)
# glockenspiel answers phrase endings in the voice stem (original)
for b, (p1, p2) in {3: ("B5", "D6"), 7: ("G5", "B5"), 11: ("A5", "C6"), 15: ("G5", "D6")}.items():
    gl.line(t0 + b * B + 1.5, [(p1, .5), (p2, 1.0)], vel=56)
# outro bars 25-32: recorder fragment (quiet/full), oohs hold the tonic (voice)
rc.line(24 * B, [("D5", 1.5), ("C5", .5), ("B4", 1), ("A4", 3)], vel=60)
# Music B (art loop 7) leitmotif: the head of the main theme (cue_title.THEME bars 1-2, same notes: D dorian and
# G mixolydian share a scale) at half speed over the last four bars (Dm F C G), on a far horn; in the voice stem
# the solo voice sings it. It hands back to the loop's G.
HEAD = [("A4", 4), ("D5", 2), ("C5", 3), ("B4", 1), ("A4", 2)]
th = S.track("theme_horn", 12, 60, {"quiet", "full"}, vol=74, pan=38, inst="horns", vel_scale={"quiet": .85})
th.line(28 * B, HEAD, vel=64, legato=1.0)
tv = S.track("theme_solo", 13, 53, {"voice"}, vol=92, inst="solo")
tv.line(28 * B, HEAD, vel=74, legato=1.0)
oo.line(26 * B, [("B4", 6), ("D5", 6), ("G4", 6)], vel=60, legato=1.0)

# Music A (art loop 6): the village gets a small orchestra in the full stem: horns under the tune, then low brass,
# timpani, violins above and the choir on the tune's second half (softer than the other cues: this is home).
TH = [[(p, d * E) for p, d in seq] for seq in MEL]
orchestrate(S, B, bars, VO, TH, t0, level=-3.0)


if __name__ == "__main__":
    import sys
    from palelib import render
    print(render(S, sys.argv[1], sys.argv[2]))
