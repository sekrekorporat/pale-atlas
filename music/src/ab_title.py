"""A/B study for the title cue (art loop 8, Parvez msg 36954: "similar to nier music ... use proper tools").

Same tune, same chords, same tempo as cue_title.py ("Pale Atlas", original, D dorian, 3/4, 66 bpm, 32 bars), but
arranged the way the research in docs/MUSIC.md ("NieR sound") describes the reference: an intimate acoustic core and a
close solo voice that carries the tune from its first note; strings and choir only arrive for the build.
  quiet: grand piano, folk harp, the solo voice (double-tracked), a recorder answering the phrase ends.
  full : + quiet strings from the theme on, cello counter line, basses and a soft choir under the second half,
         a second voice a third below the lead.
  voice: the quiet stem without the recorder, with the second voice.
Instruments named "sfz:..." play through sfizz (sfzrender.py); the voices are our own bank (palesampler).
Not a game cue: `python3 ab_title.py <outdir> <workdir>` writes title_b_*.ogg for listening next to title_*.ogg.
"""
import os
from palelib import Song, n, ns

# Variant C (`PALE_AB=c`): the same arrangement with NO voices: the recorder carries the tune, a solo violin joins it
# on the second half, no choir. It tells the instruments' share of the sound apart from our two-note voice bank's.
AB = os.environ.get("PALE_AB", "b")
NOVOICE = AB == "c"
# Variant D (`PALE_AB=d`): B with the Salamander grand (Yamaha C5, 16 velocity layers, CC-BY 3.0) instead of the VCSL Kawai:
# made after Parvez's "the instrument quality is subpar" (msg 36982) to hear what a better-sampled piano changes.
PIANO = "sfz:salamander" if AB == "d" else "sfz:grand"
S = Song({"c": "title_c", "d": "title_d"}.get(AB, "title_b"), 66, 3, 32, seed=7)
B = 3
CH = ["Dm", "Am", "G", "C", "F", "G", "Am", "Dm",
      "Dm", "C", "G", "F", "C", "Dm", "Am", "Dm"]
VO = {"Dm": ns("D3 A3 F4 E4"), "Am": ns("A2 E3 C4 B3"), "G": ns("G2 D3 B3 A3"), "C": ns("C3 G3 E4 D4"), "F": ns("F2 C3 A3 G3")}
ROOT = {"Dm": "D2", "Am": "A1", "G": "G1", "C": "C2", "F": "F1"}
THEME = [
    [("A4", 2), ("D5", 1)], [("C5", 1.5), ("B4", .5), ("A4", 1)], [("G4", 2), ("F4", 1)], [("E4", 3)],
    [("F4", 1), ("G4", 1), ("A4", 1)], [("D5", 2), ("E5", 1)], [("C5", 1), ("A4", 1), ("G4", 1)], [("A4", 3)],
    [("A4", 2), ("F5", 1)], [("E5", 1.5), ("D5", .5), ("C5", 1)], [("B4", 1), ("C5", 1), ("D5", 1)], [("A4", 3)],
    [("G4", 1), ("F4", 1), ("E4", 1)], [("F4", 2), ("A4", 1)], [("E4", 1), ("D4", 1), ("C4", 1)], [("D4", 3)],
]
bar_chords = CH[:8] + CH + CH[8:]
DORIAN = [2, 4, 5, 7, 9, 11, 0]  # D E F G A B C


def third_below(p):
    """The note two scale steps under `p` in D dorian (a sung harmony line, not a fixed interval)."""
    p = n(p) if isinstance(p, str) else p
    i = DORIAN.index(p % 12)
    q = DORIAN[(i - 2) % 7]
    return p - ((p % 12 - q) % 12)


ALL = {"quiet", "full", "voice"}
pa = S.track("piano", 0, 0, ALL, vol=92, inst=PIANO)
hp = S.track("harp", 1, 46, ALL, vol=88, inst="sfz:harp_folk")
ld = S.track("lead", 2, 53, ALL, vol=100, inst="solo", gain=-0.5)
l2 = S.track("lead_double", 3, 53, ALL, vol=100, inst="solo", gain=-5.5)
hm = S.track("second_voice", 4, 53, {"full", "voice"}, vol=100, inst="solo", gain=-1.0)
rc = S.track("recorder", 5, 74, {"quiet", "full"}, vol=84, inst="sfz:recorder")
v1 = S.track("violins", 6, 48, {"full"}, vol=80, inst="sfz:violins_q")
va = S.track("violas", 7, 48, {"full"}, vol=80, inst="sfz:violas_q")
vc = S.track("celli", 8, 42, {"full"}, vol=84, inst="sfz:celli_q")
cm = S.track("cello_counter", 9, 42, {"full"}, vol=80, inst="sfz:celli")
cb = S.track("basses", 10, 43, {"full"}, vol=70, inst="sfz:basses")
ch = S.track("choir", 11, 52, {"full"}, vol=74, inst="choir", gain=-5.0)

