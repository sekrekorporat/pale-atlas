"""Cue 'boss' — "Choir Moth". Driving 7/8 (2+2+3), choir stabs, piano runs. B minor, 140 bpm, 32 bars.
beats_per_bar in the json is 3.5 quarter beats (= 7 eighths). Original melody.
Form: 4 bars intro (ostinato + drums), 16 bars theme, 8 bars B section (stabs + piano runs), 4 bars build.
quiet: low-string ostinato, light kit, piano melody.  full: + string-section melody, choir stabs, taiko, toms,
piano runs.  voice: ostinato + kit + stabs, wordless choir carries the melody (story beats / last phase)."""
from palelib import Song, n, ns, orchestrate, solo_takes, pale_motif

S = Song("boss", 140, 3.5, 32, seed=59)
B = 3.5
E8 = .5
PROG = ["Bm", "G", "Em", "F#"] * 2
VO = {"Bm": ns("B1 F#2 B2 D3 F#3"), "G": ns("G1 D2 G2 B2 D3"), "Em": ns("E1 B1 E2 G2 B2"),
      "F#": ns("F#1 C#2 F#2 A#2 C#3"), "D": ns("D2 A2 D3 F#3 A3")}
THEME_CH = ["Bm", "G", "Em", "F#", "Bm", "D", "Em", "F#"] * 2
MEL = [
    [("F#5", 1), ("F#5", .5), ("E5", .5), ("D5", 1.5)], [("D5", 1), ("E5", 1), ("G5", 1.5)],
    [("F#5", 1), ("E5", 1), ("B4", 1.5)], [("C#5", 1), ("A#4", 1), ("F#4", 1.5)],
    [("B4", 1), ("D5", 1), ("F#5", 1.5)], [("A5", 1), ("G5", .5), ("F#5", .5), ("E5", 1.5)],
    [("G5", 1), ("F#5", 1), ("E5", .5), ("D5", 1)], [("C#5", 2), (None, 1.5)],
    [("B5", 1), ("A5", 1), ("F#5", 1.5)], [("G5", 1), ("F#5", .5), ("E5", .5), ("D5", 1.5)],
    [("E5", 1), ("G5", 1), ("B5", 1.5)], [("A#5", 1), ("C#6", 1), ("F#5", 1.5)],
    [("D6", 1), ("C#6", 1), ("B5", 1.5)], [("A5", 1), ("G5", 1), ("D5", 1.5)],
    [("E5", 1), ("F#5", 1), ("G5", .5), ("A#5", 1)], [("B5", 3.5)],
]
bars = PROG[:4] + THEME_CH + PROG + PROG[:4]  # 4 + 16 + 8 + 4 = 32
assert len(bars) == 32
SC = {"Bm": "B C# D E F# G A", "G": "G A B C# D E F#", "Em": "E F# G A B C# D", "F#": "F# G A# B C# D E",
      "D": "D E F# G A B C#"}
ACC = (0, 2, 4)  # eighth positions of the 2+2+3 accents

os_ = S.track("ostinato", 0, 48, {"quiet", "full", "voice"}, vol=84, pan=44, inst="strings_spic")
cb = S.track("contrabass", 1, 43, {"quiet", "full", "voice"}, vol=70, pan=52)
pm = S.track("piano_mel", 2, 0, {"quiet"}, vol=96, pan=70)
vn = S.track("strings_mel", 3, 48, {"full"}, vol=100, pan=76)
st = S.track("choir_stabs", 4, 52, {"full", "voice"}, vol=92, pan=64, vel_scale={"voice": .85})
pr = S.track("piano_runs", 5, 0, {"full"}, vol=84, pan=82)
tk = S.track("taiko", 6, 116, {"full"}, vol=88, pan=60)
cm = S.track("choir_mel", 7, 53, {"voice"}, vol=104, pan=64)
kit = S.track("kit", 9, 0, {"quiet", "full", "voice"}, vol=86, vel_scale={"quiet": .8})

