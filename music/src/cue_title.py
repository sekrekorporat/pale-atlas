"""Cue 'title' — "Pale Atlas". Lone piano, then the main theme (original). D dorian, 3/4, 66 bpm, 32 bars.
quiet: piano arpeggios + piano theme, low cello roots.  full: + strings, cello motion, soft timpani.
voice: piano arpeggios + wordless choir carries the theme, oohs pad (story beats)."""
from palelib import Song, n, ns, orchestrate, solo_takes

S = Song("title", 66, 3, 32, seed=7)
B = 3
# chord per bar for the 16-bar theme (bars 9-24); intro/outro reuse the first/last 8
CH = ["Dm", "Am", "G", "C", "F", "G", "Am", "Dm",
      "Dm", "C", "G", "F", "C", "Dm", "Am", "Dm"]
VO = {  # left-hand arpeggio voicing (low, 5th, top, colour)
    "Dm": ns("D3 A3 F4 E4"), "Am": ns("A2 E3 C4 B3"), "G": ns("G2 D3 B3 A3"), "C": ns("C3 G3 E4 D4"),
    "F": ns("F2 C3 A3 G3"),
}
ROOT = {"Dm": "D2", "Am": "A1", "G": "G1", "C": "C2", "F": "F1"}
THEME = [  # (pitch, beats) per bar, original melody
    [("A4", 2), ("D5", 1)], [("C5", 1.5), ("B4", .5), ("A4", 1)], [("G4", 2), ("F4", 1)], [("E4", 3)],
    [("F4", 1), ("G4", 1), ("A4", 1)], [("D5", 2), ("E5", 1)], [("C5", 1), ("A4", 1), ("G4", 1)], [("A4", 3)],
    [("A4", 2), ("F5", 1)], [("E5", 1.5), ("D5", .5), ("C5", 1)], [("B4", 1), ("C5", 1), ("D5", 1)], [("A4", 3)],
    [("G4", 1), ("F4", 1), ("E4", 1)], [("F4", 2), ("A4", 1)], [("E4", 1), ("D4", 1), ("C4", 1)], [("D4", 3)],
]
bar_chords = CH[:8] + CH + CH[8:]  # 32 bars

pa = S.track("piano_arp", 0, 0, {"quiet", "full", "voice"}, vol=96, pan=58)
pm = S.track("piano_theme", 1, 0, {"quiet", "full"}, vol=100, pan=70, vel_scale={"full": 1.1})
vc = S.track("cello", 2, 42, {"quiet", "full", "voice"}, vol=66, pan=40, vel_scale={"quiet": .75, "voice": .7})
st = S.track("strings", 3, 48, {"full"}, vol=84, pan=80)
ch = S.track("choir", 4, 52, {"voice"}, vol=104, pan=64)
oo = S.track("oohs", 5, 53, {"voice"}, vol=70, pan=90)
tp = S.track("timpani", 6, 47, {"full"}, vol=78, pan=60)

for bar, c in enumerate(bar_chords):
    t = bar * B
    v = VO[c]
    # arpeggio: 6 eighths, lighter in intro, a lift into the theme
    vel = 52 if bar < 8 else 60
    for i, idx in enumerate([0, 1, 2, 3, 2, 1]):
        pa.add(t + i * .5, .9 if i == 0 else .6, v[idx], vel + (8 if i == 0 else 0))
    vc.add(t, B * .98, ROOT[c] if c not in ("Dm", "C") else n(ROOT[c]) + 12, 58)
    # strings: sustained triad an octave up, swell on even bars
    st.chord(t, B * .98, [v[1] + 12, v[2] + 12, v[3] + 12 if bar % 2 else v[2] + 7 + 12 - 7], 52 + (bar % 4) * 4)
    oo.chord(t, B * .98, [v[1] + 12, v[2] + 12], 46)
    if bar >= 8 and bar % 2 == 0:
        tp.add(t, .5, n(ROOT[c]) + 12 if n(ROOT[c]) < 40 else ROOT[c], 62)
    if 8 <= bar < 24 and bar % 4 == 3:  # cello answers at phrase ends (full only via its own track)
        pass

# theme bars 9-24: piano (quiet/full) and choir (voice)
t0 = 8 * B
for b, seq in enumerate(THEME):
    pm.line(t0 + b * B, seq, vel=78)
    ch.line(t0 + b * B, seq, vel=84, legato=1.0)
# full: cello countermelody under the second half of the theme (original line)
cm = S.track("cello_counter", 7, 42, {"full"}, vol=86, pan=36)
cm.line(t0 + 8 * B, [("F3", 3), ("E3", 1.5), ("G3", 1.5), ("D3", 3), ("C3", 3),
                     ("E3", 2), ("G3", 1), ("A3", 3), ("C4", 1.5), ("B3", 1.5), ("A3", 3)], vel=66)
# outro (bars 25-32): high piano echo of the opening motif, then rest
pm.line(24 * B, [("A5", 2), ("D6", 1), ("C6", 1.5), ("B5", .5), ("A5", 1), (None, 6),
                 ("F5", 1), ("G5", 1), ("A5", 1), ("D5", 3)], vel=50)
ch.line(28 * B, [("D5", 6), ("A4", 6)], vel=58, legato=1.0)

# Music A (art loop 6): symphonic layer in the full stem (horns under the theme; tutti + choir on its second
# half); in the voice stem the solo voice sings the first half alone and the choir answers.
TH = [[(p, d) for p, d in seq] for seq in THEME]
VO5 = {k: v + [v[1] + 12] for k, v in VO.items()}
orchestrate(S, B, bar_chords, VO5, TH, t0)
solo_takes(ch, S, t0, t0 + 8 * B)


if __name__ == "__main__":
    import sys
    from palelib import render
    print(render(S, sys.argv[1], sys.argv[2]))
