## Headless test of the audio bus layout (art loop 14, MAIN P1; QA12-15 / QA13-01: the browser build was silent
## because the buses were made at runtime with AudioServer.add_bus(), which on the web lands in front of Master).
##   1. res://default_bus_layout.tres exists and holds exactly Master + Music + Ambience + SFX, each sending to Master,
##      at 0 (Master; art26 P2: the art16b -6 dB headroom now lives in the limiter's pre-gain, because Godot runs a
##      bus's effects BEFORE its volume, so a ceiling under a -6 dB fader capped the output at -7 dBFS) / 0 / 0 / 0 dB, none muted, solo or bypassed
##   2. after the autoloads ran: AudioServer has exactly those 4 buses, in that order, with those sends and volumes
##      (an autoload that still calls add_bus() would make it 5+)
##   3. no audio script calls AudioServer.add_bus / set_bus_send / set_bus_name / remove_bus any more
##   4. Music stems/songs and Ambience beds use the platform's playback type (DEFAULT = samples on the web, QA 13 v3),
##      and no looping bed is started mid-file on the web (QA13-09)
extends Node

const LAYOUT := "res://default_bus_layout.tres"
const WANT := [["Master", "", 0.0], ["Music", "Master", 0.0], ["Ambience", "Master", 0.0], ["SFX", "Master", 0.0]]
const SCRIPTS := ["res://scripts/music_director.gd", "res://scripts/audio/ambience_director.gd",
	"res://scripts/audio/sfx.gd"]

var fails := 0

func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	run()
	print("PASS" if fails == 0 else "FAIL (%d)" % fails)
	get_tree().quit(0 if fails == 0 else 1)

func check(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		fails += 1

func run() -> void:
	# 1. the file
	check(ResourceLoader.exists(LAYOUT), "default_bus_layout.tres exists")
	var lay = load(LAYOUT) if ResourceLoader.exists(LAYOUT) else null
	check(lay is AudioBusLayout, "it is an AudioBusLayout")
	check(str(ProjectSettings.get_setting("audio/buses/default_bus_layout", LAYOUT)) == LAYOUT,
		"project setting audio/buses/default_bus_layout = %s" % LAYOUT)
	var txt := FileAccess.get_file_as_string(LAYOUT)
	for k in range(1, WANT.size()):
		var w: Array = WANT[k]
		check(txt.contains('bus/%d/name = &"%s"' % [k, w[0]]), "layout bus %d = %s" % [k, w[0]])
		check(txt.contains('bus/%d/send = &"Master"' % k), "layout bus %d sends to Master" % k)
	check(not txt.contains("bus/4/"), "layout has no 5th bus")
	check(txt.contains("bus/0/volume_db = 0.0") or not txt.contains("bus/0/volume_db"), "layout Master at 0 dB (art26 P2: the art16b -6 dB headroom now lives in the limiter's pre-gain, effects run before the fader)")
	# art25 P2.2: Master's safety ceiling = exactly one AudioEffectHardLimiter, ceiling -1.0 dB, enabled; no other effect
	check(AudioServer.get_bus_effect_count(0) == 1, "Master has exactly one effect (got %d)" % AudioServer.get_bus_effect_count(0))
	var lim = AudioServer.get_bus_effect(0, 0) if AudioServer.get_bus_effect_count(0) > 0 else null
	check(lim is AudioEffectHardLimiter, "Master's effect is an AudioEffectHardLimiter (%s)" % [lim])
	if lim is AudioEffectHardLimiter:
		check(is_equal_approx(lim.ceiling_db, -1.0) and is_equal_approx(lim.pre_gain_db, -6.0) and is_equal_approx(lim.release, 0.1), "limiter pre-gain -6.0 dB (the old Master headroom), ceiling -1.0 dB at the real output, release 0.1 (%.2f / %.2f / %.2f)" % [lim.ceiling_db, lim.pre_gain_db, lim.release])
	check(AudioServer.is_bus_effect_enabled(0, 0) and not AudioServer.is_bus_bypassing_effects(0), "limiter enabled, Master not bypassing effects")
	for b in range(1, AudioServer.bus_count):
		check(AudioServer.get_bus_effect_count(b) == 0, "%s has no effect (got %d)" % [AudioServer.get_bus_name(b), AudioServer.get_bus_effect_count(b)])
	# 2. the live AudioServer after the autoloads
	check(AudioServer.bus_count == WANT.size(), "AudioServer.bus_count == %d (got %d)" % [WANT.size(), AudioServer.bus_count])
	for i in range(mini(AudioServer.bus_count, WANT.size())):
		var w: Array = WANT[i]
		check(AudioServer.get_bus_name(i) == w[0], "bus %d is %s (got %s)" % [i, w[0], AudioServer.get_bus_name(i)])
		if i > 0:
			check(str(AudioServer.get_bus_send(i)) == "Master", "%s sends to Master (got %s)" % [w[0], AudioServer.get_bus_send(i)])
		check(is_equal_approx(AudioServer.get_bus_volume_db(i), float(w[2])), "%s at %.1f dB" % [w[0], w[2]])
		check(not AudioServer.is_bus_mute(i) and not AudioServer.is_bus_solo(i) and not AudioServer.is_bus_bypassing_effects(i),
			"%s not muted / solo / bypassed" % w[0])
	for n in ["Music", "Ambience", "SFX"]:
		check(AudioServer.get_bus_index(n) >= 0, "get_bus_index(%s) >= 0" % n)
	# 3. no runtime bus calls left in the audio scripts (comments excluded)
	for p in SCRIPTS:
		var bad := []
		for line in FileAccess.get_file_as_string(p).split("\n"):
			var code := line.split("#")[0]
			for f in ["add_bus(", "set_bus_send(", "set_bus_name(", "remove_bus("]:
				if code.contains(f):
					bad.append(f)
		check(bad.is_empty(), "%s makes no buses at runtime %s" % [p.get_file(), str(bad) if bad.size() > 0 else ""])
	# 4. playback types
	var music := get_node_or_null("/root/Music")
	var amb := get_node_or_null("/root/Ambience")
	check(music != null and int(music.get("PLAYBACK")) == AudioServer.PLAYBACK_TYPE_DEFAULT, "Music stems: platform playback (web samples)")
	check(amb != null and int(amb.get("BED_PLAYBACK")) == AudioServer.PLAYBACK_TYPE_DEFAULT, "Ambience beds: platform playback (web samples)")
	var src := FileAccess.get_file_as_string("res://scripts/audio/ambience_director.gd")
	check(src.contains('not OS.has_feature("web")'), "bed layer b starts at 0 on the web (QA13-09)")
	if amb != null:
		amb.auto = false
		amb.set_area("hub")
		var ps: Dictionary = amb.players()
		var ok := not ps.is_empty()
		for p in ps.values():
			ok = ok and p.playback_type == amb.BED_PLAYBACK
		check(ok, "hub bed players use BED_PLAYBACK (%d players)" % ps.size())
		amb.stop(0.01)
