"""Song 'lament' — "Belfry Lament" (Music B, art loop 7; MUSIC_BRIEF "VOCAL SONGS" 2). Played ONCE when the Drowned
Belfry's water drains, over the ducked dungeon cue: a lament for the ringers who stayed. Wordless (sung on a vowel,
no lyrics, no voice model); the solo line stays between C#5 and A5, at most 4 semitones from a note the singer sang.
C# phrygian, 4/4, 72 bpm, 34 bars (~1:53 + hall tail). Original melody. It opens and closes with the Pale motif on
the bells (palelib.PALE: D C# A G#); its refrain is the head of the dungeon cue's tune (cue_dungeon.MEL bars 1-3) sung
by the choir over the men's drone, under a solo descant.
Form: 2 bars bells + men's drone | V1 8: solo, harp, the basses' C# | R1 4 | V2 8: solo (second verse), the men
hum, celli, tremolo strings | R2 8: the refrain twice, timpani, the descant higher the second time | coda 4."""
from palelib import Song, n, pale_motif
from cue_dungeon import MEL, VO

S = Song("lament", 72, 4, 34, seed=83)
S.title = "Belfry Lament"
B = 4
VERSE_CH = ["C#m", "D", "C#m", "Bm", "A", "D", "F#m", "C#m"]
REF_CH = ["C#m", "D", "C#m", "C#m"]
bars = ["C#m", "C#m"] + VERSE_CH + REF_CH + VERSE_CH + REF_CH * 2 + ["C#m"] * 4
assert len(bars) == 34
V1, R1, V2, R2, CODA = 2, 10, 14, 22, 30
VERSE = [
    [("G#5", 2), ("F#5", 1), ("E5", 1)], [("F#5", 3), ("D5", 1)], [("E5", 2), ("D5", 1), ("C#5", 1)], [("D5", 4)],
    [("E5", 1), ("F#5", 1), ("A5", 2)], [("F#5", 2), ("E5", 1), ("D5", 1)], [("C#5", 2), ("E5", 1), ("F#5", 1)],
    [("E5", 1), ("D5", 1), ("C#5", 2)],
]
VERSE2 = [
    [("C#5", 1), ("E5", 1), ("G#5", 2)], [("A5", 2), ("F#5", 2)], [("G#5", 2), ("E5", 1), ("C#5", 1)], [("D5", 3), ("F#5", 1)],
    [("E5", 2), ("C#5", 1), ("E5", 1)], [("F#5", 1), ("A5", 1), ("F#5", 2)], [("E5", 1), ("F#5", 1), ("E5", 1), ("C#5", 1)],
    [("D5", 2), ("C#5", 2)],
]
DESCANT = [[("G#5", 4)], [("A5", 2), ("F#5", 2)], [("G#5", 2), ("E5", 2)], [("C#5", 4)]]
DESCANT_HI = [[("G#5", 2), ("A5", 2)], [("A5", 3), ("F#5", 1)], [("G#5", 2), ("E5", 1), ("D5", 1)], [("C#5", 4)]]
REFRAIN = [MEL[0], MEL[1], MEL[2], [("G#4", 4)]]

bl = S.track("bells", 0, 14, {"song"}, vol=100, pan=80, inst="bells", gain=8.0)
so = S.track("solo_voice", 1, 53, {"song"}, vol=100, inst="solo", gain=1.0)
hp = S.track("harp", 2, 46, {"song"}, vol=84, pan=46, inst="harp")
vc = S.track("celli", 3, 42, {"song"}, vol=64, pan=40, inst="celli")
db = S.track("drone", 4, 43, {"song"}, vol=66, inst="basses")
men = S.track("men_hum", 5, 52, {"song"}, vol=70, inst="choir_low")
ch = S.track("choir_refrain", 6, 52, {"song"}, vol=92, inst="choir")
tr = S.track("tremolo", 7, 44, {"song"}, vol=90, pan=72, inst="strings_trem", gain=8.0)
tp = S.track("timpani", 8, 47, {"song"}, vol=100, inst="timpani", gain=6.0)

pale_motif(bl, 0, n("C#5"), vel=62)
pale_motif(bl, 1 * B, n("C#4"), vel=48)
for bar, c in enumerate(bars):
    t = bar * B
    v = VO[c]
    ref = R1 <= bar < V2 or R2 <= bar < CODA
    db.add(t, B * .99, n("C#2"), 46)
    men.chord(t, B * .98, [n("C#3"), n("G#3")] if (bar < V1 or bar >= CODA) else [v[0], v[1]],
              (34 if bar < V2 else 46) if bar < CODA else 42 - (bar - CODA) * 6)
    if V1 <= bar < CODA:
        for i, idx in enumerate([0, 1, 2, 3]):
            hp.add(t + i, 1.6, v[idx], 50 - i * 3 + (6 if ref else 0))
        if bar >= R1:
            vc.chord(t, B * .98, [v[0], v[1]], 46 + (8 if ref else 0))
        if bar % 2 == 1:
            bl.add(t, 3.5, v[3] + 12, 40)
    if bar >= V2 and bar < CODA:
        tr.chord(t, B * .98, [v[2], v[3]], 38 + (10 if bar >= R2 else 0))
    if bar in (R1, R1 + 2) or (R2 <= bar < CODA and bar % 2 == 0):
        tp.add(t, 1.0, n("C#2"), 62 + (8 if bar >= R2 else 0))

so.line(V1 * B, [x for seq in VERSE for x in seq], vel=80, legato=1.0)
so.line(V2 * B, [x for seq in VERSE2 for x in seq], vel=82, legato=1.0)
for rep, t0 in enumerate((R1, R2, R2 + 4)):
    for k in range(4):
        ch.line((t0 + k) * B, REFRAIN[k], vel=78 + rep * 4, legato=1.0)
        so.line((t0 + k) * B, (DESCANT_HI if rep == 2 else DESCANT)[k], vel=84, legato=1.0)
pale_motif(bl, CODA * B, n("C#5"), vel=56)
pale_motif(bl, (CODA + 2) * B, n("C#4"), vel=44, scale=2.0)

if __name__ == "__main__":
    import sys
    from palelib import render_song
    print(render_song(S, sys.argv[1], sys.argv[2], verbose=True))
