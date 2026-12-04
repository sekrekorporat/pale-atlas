"""Song 'lantern' — "Lantern Hymn" (Music B, art loop 7; MUSIC_BRIEF "VOCAL SONGS" 1). Played ONCE when a waystone is
kindled, over the ducked area cue. Wordless: sung on a vowel, no lyrics and no voice model. The solo line is the two
recorded notes of one singer (build_voices.py) and stays between C5 and A5, at most 4 semitones from a note she sang.
D dorian, 3/4, 66 bpm, 58 bars (~2:38 + hall tail). Original melody; the refrain is the game's main theme
(cue_title.THEME) sung by the choir with a new solo descant above it.
Form: 2 bars harp | V1 8: the solo voice alone with the harp | V2 8: the women's choir answers with the same tune,
the solo joins above for its second half | R1 8: mixed choir on the theme's first half + solo descant, strings,
horns | 4 bars: a solo violin plays the theme head over the harp | V3 8: solo, the choir hums | R2 16: the whole
theme, full orchestra (palelib.orchestrate: brass, timpani, violins) + mixed choir, the solo descant on top |
coda 4: harp echoes the theme head, the voices hold the D."""
from palelib import Song, n, orchestrate
from cue_title import THEME, VO, ROOT, CH

S = Song("lantern", 66, 3, 58, seed=77)
S.title = "Lantern Hymn"
B = 3
VERSE_CH = ["Dm", "F", "C", "G", "F", "C", "Dm", "Am"]
bars = ["Dm", "Dm"] + VERSE_CH * 2 + CH[:8] + ["Dm", "Am", "G", "C"] + VERSE_CH + CH + ["Dm", "G", "Dm", "Dm"]
assert len(bars) == 58
V1, V2, R1, INT, V3, R2, CODA = 2, 10, 18, 26, 30, 38, 54
VERSE = [
    [("D5", 2), ("E5", 1)], [("F5", 1.5), ("E5", .5), ("D5", 1)], [("E5", 2), ("C5", 1)], [("D5", 3)],
    [("F5", 1), ("G5", 1), ("A5", 1)], [("G5", 2), ("E5", 1)], [("F5", 1), ("E5", 1), ("D5", 1)], [("E5", 3)],
]
VERSE3 = VERSE[:4] + [[("F5", 1), ("G5", 1), ("A5", 1)], [("G5", 1.5), ("F5", .5), ("E5", 1)], [("D5", 1), ("C5", 1), ("E5", 1)], [("D5", 3)]]
ANSWER = [[("C5", 3)], [("E5", 3)], [("D5", 2), ("F5", 1)], [("E5", 3)]]  # the solo above the choir, V2 bars 5-8
DESCANT1 = [[("F5", 3)], [("E5", 3)], [("D5", 3)], [("G5", 3)],
            [("C5", 1), ("D5", 1), ("F5", 1)], [("G5", 3)], [("E5", 2), ("C5", 1)], [("D5", 3)]]
DESCANT2 = [[("F5", 3)], [("G5", 3)], [("D5", 2), ("G5", 1)], [("A5", 3)],
            [("G5", 2), ("E5", 1)], [("F5", 3)], [("E5", 2), ("C5", 1)], [("D5", 3)]]

hp = S.track("harp", 0, 46, {"song"}, vol=96, pan=52, inst="harp")
so = S.track("solo_voice", 1, 53, {"song"}, vol=100, inst="solo", gain=1.0)
vc = S.track("celli", 2, 42, {"song"}, vol=66, pan=44, inst="celli")
hum = S.track("choir_hum", 3, 52, {"song"}, vol=64, inst="choir")
ch = S.track("choir_tune", 4, 52, {"song"}, vol=96, inst="choir")
cm = S.track("choir_men", 5, 52, {"song"}, vol=78, inst="choir_low")
st = S.track("strings", 6, 48, {"song"}, vol=74, pan=76, inst="strings")
hn = S.track("horns_soft", 7, 60, {"song"}, vol=62, pan=40, inst="horns")
tp = S.track("timpani", 8, 47, {"song"}, vol=100, inst="timpani", gain=6.0)
gl = S.track("glock", 9, 9, {"song"}, vol=90, pan=84, inst="glock", gain=6.0)
sv = S.track("solo_violin", 10, 40, {"song"}, vol=100, pan=70, inst="solo_violin", gain=3.0)