for bar, c in enumerate(bars):
    t = bar * B
    v = VO[c]
    sec = "intro" if bar < 4 else "theme" if bar < 20 else "B" if bar < 28 else "build"
    # ostinato: 7 eighths, root/5th/octave, accents on 2+2+3
    pat = [2, 1, 2, 3, 2, 1, 3]
    for i in range(7):
        os_.add(t + i * E8, .42, v[pat[i]], 74 if i in ACC else 56)
    cb.add(t, 1.0, v[0] + 12, 70); cb.add(t + 2.0, 1.4, v[0] + 12, 62)
    # kit: kick on 0 and 4, snare on 2 and (soft) 6, closed hat on every eighth
    kit.add(t, .2, 36, 92); kit.add(t + 2.0, .2, 36, 84)
    kit.add(t + 1.0, .2, 38, 78); kit.add(t + 3.0, .2, 38, 50)
    for i in range(7):
        kit.add(t + i * E8, .1, 42, 40 if i in ACC else 28)
    if sec != "intro":
        tk.add(t, .6, n("C2"), 80); tk.add(t + 2.0, .6, n("C2"), 64)
    if bar % 4 == 3 or sec == "build":
        for k, p in enumerate([50, 48, 47, 45, 43, 41]):
            kit.add(t + .5 + k * E8, .2, p, 58 + k * 6 + (10 if sec == "build" else 0))
    if bar % 8 == 0:
        kit.add(t, 2, 49, 80)
    # choir stabs on the accents (theme: only beat 1; B section + build: all three)
    if sec in ("theme", "B", "build"):
        for i in (ACC if sec != "theme" else (0,)):
            st.chord(t + i * E8, .45, [v[2] + 12, v[3] + 12, v[4] + 12], 84 if i == 0 else 70)
    # piano runs in the B section: 14 sixteenths, up then down the chord's scale
    if sec == "B":
        scale = [n(x + "4") for x in SC[c].split()]
        scale = sorted(set(scale + [p + 12 for p in scale]))
        run = scale[:8] + scale[8:1:-1]
        for k, p in enumerate(run[:14]):
            pr.add(t + k * .25, .22, p, 64 + (k % 7) * 3)

t0 = 4 * B
for b, seq in enumerate(MEL):
    pm.line(t0 + b * B, [(p and n(p) - 12, d) for p, d in seq], vel=80, legato=.9)
    vn.line(t0 + b * B, seq, vel=90, legato=.98)
    cm.line(t0 + b * B, seq, vel=88, legato=1.0)
# B section: strings + choir hold a falling line over the runs
fall = [("B4", 3.5), ("G4", 3.5), ("E4", 3.5), ("F#4", 3.5), ("D5", 3.5), ("B4", 3.5), ("G4", 3.5), ("A#4", 3.5)]
vn.line(20 * B, fall, vel=74, legato=1.0)
cm.line(20 * B, fall, vel=76, legato=1.0)
pm.line(20 * B, [(p and n(p) - 12, d) for p, d in fall], vel=60)

# Music B (art loop 7) leitmotif: the Pale motif (b2-1, b6-5: C B G F#, the same cell the Belfry bells toll). Low
# piano octaves state it in the intro (every stem); in the build the trumpet + trombones hammer it once per bar
# (full), the men's voices in the voice stem. One motif = 7 eighths = one bar.
pi = S.track("pale_piano", 12, 0, {"quiet", "full", "voice"}, vol=90, pan=58, inst="piano")
for bar in (1, 3):
    pale_motif(pi, bar * B, n("B2"), vel=72, scale=7 / 8.0)
    pale_motif(pi, bar * B, n("B1"), vel=66, scale=7 / 8.0)
ptp = S.track("pale_trumpet", 13, 56, {"full"}, vol=84, pan=70, inst="trumpet")
ptb = S.track("pale_trombones", 14, 57, {"full"}, vol=80, pan=44, inst="trombones")
pmv = S.track("pale_men", 15, 52, {"voice"}, vol=92, inst="choir_low")
for bar in range(28, 32):
    pale_motif(ptp, bar * B, n("B4"), vel=84 + (bar - 28) * 4, scale=7 / 8.0, legato=.92)
    pale_motif(ptb, bar * B, n("B2"), vel=80 + (bar - 28) * 4, scale=7 / 8.0, legato=.92)
    pale_motif(pmv, bar * B, n("B2"), vel=78, scale=7 / 8.0)
# Music B rhythm section (full stem): concert bass drum on every downbeat of the theme and B section, tambourine
# on the 2+2+3 accents, a snare push into each new phrase.
bd = S.track("bass_drum", 16, 47, {"full"}, vol=82, inst="bassdrum")
p2 = S.track("perc2", 9, 0, {"full"}, vol=74)
for bar in range(4, 32):
    t = bar * B
    bd.add(t, 1.2, 36, 78 if bar % 4 == 0 else 62)
    for i in ACC:
        p2.add(t + i * E8, .15, 54, 46 if i == 0 else 36)
    if bar % 4 == 3:
        for k in range(4):
            p2.add(t + 2.5 + k * .25, .12, 38, 50 + k * 10)

# Music A (art loop 6): brass + timpani + the choir on the theme under the stabs (full stem).
orchestrate(S, B, bars, VO, MEL, t0, violins=False)


S.eq = "equalizer=f=165:t=o:w=1.5:g=-5"  # Music A mix: the spiccato ostinato + contrabass + taiko pile up at 100-250 Hz

if __name__ == "__main__":
    import sys
    from palelib import render
    print(render(S, sys.argv[1], sys.argv[2]))
