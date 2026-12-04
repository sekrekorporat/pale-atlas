"""Song 'kindled' — "Kindled (sung)" (Music B, art loop 7; MUSIC_BRIEF "VOCAL SONGS" 3). The credits song: the main
theme (cue_title.THEME) as a full song, played ONCE on the chapter-end card instead of the looping end cue.
Wordless (sung on a vowel, no lyrics, no voice model). The theme is moved up a fourth to G dorian, so the solo
voice's half of it lies between A4 and A5, close to the two notes the singer really sang (build_voices.py).
3/4, 63 bpm, 64 bars (~3:03 + hall tail). Chord names in this file are the title cue's (D dorian); everything is
written +5 semitones.
Form: 4 bars piano | verse 1 (16): the solo voice sings the theme's first half with the piano, the choir its second
half under a solo descant | verse 2 (16): the same with strings, horns and the choir humming | 4 bars: horn on the
theme head | chorus (16): tutti, palelib.orchestrate (brass, timpani, violins, mixed choir on the theme) + the solo
descant | ending (8): the solo voice alone with the piano, the last chord turns to G major."""
from palelib import Song, n, orchestrate
from cue_title import THEME, VO, ROOT, CH

TR = 5
S = Song("kindled", 63, 3, 64, seed=91)
S.title = "Kindled (sung)"
B = 3
VOg = {k: [p + TR for p in v] + [v[1] + 12 + TR] for k, v in VO.items()}
VOg["Dmaj"] = [n("G3"), n("D4"), n("B4"), n("A4"), n("D5")]  # the last chord: G major
ROOTg = {k: n(v) + TR for k, v in ROOT.items()}
ROOTg["Dmaj"] = n("G2")
TH = [[(n(p) + TR, d) for p, d in seq] for seq in THEME]
bars = CH[:4] + CH + CH + CH[:4] + CH + ["Dm", "Am", "G", "C", "F", "G", "Dmaj", "Dmaj"]
assert len(bars) == 64
V1, V2, INT, CHO, END = 4, 20, 36, 40, 56
D1 = [[("G5", 3)], [("F5", 3)], [("E5", 3)], [("A5", 3)], [("D5", 1), ("F5", 1), ("G5", 1)], [("G5", 3)], [("F5", 2), ("D5", 1)], [("G5", 3)]]
D2 = [[("D5", 3)], [("F5", 3)], [("E5", 2), ("G5", 1)], [("F5", 3)], [("A5", 2), ("F5", 1)], [("G5", 3)], [("F5", 2), ("D5", 1)], [("G5", 3)]]

pa = S.track("piano", 0, 0, {"song"}, vol=92, pan=58, inst="piano")
so = S.track("solo_voice", 1, 53, {"song"}, vol=100, inst="solo", gain=1.0)
ch = S.track("choir_tune", 2, 52, {"song"}, vol=94, inst="choir")
hum = S.track("choir_hum", 3, 52, {"song"}, vol=62, inst="choir")
vc = S.track("celli", 4, 42, {"song"}, vol=66, pan=42, inst="celli")
st = S.track("strings", 5, 48, {"song"}, vol=74, pan=76, inst="strings")
hn = S.track("horns_soft", 6, 60, {"song"}, vol=64, pan=40, inst="horns")
hs = S.track("horn_solo", 7, 60, {"song"}, vol=84, pan=44, inst="horns")

for bar, c in enumerate(bars):
    t = bar * B
    v = VOg[c]
    cho = CHO <= bar < END
    soft = bar < V1 or bar >= END
    for i, idx in enumerate([0, 1, 2, 3, 2, 1]):
        if soft and i % 2 and bar < END + 6:
            continue
        if bar >= END + 6 and i > 2:
            continue
        pa.add(t + i * .5, 1.2 if i == 0 else .7, v[idx], (46 if soft else 56) + (8 if i == 0 else 0) + (8 if cho else 0))
    if bar >= V1 + 8:
        vc.add(t, B * .98, ROOTg[c] + (12 if ROOTg[c] < 40 else 0), 52 + (8 if cho else 0))
    if V2 <= bar < END:
        st.chord(t, B * .98, [v[1] + 12, v[2] + 12] + ([v[3] + 12] if cho else []), (44 if bar < INT else 52) + (bar % 4) * 3)
    if V2 <= bar < INT:
        hn.chord(t, B * .98, [v[1], v[2]], 44)
        if bar < V2 + 8:
            hum.chord(t, B * .98, [v[1] + 12, v[2]], 38)

for v0 in (V1, V2):
    for k in range(8):
        so.line((v0 + k) * B, TH[k], vel=80 if v0 == V1 else 84, legato=1.0)
        ch.line((v0 + 8 + k) * B, [(p - 12, d) for p, d in TH[8 + k]], vel=78, legato=1.0)
        so.line((v0 + 8 + k) * B, D2[k], vel=76, legato=1.0)
hs.line(INT * B, [(p - 12, d) for seq in TH[:4] for p, d in seq], vel=70, legato=1.0)
orchestrate(S, B, bars, VOg, TH, CHO * B, big_from=0, level=-1.0, stems=("song",))
for k in range(16):
    so.line((CHO + k) * B, (D1 + D2)[k], vel=90, legato=1.0)
# quiet ending: the solo voice alone on the theme's first four bars, then up to the fifth and home; G major
for k in range(4):
    so.line((END + k) * B, TH[k], vel=70, legato=1.0)
so.line((END + 4) * B, [(n("D5"), 3), (n("E5"), 3), (n("D5"), 6)], vel=64, legato=1.0)
pa.chord(63 * B, 3, [n("G2"), n("D3"), n("G3"), n("B3"), n("D4")], 50)

if __name__ == "__main__":
    import sys
    from palelib import render_song
    print(render_song(S, sys.argv[1], sys.argv[2], verbose=True))
