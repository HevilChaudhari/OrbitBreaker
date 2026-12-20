class_name SectorBackdrop
extends Control
## Screen-space background for a sector: a flat bg_color, a soft accent glow around the station,
## and a sprinkle of stars. Drawn once and cached by the engine (no per-frame cost), so it is
## cheap on mobile. Lives under a CanvasLayer behind the game world so the camera shake doesn't
## move it.

@export var star_count: int = 70

var _bg: Color = Color(0.02, 0.03, 0.07)
var _accent: Color = Color(0.0, 0.9, 1.0)
var _center: Vector2 = Vector2(540.0, 768.0)
var _seed: int = 1


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func apply(sector: SectorData, center: Vector2) -> void:
	_bg = sector.bg_color
	_accent = sector.accent_color
	_seed = sector.sector_id + 1
	_center = center
	queue_redraw()


func set_center(center: Vector2) -> void:
	_center = center
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), _bg)
	# Soft glow: stacked translucent discs fading outward from the station.
	for i: int in 6:
		var t: float = float(i) / 5.0
		draw_circle(_center, lerpf(760.0, 230.0, t), Color(_accent, 0.012 + 0.012 * t))
	# Same stars every time for a given sector (seeded), so it never flickers on resize.
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed * 7919
	for i: int in star_count:
		var at := Vector2(rng.randf() * size.x, rng.randf() * size.y)
		var tint: Color = Color.WHITE.lerp(_accent, rng.randf() * 0.7)
		draw_circle(at, rng.randf_range(1.0, 2.6), Color(tint, rng.randf_range(0.15, 0.6)))
