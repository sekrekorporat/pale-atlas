extends CanvasLayer
## Phase 0 HUD: title card + controls + fps, so a playtest shows the build works.

@onready var info: Label = $Info

func _process(_delta: float) -> void:
	info.text = "PALE ATLAS — phase 0 build\nWASD / left stick: move · Space / A: jump\nClick to capture mouse, Esc to release · mouse / right stick: camera\n%d fps" % Engine.get_frames_per_second()
