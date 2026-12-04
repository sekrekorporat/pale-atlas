"""Cue 'end' — "Kindled". The main theme (from cue_title.THEME) slowed, a solo voice line. D dorian, 3/4, 60 bpm,
24 bars: 4 intro, 16 theme, 4 outro that lands on D major (the light comes back).
quiet: sparse piano arpeggios + music-box theme.  full: + warm strings, cello counterline.
voice: piano + a single wordless voice carries the theme (end card / credits)."""
from palelib import Song, n, ns, orchestrate, solo_takes
from cue_title import THEME, VO as TVO, ROOT

S = Song("end", 60, 3, 24, seed=11)
B = 3
CH = ["Dm", "Am", "G", "C", "F", "G", "Am", "Dm",
      "Dm", "C", "G", "F", "C", "Dm", "Am", "D"]
VO = dict(TVO)
VO["D"] = ns("D3 A3 F#4 E4")
ROOT = dict(ROOT, D="D2")
bars = ["Dm", "Am", "F", "G"] + CH + ["D", "G", "D", "D"]
theme = [list(b) for b in THEME]
theme[15] = [("D4", 1), ("F#4", 1), ("A4", 1)]  # last bar turns to the major third

pa = S.track("piano_arp", 0, 0, {"quiet", "full", "voice"}, vol=88, pan=58)
mb = S.track("music_box", 1, 10, {"quiet", "full"}, vol=86, pan=72, vel_scale={"full": .9})
st = S.track("strings", 2, 49, {"full"}, vol=78, pan=80)
vc = S.track("cello", 3, 42, {"full", "voice"}, vol=74, pan=38, vel_scale={"voice": .6})
vo = S.track("voice", 4, 53, {"voice"}, vol=90, pan=64, inst="solo")
pd = S.track("pad", 5, 89, {"voice"}, vol=50, pan=90)

for bar, c in enumerate(bars):
    t = bar * B
    v = VO[c]
    vel = 44 if bar < 4 or bar >= 20 else 52
    for i, idx in enumerate([0, 1, 2, 1, 3, 1]):
        if bar < 4 and i % 2:
            continue  # intro: half the notes, a hesitant start
        pa.add(t + i * .5, 1.2 if i == 0 else .7, v[idx], vel + (6 if i == 0 else 0))
    st.chord(t, B * .98, [v[1] + 12, v[2], v[3] + 12], 44 + (bar % 4) * 3)
    vc.add(t, B * .98, n(ROOT[c]) + 12 if n(ROOT[c]) < 40 else ROOT[c], 54)
    pd.chord(t, B * .98, [v[1] + 12, v[2]], 36)

t0 = 4 * B
for b, seq in enumerate(theme):
    mb.line(t0 + b * B, [(p and n(p) + 12, d) for p, d in seq], vel=64, legato=.9)
    vo.line(t0 + b * B, seq, vel=86, legato=1.0)
# outro: the voice rises once and rests on F# (the major third), music box echoes it high
vo.line(20 * B, [("A4", 3), ("F#4", 2), ("E4", 1), ("D4", 6)], vel=66, legato=1.0)
mb.line(21 * B, [("A6", 1), ("F#6", 1), ("D6", 4), (None, 3), ("F#6", 3)], vel=44)

# Music A (art loop 6): the voice stem is the solo voice (above); the full stem swells to horns, low brass and
# the choir on the theme's second half, kept soft.
VO5 = {k: v + [v[1] + 12] for k, v in VO.items()}
orchestrate(S, B, bars, VO5, theme, t0, level=-3.0, timp=False)


if __name__ == "__main__":
    import sys
    from palelib import render
    print(render(S, sys.argv[1], sys.argv[2]))
