"""SFZ instruments through sfizz (art loop 8, Parvez msg 36954 "use proper tools").

`sfizz_render` (github.com/sfztools/sfizz, BSD-2, built from source by /work/sfizz/build.sh) plays the SFZ maps
that the sample libraries' own authors wrote: every velocity layer, round robin and release as they meant them,
instead of our own zone picking in palesampler. A track uses it by naming its instrument "sfz:<name>" (see SFZ).

Sources (CC0 unless noted, outside git under $PALE_SAMPLES, default /work/pale-atlas-assets-src/music):
  vsco2/*.sfz      = the SFZ branch of github.com/sgossner/VSCO-2-CE, copied next to the samples
  sfz/vcsl/...     = the sfz branch of github.com/sgossner/VCSL (only the instruments listed here are fetched)
  salamander/...   = github.com/sfzinstruments/SalamanderGrandPiano (CC-BY 3.0, Alexander Holm)
"""
import os, shutil, subprocess, tempfile
import mido
import numpy as np
import soundfile as sf

ROOT = os.environ.get("PALE_SAMPLES", "/work/pale-atlas-assets-src/music")
SR = 44100
VC = "sfz/vcsl/"
# name -> (sfz file under ROOT, gain dB, pan -1..1, reverb send 0..1, transpose semitones)
# The gains level sfizz's output with palesampler's instruments (sfizz plays the maps 10-20 dB lower): measured on
# ab_title.py so that a track at vol 100 lands near -30 dB rms; unmeasured ones are a first guess (+12).
SFZ = {
    "grand":      (VC + "Chordophones/Zithers/Grand Piano, Kawai.sfz", 20, 0.0, .34, 0),
    # Salamander Grand Piano V3 (Yamaha C5, 16 velocity layers; Alexander Holm, CC-BY 3.0; sfz by kinwie). NOT CC0:
    # credit it in CREDITS.md + the in-game credits when shipped audio uses it. Gain 14 levels it with "grand"
    # (the iteration-8 clip D was rendered at 17, piano 3 dB forward).
    "salamander": ("salamander/SalamanderGrandPiano-master/Salamander Grand Piano V3.sfz", 14, 0.0, .34, 0),
    "harp_folk":  (VC + "Chordophones/Composite Chordophones/Folk Harp.sfz", 16, -.35, .4, 0),
    "recorder":   (VC + "Aerophones/Edge-blown Aerophones/Baroque Tenor Recorder - SusVib.sfz", 21, .2, .46, 0),
    "frame_drum": (VC + "Membranophones/Struck Membranophones/Frame Drum.sfz", 12, 0.0, .3, 0),
    "violins_q":  ("vsco2/ViolinEnsSusVib-Quiet.sfz", 15, -.45, .42, 0),
    "violas_q":   ("vsco2/ViolaEnsSusVib-Quiet.sfz", 10, .15, .42, 0),
    "celli_q":    ("vsco2/CelloEnsSusVib-Quiet.sfz", 15, .42, .4, 0),
    "violins":    ("vsco2/ViolinEnsSusVib.sfz", 12, -.45, .4, 0),
    "violas":     ("vsco2/ViolaEnsSusVib.sfz", 12, .15, .4, 0),
    "celli":      ("vsco2/CelloEnsSusVib.sfz", 15, .42, .38, 0),
    "basses":     ("vsco2/ContrabassSusVB.sfz", 22, .5, .3, 0),
    "solo_violin": ("vsco2/SViolinVib-Quiet.sfz", 12, -.2, .46, 0),
    "celli_pizz": ("vsco2/CelloEnsPizz.sfz", 12, .42, .34, 0),
    "harp":       ("vsco2/Harp.sfz", 12, -.5, .38, 0),
    "flute":      ("vsco2/FluteSusVib.sfz", 12, -.15, .44, 0),
    "oboe":       ("vsco2/OboeSusVib.sfz", 10, .05, .42, 0),
}


def available(name):
    return name in SFZ and os.path.isfile(os.path.join(ROOT, SFZ[name][0])) and shutil.which("sfizz_render") is not None


def render_track(notes, inst, total, seed=1, gain_db=0.0):
    """notes: (start_s, dur_s, midi pitch, velocity 1..127) -> (dry [total, 2], reverb send [total, 2]), float32 at 44.1 kHz."""
    path, g, pan, send, tr = SFZ[inst]
    rng = np.random.default_rng(seed)
    tpb = 960  # 60 bpm: one beat = one second
    ev = []
    for (s, d, p, v) in notes:
        s = max(0.0, s + float(rng.uniform(-0.012, 0.012)))
        a = int(round(s * tpb))
        b = max(a + 1, int(round((s + d) * tpb)))
        ev.append((a, 1, mido.Message("note_on", note=int(p) + tr, velocity=int(max(1, min(127, v))))))
        ev.append((b, 0, mido.Message("note_off", note=int(p) + tr, velocity=0)))
    ev.sort(key=lambda e: (e[0], e[1]))
    mid = mido.MidiFile(ticks_per_beat=tpb)
    mt = mido.MidiTrack()
    mid.tracks.append(mt)
    mt.append(mido.MetaMessage("set_tempo", tempo=mido.bpm2tempo(60), time=0))
    last = 0
    for t, _, m in ev:
        mt.append(m.copy(time=t - last))
        last = t
    mt.append(mido.MetaMessage("end_of_track", time=max(0, int(total / SR * tpb) - last)))
    tmp = tempfile.mkdtemp(prefix="sfz_")
    try:
        mid.save(os.path.join(tmp, "t.mid"))
        r = subprocess.run(["sfizz_render", "--sfz", os.path.join(ROOT, path), "--midi", os.path.join(tmp, "t.mid"),
                            "--wav", os.path.join(tmp, "t.wav"), "-s", str(SR), "-q", "2", "-p", "96", "--use-eot"],
                           capture_output=True, text=True)
        if r.returncode or not os.path.isfile(os.path.join(tmp, "t.wav")):
            raise SystemExit("sfizz_render failed for %s: %s" % (inst, (r.stdout + r.stderr)[-400:]))
        x, _sr = sf.read(os.path.join(tmp, "t.wav"), dtype="float32", always_2d=True)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    if x.shape[1] == 1:
        x = np.repeat(x, 2, axis=1)
    out = np.zeros((total, 2), np.float32)
    k = min(total, len(x))
    out[:k] = x[:k]
    a = (pan + 1.0) * np.pi / 4.0  # equal-power balance
    out *= np.array([np.cos(a), np.sin(a)], np.float32) * np.float32(1.4142 * 10 ** ((g + gain_db) / 20.0))
    return out, out * np.float32(send)