for bar, c in enumerate(bars):
    t = bar * B
    v = VO[c]
    r1, r2 = R1 <= bar < INT, R2 <= bar < CODA
    ref = r1 or r2
    if bar < 57:
        for i, idx in enumerate([0, 1, 2, 3, 2, 1]):
            hp.add(t + i * .5, 1.2 if i == 0 else .7, v[idx] + (12 if ref and i in (2, 3) else 0),
                   (50 if bar < V1 else 58) + (8 if i == 0 else 0) + (6 if ref else 0))
    root = n(ROOT[c]) + (12 if n(ROOT[c]) < 38 else 0)
    if bar >= V1 + 4:
        vc.add(t, B * .98, root, 50 + (8 if ref else 0))
    if V2 <= bar < R1 or V3 <= bar < R2:
        st.chord(t, B * .98, [v[1] + 12, v[2] + 12], 40)
    if V3 <= bar < R2 or bar >= CODA:
        hum.chord(t, B * .98, [v[1] + 12, v[2]] if bar < CODA else [n("D4"), n("A4")], 40 if bar < CODA else 44 - (bar - CODA) * 6)
    if r1:
        k = bar - R1
        st.chord(t, B * .98, [v[1] + 12, v[2] + 12], 50 + (k % 4) * 4)
        hn.chord(t, B * .98, [v[1], v[2]], 46 + (6 if k >= 4 else 0))
        if k in (0, 4):
            tp.add(t, 1.0, n(ROOT[c]) + (12 if n(ROOT[c]) < 36 else 0), 56 + k * 3)
    if r2:
        st.chord(t, B * .98, [v[1] + 12, v[2] + 12, v[3] + 12], 56 + ((bar - R2) % 4) * 4)

so.line(V1 * B, [x for seq in VERSE for x in seq], vel=78, legato=1.0)
ch.line(V2 * B, [x for seq in VERSE for x in seq], vel=74, legato=1.0)  # the women's choir answers
so.line((V2 + 4) * B, [x for seq in ANSWER for x in seq], vel=76, legato=1.0)
for k, seq in enumerate(THEME[:8]):
    ch.line((R1 + k) * B, seq, vel=82, legato=1.0)
    cm.line((R1 + k) * B, [(n(p) - 12, d) for p, d in seq], vel=70, legato=1.0)
    so.line((R1 + k) * B, DESCANT1[k], vel=84, legato=1.0)
    gl.add((R1 + k) * B, 1.5, n(seq[0][0]) + 12, 40)
sv.line(INT * B, [("A5", 2), ("D6", 1), ("C6", 1.5), ("B5", .5), ("A5", 1), ("G5", 2), ("F5", 1), ("E5", 3)], vel=70, legato=1.0)
so.line(V3 * B, [x for seq in VERSE3 for x in seq], vel=80, legato=1.0)
# last refrain: the whole theme, tutti from its first bar (orchestrate: horns, trombones, tuba, timpani, violins an
# octave above, mixed choir on the theme); the first half's choir is ours, the men an octave under throughout
VO5 = {k: v + [v[1] + 12] for k, v in VO.items()}
TH = [[(p, d) for p, d in seq] for seq in THEME]
orchestrate(S, B, bars, VO5, TH, R2 * B, big_from=0, level=-1.5, stems=("song",))
for k, seq in enumerate(THEME):
    cm.line((R2 + k) * B, [(n(p) - 12, d) for p, d in seq], vel=74, legato=1.0)
    so.line((R2 + k) * B, (DESCANT1 + DESCANT2)[k], vel=88, legato=1.0)
    if k % 2 == 0:
        gl.add((R2 + k) * B, 1.5, n(seq[0][0]) + 12, 44)
# coda: the harp echoes the head of the theme high up, the solo voice holds the D and lets go
hp.line(CODA * B, [("A5", 2), ("D6", 1), ("C6", 1.5), ("B5", .5), ("A5", 1)], vel=50)
so.line(CODA * B, [("D5", 8.5)], vel=70, legato=1.0)
hp.chord(57 * B, 3, [n("D3"), n("A3"), n("D4"), n("F4"), n("A4")], 54)

if __name__ == "__main__":
    import sys
    from palelib import render_song
    print(render_song(S, sys.argv[1], sys.argv[2], verbose=True))