t0 = 8 * B
for bar, c in enumerate(bar_chords):
    t = bar * B
    v = VO[c]
    theme = 8 <= bar < 24
    # piano: the six-eighth arpeggio, with the bass an octave down once the voice is in; it thins out in the outro
    vel = 46 if bar < 8 else (56 if bar < 16 else 62)
    if bar >= 28:
        pa.chord(t, B * .98, [n(ROOT[c]) + 12, v[1], v[2]], 44)
    else:
        for i, idx in enumerate([0, 1, 2, 3, 2, 1]):
            pa.add(t + i * .5, 1.4 if i == 0 else .8, v[idx], vel + (8 if i == 0 else 0))
        if theme:
            pa.add(t, B * .95, n(ROOT[c]), vel - 4)
    # harp: a rolled chord on the bar, two notes answering on beats 2 and 3 (second half: every bar; first half: every other)
    if theme and (bar >= 16 or bar % 2 == 0):
        for i, p in enumerate([v[0] + 12, v[1] + 12, v[2] + 12, v[1] + 24]):
            hp.add(t + i * .07, 2.4, p, 58 + i * 3)
        hp.add(t + 1.5, 1.2, v[2] + 12, 50)
        hp.add(t + 2.25, .7, v[3] + 12, 46)
    # strings (full): a held triad, voices close; celli on the root
    if theme:
        lv = 44 + (4 if bar >= 16 else 0) + (bar % 4) * 3
        v1.chord(t, B * 1.0, [v[2] + 12, v[1] + 24 if bar >= 16 else v[3] + 12], lv)
        va.chord(t, B * 1.0, [v[1] + 12, v[2]], lv - 2)
        vc.add(t, B * 1.0, n(ROOT[c]) + 12, lv)
        if bar >= 16:
            cb.add(t, B * 1.0, n(ROOT[c]), 56)
            ch.chord(t, B * 1.0, [v[1] + 12, v[2] + 12, v[1] + 24], 50 + (bar % 4) * 3)

# the tune: the solo voice from its first note, a second take a breath behind it (double-tracked), a second voice
# a third below on the second half
sv = S.track("solo_violin", 12, 40, ALL, vol=84, inst="sfz:solo_violin") if NOVOICE else None
for b, seq in enumerate(THEME):
    if NOVOICE:
        rc.line(t0 + b * B, seq, vel=78, legato=1.0)
        if b >= 8:
            sv.line(t0 + b * B, [(third_below(p), d) for p, d in seq], vel=66, legato=1.0)
        continue
    ld.line(t0 + b * B, seq, vel=82, legato=1.0)
    l2.line(t0 + b * B + .03, seq, vel=74, legato=1.0)
    if b >= 8:
        hm.line(t0 + b * B, [(third_below(p), d) for p, d in seq], vel=70, legato=1.0)
# recorder: answers where the voice holds a whole bar (bars 12, 16, 20), and plays the opening call in the outro
for b, ans in [(3, ("E4", "G4", "A4")), (7, ("A4", "C5", "D5")), (11, ("A4", "B4", "C5"))]:
    (hp if NOVOICE else rc).line(t0 + b * B + 1, [(ans[0], .5), (ans[1], .5), (ans[2], 1.0)], vel=62, legato=1.0)
rc.line(24 * B, [("A4", 2), ("D5", 1), ("C5", 1.5), ("B4", .5), ("A4", 4)], vel=60, legato=1.0)
# cello counter line under the second half (the same original line as cue_title.py)
cm.line(t0 + 8 * B, [("F3", 3), ("E3", 1.5), ("G3", 1.5), ("D3", 3), ("C3", 3),
                     ("E3", 2), ("G3", 1), ("A3", 3), ("C4", 1.5), ("B3", 1.5), ("A3", 3)], vel=64)
# outro: the voice hums the last two notes alone over the piano
if not NOVOICE:
    ld.line(28 * B, [("D5", 6), ("A4", 6)], vel=62, legato=1.0)
else:
    ch.notes.clear()
    rc.stems = ALL

if __name__ == "__main__":
    import sys
    from palelib import render
    print(render(S, sys.argv[1], sys.argv[2], verbose=True))
