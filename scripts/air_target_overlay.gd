extends CanvasLayer
## Lightweight screen-space target boxes for the F/A-18 manual missile lock.

var _entries: Array = []
var _selected_id: int = -1
var _pad: Control


class TargetPad extends Control:
	var overlay

	func _draw() -> void:
		if overlay != null:
			overlay._draw_entries(self)


func _ready() -> void:
	layer = 25
	_pad = TargetPad.new()
	_pad.overlay = self
	_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pad)


func set_targets(entries: Array, selected_id: int) -> void:
	_entries = entries
	_selected_id = selected_id
	if _pad != null:
		_pad.queue_redraw()


func target_at(screen_position: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_area := INF
	for entry in _entries:
		var rect: Rect2 = entry.get("rect", Rect2())
		if not rect.has_point(screen_position):
			continue
		var area := rect.size.x * rect.size.y
		if area < best_area:
			best_area = area
			best = entry
	return best


func _draw_entries(canvas: Control) -> void:
	for entry in _entries:
		var rect: Rect2 = entry.get("rect", Rect2())
		if not rect.has_area():
			continue
		var selected := int(entry.get("id", -1)) == _selected_id
		var line_color := Color(0.28, 1.0, 0.34, 0.95) if selected else Color(0.12, 0.92, 0.24, 0.82)
		canvas.draw_rect(rect, line_color, false, 2.8 if selected else 1.8)
		if selected:
			canvas.draw_string(
				ThemeDB.fallback_font,
				rect.position + Vector2(0.0, -6.0),
				"LOCKED",
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				14,
				line_color
			)
