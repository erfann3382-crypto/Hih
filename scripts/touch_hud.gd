class_name TouchHUD
extends CanvasLayer
## Minimal mobile HUD. Civilian airliners use the original climb/dive rail;
## the F/A-18 keeps free-area swipe pitch and a compact long-press radial menu.

signal action(name: StringName)
signal maneuver_selected(kind: String)

const STICK_RADIUS := 110.0
const LOOK_SENS := 0.55
const BUTTON_RADIUS := 48.0
const FIRE_RADIUS := 58.0
const PLAYER_POSTURE_RADIUS := 34.0
const SPRINT_THRESHOLD := 0.85
const RADIAL_HOLD_TIME := 0.34
const RADIAL_INNER_RATIO := 0.30
const RADIAL_OUTER_RATIO := 1.12

const FIGHTER_RADIAL_ITEMS := [
	{"id": "afterburner", "label": "BURN"},
	{"id": "cannon", "label": "GUN"},
	{"id": "radar", "label": "RADAR"},
	{"id": "airbrake", "label": "BRAKE"},
	{"id": "countermeasure", "label": "FLARE"},
	{"id": "gear", "label": "GEAR"},
	{"id": "stability", "label": "SAS"},
	{"id": "maneuvers", "label": "MNV"},
]

const MANEUVER_ITEMS := [
	{"kind": "aileron_roll", "label": "AILERON"},
	{"kind": "barrel", "label": "BARREL"},
	{"kind": "loop", "label": "LOOP"},
	{"kind": "split_s", "label": "SPLIT-S"},
	{"kind": "immelmann", "label": "IMML"},
	{"kind": "cuban_eight", "label": "CUBAN"},
	{"kind": "half_cuban", "label": "HALF-C"},
	{"kind": "reverse_half_cuban", "label": "REV-C"},
	{"kind": "chandelle", "label": "CHAN"},
	{"kind": "wingover", "label": "WING"},
	{"kind": "hammerhead", "label": "HAMMER"},
	{"kind": "lazy_eight", "label": "LAZY-8"},
	{"kind": "cloverleaf", "label": "CLOVER"},
	{"kind": "knife_edge", "label": "KNIFE"},
	{"kind": "vertical_roll", "label": "V-ROLL"},
	{"kind": "snap_roll", "label": "SNAP"},
	{"kind": "rolling_turn", "label": "ROLL-T"},
	{"kind": "high_yoyo", "label": "HI-YOYO"},
	{"kind": "low_yoyo", "label": "LOW-YOYO"},
	{"kind": "scissors", "label": "SCISSOR"},
]

# State polled by game.gd.
var stick: Vector2 = Vector2.ZERO
var look_rel: Vector2 = Vector2.ZERO
var sprint_held: bool = false
var fire_held: bool = false
var flight_mode: bool = false
var fighter_mode: bool = false
var afterburner_held: bool = false
var gun_held: bool = false
var crouch_held: bool = false
var fighter_status: Dictionary = {}
var flight_scroll_value: float = 0.0
var flight_speed: float = 0.0
var flight_altitude: float = 0.0
var flight_throttle: float = 0.0

# Active touch indices.
var _stick_touch := -1
var _stick_origin := Vector2.ZERO
var _stick_knob := Vector2.ZERO
var _look_touch := -1
var _fire_touch := -1
var _flight_touch := -1

# Radial menu is opened by holding AUX. It can be selected by a second finger
# tap, or by dragging the holding finger to an item and releasing.
var _radial_anchor_touch := -1
var _radial_hold_elapsed := 0.0
var _radial_open := false
var _radial_page := 0 # 0 = systems, 1 = 20 manoeuvres
var _radial_hover := -1
var _radial_origin := Vector2.ZERO
var _radial_radius := 108.0

# Layout positions.
var _flight_track_x := 0.0
var _flight_top := 0.0
var _flight_bottom := 0.0
var _flight_thumb_y := 0.0
var _flight_track_width := 18.0
var _flight_hit_width := 94.0
var _btn_fire := Vector2.ZERO
var _btn_e := Vector2.ZERO
var _btn_f := Vector2.ZERO
var _btn_v := Vector2.ZERO
var _btn_sit := Vector2.ZERO
var _btn_sleep := Vector2.ZERO
var _btn_aux := Vector2.ZERO
var _pad: Control


class TouchPad extends Control:
	var hud
	func _draw() -> void:
		if hud != null:
			hud._draw_overlay(self)


func _ready() -> void:
	layer = 30
	_pad = TouchPad.new()
	_pad.hud = self
	_pad.anchor_right = 1.0
	_pad.anchor_bottom = 1.0
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pad)
	get_viewport().size_changed.connect(_resize)
	_resize()


func _process(delta: float) -> void:
	var want: bool = GameState.started and not GameState.paused
	if visible and not want:
		_clear_touches()
	visible = want
	if not visible:
		return
	if _radial_anchor_touch >= 0 and not _radial_open:
		_radial_hold_elapsed += delta
		if _radial_hold_elapsed >= RADIAL_HOLD_TIME:
			_radial_open = true
			_radial_page = 0
			_radial_hover = -1
			_radial_origin = _btn_aux
			_pad.queue_redraw()


func _clear_touches() -> void:
	_stick_touch = -1
	_look_touch = -1
	_fire_touch = -1
	_flight_touch = -1
	_radial_anchor_touch = -1
	_radial_hold_elapsed = 0.0
	_radial_open = false
	_radial_page = 0
	_radial_hover = -1
	stick = Vector2.ZERO
	look_rel = Vector2.ZERO
	sprint_held = false
	fire_held = false
	flight_scroll_value = 0.0
	afterburner_held = false
	gun_held = false
	crouch_held = false
	_flight_thumb_y = (_flight_top + _flight_bottom) * 0.5
	if _pad != null:
		_pad.queue_redraw()


func _resize() -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	_flight_track_x = size.x - maxf(56.0, minf(size.x, size.y) * 0.075)
	_flight_top = size.y * 0.22
	_flight_bottom = size.y * 0.78
	_flight_thumb_y = lerpf(_flight_bottom, _flight_top, (flight_scroll_value + 1.0) * 0.5)
	# Preserve the original flight axis and FIRE/EXIT locations.
	# Keep the on-foot controls where the original project placed them.
	_btn_fire = Vector2(size.x - 150.0, size.y - 150.0)
	_btn_e = Vector2(size.x - 150.0, size.y - 360.0)
	_btn_f = Vector2(size.x - 320.0, size.y - 300.0)
	_btn_v = Vector2(size.x - 320.0, size.y - 460.0)
	_btn_sit = Vector2(size.x * 0.66, size.y * 0.72)
	_btn_sleep = Vector2(size.x * 0.66, size.y * 0.87)
	# F/A-18 controls are a compact vertical HUD stack on the right edge.
	var fighter_margin: float = maxf(116.0, minf(140.0, size.x * 0.19))
	var fighter_x: float = size.x - fighter_margin
	_radial_radius = clampf(minf(size.x, size.y) * 0.22, 76.0, 94.0)
	if fighter_mode:
		_btn_fire = Vector2(fighter_x, size.y - maxf(72.0, minf(96.0, size.y * 0.12)))
		_btn_aux = Vector2(fighter_x, size.y - 224.0)
	if _radial_anchor_touch >= 0:
		_radial_origin = _btn_aux
	if _pad != null:
		_pad.queue_redraw()


func consume_look_rel() -> Vector2:
	var result: Vector2 = look_rel
	look_rel = Vector2.ZERO
	return result


func flight_axis() -> float:
	return flight_scroll_value


func set_flight_mode(active: bool) -> void:
	if flight_mode == active:
		return
	flight_mode = active
	_flight_touch = -1
	flight_scroll_value = 0.0
	_flight_thumb_y = (_flight_top + _flight_bottom) * 0.5
	if _pad != null:
		_pad.queue_redraw()


func set_fighter_mode(active: bool) -> void:
	if fighter_mode == active:
		return
	fighter_mode = active
	_radial_anchor_touch = -1
	_radial_open = false
	_radial_page = 0
	if not active:
		afterburner_held = false
		gun_held = false
	_resize()


func set_flight_telemetry(speed: float, altitude: float, throttle: float) -> void:
	flight_speed = maxf(0.0, speed)
	flight_altitude = maxf(0.0, altitude)
	flight_throttle = clampf(throttle, 0.0, 1.0)
	if (flight_mode or fighter_mode) and _pad != null:
		_pad.queue_redraw()


func set_fighter_status(status: Dictionary) -> void:
	fighter_status = status.duplicate(false)
	if fighter_mode and _pad != null:
		_pad.queue_redraw()


func owns_position(screen_position: Vector2) -> bool:
	if _radial_open or _radial_anchor_touch >= 0:
		return true
	if fighter_mode:
		return screen_position.distance_to(_btn_aux) <= 42.0 \
			or screen_position.distance_to(_btn_fire) <= FIRE_RADIUS + 8.0
	if flight_mode:
		if screen_position.distance_to(_btn_f) <= BUTTON_RADIUS + 8.0:
			return true
		return absf(screen_position.x - _flight_track_x) <= _flight_hit_width \
			and screen_position.y >= _flight_top - 72.0 \
			and screen_position.y <= _flight_bottom + 72.0
	return false

func _input(event: InputEvent) -> void:
	if not visible:
		if event is InputEventScreenTouch and not event.pressed:
			_release(event.index)
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position, event.relative)


func _press(index: int, position: Vector2) -> void:
	# A second finger can choose an item while the radial wheel is open.
	if fighter_mode and _radial_open:
		var picked: int = _radial_pick(position)
		if picked >= 0:
			_select_radial_item(picked)
		else:
			_close_radial()
		return

	# The fighter has no climb/dive rail: the original free-area vertical
	# swipe in game.gd remains responsible for pitch control.
	if fighter_mode:
		if position.distance_to(_btn_aux) <= 42.0:
			_radial_anchor_touch = index
			_radial_origin = _btn_aux
			_radial_hold_elapsed = 0.0
			_radial_open = false
			_radial_hover = -1
			return
		if position.distance_to(_btn_fire) < FIRE_RADIUS:
			fire_held = true
			_fire_touch = index
			_pad.queue_redraw()
			return
	elif flight_mode:
		if position.distance_to(_btn_f) < BUTTON_RADIUS:
			action.emit(&"suit")
			return
		# Original continuous climb/dive rail for civilian airliners only.
		if _flight_touch < 0 and absf(position.x - _flight_track_x) <= _flight_hit_width \
				and position.y >= _flight_top - 72.0 and position.y <= _flight_bottom + 72.0:
			_flight_touch = index
			_set_flight_scroll(position.y)
			return
	else:
		if position.distance_to(_btn_sit) <= PLAYER_POSTURE_RADIUS:
			action.emit(&"sit")
			return
		if position.distance_to(_btn_sleep) <= PLAYER_POSTURE_RADIUS:
			action.emit(&"sleep")
			return
		if position.distance_to(_btn_fire) < FIRE_RADIUS:
			fire_held = true
			_fire_touch = index
			_pad.queue_redraw()
			return
		if position.distance_to(_btn_e) < BUTTON_RADIUS:
			action.emit(&"interact")
			return
		if position.distance_to(_btn_f) < BUTTON_RADIUS:
			action.emit(&"suit")
			return
		if position.distance_to(_btn_v) < BUTTON_RADIUS:
			action.emit(&"summon")
			return

	# Left half: dynamic movement stick. Right half: camera drag.
	var size: Vector2 = get_viewport().get_visible_rect().size
	if position.x < size.x * 0.5 and _stick_touch < 0:
		_stick_touch = index
		_stick_origin = position
		_stick_knob = position
		_pad.queue_redraw()
		return
	if _look_touch < 0:
		_look_touch = index

func _release(index: int) -> void:
	if index == _radial_anchor_touch:
		if _radial_open and _radial_hover >= 0:
			_select_radial_item(_radial_hover)
		else:
			_close_radial()
		_radial_anchor_touch = -1
		_radial_hold_elapsed = 0.0
		return
	if index == _fire_touch:
		fire_held = false
		_fire_touch = -1
		_pad.queue_redraw()
	if index == _flight_touch:
		_flight_touch = -1
		flight_scroll_value = 0.0
		_flight_thumb_y = (_flight_top + _flight_bottom) * 0.5
		_pad.queue_redraw()
	if index == _stick_touch:
		_stick_touch = -1
		stick = Vector2.ZERO
		sprint_held = false
		_pad.queue_redraw()
	if index == _look_touch:
		_look_touch = -1


func _drag(index: int, position: Vector2, relative: Vector2) -> void:
	if index == _radial_anchor_touch:
		if _radial_open:
			_radial_hover = _radial_pick(position)
			_pad.queue_redraw()
		return
	if index == _stick_touch:
		var delta: Vector2 = position - _stick_origin
		if delta.length() > STICK_RADIUS:
			delta = delta.normalized() * STICK_RADIUS
		_stick_knob = _stick_origin + delta
		stick = Vector2(delta.x / STICK_RADIUS, -delta.y / STICK_RADIUS)
		sprint_held = stick.length() > SPRINT_THRESHOLD
		_pad.queue_redraw()
	elif index == _flight_touch:
		_set_flight_scroll(position.y)
	elif index == _look_touch:
		look_rel += relative * LOOK_SENS


func _set_flight_scroll(screen_y: float) -> void:
	var span: float = maxf(1.0, _flight_bottom - _flight_top)
	var clamped_y: float = clampf(screen_y, _flight_top, _flight_bottom)
	_flight_thumb_y = clamped_y
	# Top of rail = climb; bottom = dive. Held position keeps a steady pitch command.
	flight_scroll_value = clampf(1.0 - 2.0 * ((clamped_y - _flight_top) / span), -1.0, 1.0)
	_pad.queue_redraw()


func _radial_pick(position: Vector2) -> int:
	var delta: Vector2 = position - _radial_origin
	var distance: float = delta.length()
	if _radial_page == 0:
		if distance <= _radial_radius * 0.34:
			return FIGHTER_RADIAL_ITEMS.size() # center = EXIT
		if distance > _radial_radius * 1.13:
			return -1
		var sector_width: float = TAU / float(FIGHTER_RADIAL_ITEMS.size())
		var adjusted_angle: float = wrapf(delta.angle() + PI * 0.5 + sector_width * 0.5, 0.0, TAU)
		return int(floor(adjusted_angle / sector_width)) % FIGHTER_RADIAL_ITEMS.size()
	if distance <= _radial_radius * 0.36:
		return MANEUVER_ITEMS.size() # center = BACK
	if distance > _radial_radius * 1.06:
		return -1
	var ring: int = 0 if distance < _radial_radius * 0.72 else 1
	var width: float = TAU / 10.0
	var angle: float = wrapf(delta.angle() + PI * 0.5 + width * 0.5, 0.0, TAU)
	return ring * 10 + (int(floor(angle / width)) % 10)


func _select_radial_item(index: int) -> void:
	if _radial_page == 0:
		if index == FIGHTER_RADIAL_ITEMS.size():
			action.emit(&"suit")
			_close_radial()
			return
		match index:
			0:
				afterburner_held = not afterburner_held
				_close_radial()
			1:
				gun_held = not gun_held
				_close_radial()
			2:
				action.emit(&"fighter_radar")
				_close_radial()
			3:
				action.emit(&"fighter_airbrake")
				_close_radial()
			4:
				action.emit(&"fighter_countermeasure")
				_close_radial()
			5:
				action.emit(&"fighter_gear")
				_close_radial()
			6:
				action.emit(&"fighter_stability")
				_close_radial()
			7:
				_radial_page = 1
				_radial_hover = -1
				_radial_open = true
				# Release the long-press anchor so the maneuver wheel can be
				# selected with an ordinary tap after opening the submenu.
				_radial_anchor_touch = -1
				_radial_hold_elapsed = 0.0
				_pad.queue_redraw()
	else:
		if index == MANEUVER_ITEMS.size():
			_radial_page = 0
			_radial_hover = -1
			_radial_open = true
			_pad.queue_redraw()
			return
		if index >= 0 and index < MANEUVER_ITEMS.size():
			maneuver_selected.emit(String(MANEUVER_ITEMS[index].kind))
		_close_radial()


func _close_radial() -> void:
	_radial_open = false
	_radial_page = 0
	_radial_hover = -1
	_radial_hold_elapsed = 0.0
	if _pad != null:
		_pad.queue_redraw()


func _draw_overlay(pad: Control) -> void:
	var font := ThemeDB.fallback_font
	if _stick_touch >= 0:
		pad.draw_circle(_stick_origin, STICK_RADIUS, Color(1.0, 1.0, 1.0, 0.045))
		pad.draw_arc(_stick_origin, STICK_RADIUS, 0.0, TAU, 48, Color(0.78, 0.91, 0.93, 0.24), 1.5)
		pad.draw_circle(_stick_knob, 34.0, Color(0.48, 0.78, 0.78, 0.48))
		pad.draw_arc(_stick_knob, 34.0, 0.0, TAU, 40, Color(0.83, 0.94, 0.94, 0.68), 1.2)

	if flight_mode or fighter_mode:
		var telemetry_rect := Rect2(20.0, 18.0, 224.0, 82.0)
		pad.draw_rect(telemetry_rect, Color(0.012, 0.026, 0.036, 0.54), true)
		pad.draw_rect(telemetry_rect, Color(0.49, 0.72, 0.76, 0.22), false, 1.0)
		pad.draw_string(font, Vector2(34.0, 42.0), "SPD %03d KM/H" % int(flight_speed * 3.6),
			HORIZONTAL_ALIGNMENT_LEFT, 190.0, 14, Color(0.78, 0.90, 0.91, 0.86))
		pad.draw_string(font, Vector2(34.0, 64.0), "ALT %04d M" % int(flight_altitude),
			HORIZONTAL_ALIGNMENT_LEFT, 190.0, 14, Color(0.78, 0.90, 0.91, 0.86))
		pad.draw_string(font, Vector2(34.0, 86.0), "THR %02d%%" % int(flight_throttle * 100.0),
			HORIZONTAL_ALIGNMENT_LEFT, 190.0, 14, Color(0.80, 0.91, 0.83, 0.88))

	if flight_mode and not fighter_mode:
		# Keep the existing civilian aircraft vertical drag rail unchanged.
		var top := Vector2(_flight_track_x, _flight_top)
		var bottom := Vector2(_flight_track_x, _flight_bottom)
		pad.draw_line(top, bottom, Color(0.72, 0.82, 0.92, 0.20), _flight_track_width + 8.0, true)
		pad.draw_line(top, bottom, Color(0.25, 0.78, 0.95, 0.48), _flight_track_width, true)
		pad.draw_circle(top, 5.0, Color(0.55, 0.9, 1.0, 0.72))
		pad.draw_circle(bottom, 5.0, Color(1.0, 0.62, 0.28, 0.72))
		var thumb_color := Color(0.45, 0.92, 1.0, 0.92) if _flight_touch >= 0 else Color(0.88, 0.95, 1.0, 0.66)
		pad.draw_circle(Vector2(_flight_track_x, _flight_thumb_y), 22.0, Color(0.035, 0.065, 0.085, 0.66))
		pad.draw_arc(Vector2(_flight_track_x, _flight_thumb_y), 22.0, 0.0, TAU, 40, thumb_color, 2.0)
		pad.draw_string(font, Vector2(_flight_track_x - 42.0, _flight_top - 18.0), "CLIMB", HORIZONTAL_ALIGNMENT_CENTER, 84.0, 12, Color(0.66, 0.9, 1.0, 0.78))
		pad.draw_string(font, Vector2(_flight_track_x - 42.0, _flight_bottom + 28.0), "DIVE", HORIZONTAL_ALIGNMENT_CENTER, 84.0, 12, Color(1.0, 0.72, 0.52, 0.78))

	if fighter_mode:
		# Two restrained cockpit-style controls. Exit and all aircraft systems
		# are inside the long-press SYS wheel, so the screen stays uncluttered.
		_draw_fighter_fire(pad)
		_draw_fighter_system(pad)
	elif flight_mode:
		_draw_button(pad, _btn_f, 38.0, "EXIT", Color(0.80, 0.72, 0.49), false, 12)
	else:
		# On foot: keep the original contextual controls plus the two posture actions.
		_draw_button(pad, _btn_sit, PLAYER_POSTURE_RADIUS, "SIT", Color(0.42, 0.72, 0.66), false, 10)
		_draw_button(pad, _btn_sleep, PLAYER_POSTURE_RADIUS, "SLEEP", Color(0.49, 0.66, 0.82), false, 9)
		_draw_button(pad, _btn_fire, FIRE_RADIUS, "FIRE", Color(0.91, 0.42, 0.35), fire_held, 14)
		_draw_button(pad, _btn_e, 38.0, "E", Color(0.42, 0.72, 0.66), false, 14)
		_draw_button(pad, _btn_f, 38.0, "F", Color(0.80, 0.72, 0.49), false, 14)
		_draw_button(pad, _btn_v, 38.0, "V", Color(0.49, 0.68, 0.82), false, 14)

	if fighter_mode and _radial_open:
		_draw_radial_menu(pad)

func _draw_radial_menu(pad: Control) -> void:
	var font := ThemeDB.fallback_font
	var center: Vector2 = _radial_origin
	var outer: float = _radial_radius * RADIAL_OUTER_RATIO
	pad.draw_circle(center, outer, Color(0.018, 0.04, 0.058, 0.94))
	pad.draw_arc(center, outer, 0.0, TAU, 96, Color(0.30, 0.74, 0.79, 0.88), 2.0)
	pad.draw_circle(center, _radial_radius * 0.27, Color(0.07, 0.13, 0.16, 0.98))
	pad.draw_arc(center, _radial_radius * 0.27, 0.0, TAU, 48, Color(0.38, 0.66, 0.69, 0.88), 1.5)
	var center_text := "EXIT" if _radial_page == 0 else "BACK"
	pad.draw_string(font, center + Vector2(-42.0, 5.0), center_text, HORIZONTAL_ALIGNMENT_CENTER, 84.0, 13, Color(0.88, 0.97, 0.98, 0.98))

	if _radial_page == 0:
		for item_index in range(FIGHTER_RADIAL_ITEMS.size()):
			var angle: float = -PI * 0.5 + TAU * float(item_index) / float(FIGHTER_RADIAL_ITEMS.size())
			var item_center: Vector2 = center + Vector2(cos(angle), sin(angle)) * (_radial_radius * 0.76)
			var is_hovered: bool = item_index == _radial_hover
			var fill := Color(0.18, 0.52, 0.56, 0.98) if is_hovered else Color(0.08, 0.19, 0.22, 0.98)
			pad.draw_circle(item_center, 27.0, fill)
			pad.draw_arc(item_center, 27.0, 0.0, TAU, 32, Color(0.53, 0.80, 0.82, 0.9), 1.2)
			var label: String = String(FIGHTER_RADIAL_ITEMS[item_index].label)
			if item_index == 0 and afterburner_held:
				label = "BURN ON"
			elif item_index == 1 and gun_held:
				label = "GUN ON"
			var label_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 10)
			pad.draw_string(font, item_center - Vector2(label_size.x * 0.5, -4.0), label,
				HORIZONTAL_ALIGNMENT_LEFT, -1.0, 10, Color(0.94, 0.98, 0.98, 1.0))
	else:
		for item_index in range(MANEUVER_ITEMS.size()):
			var ring: int = 0 if item_index < 10 else 1
			var sector: int = item_index % 10
			var angle: float = -PI * 0.5 + TAU * float(sector) / 10.0
			var ring_radius: float = _radial_radius * (0.50 if ring == 0 else 0.87)
			var item_center: Vector2 = center + Vector2(cos(angle), sin(angle)) * ring_radius
			var is_hovered: bool = item_index == _radial_hover
			pad.draw_circle(item_center, 18.0, Color(0.20, 0.48, 0.52, 0.96) if is_hovered else Color(0.035, 0.085, 0.105, 0.94))
			pad.draw_arc(item_center, 18.0, 0.0, TAU, 28, Color(0.58, 0.77, 0.79, 0.70), 1.0)
			var label: String = String(MANEUVER_ITEMS[item_index].label)
			var label_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 8)
			pad.draw_string(font, item_center - Vector2(label_size.x * 0.5, -4.0), label,
				HORIZONTAL_ALIGNMENT_LEFT, -1.0, 8, Color(0.94, 0.98, 0.98, 1.0))


func _draw_fighter_fire(pad: Control) -> void:
	# Thin, low-opacity reticle rather than a large opaque mobile button.
	var center := _btn_fire
	var ring := Color(0.94, 0.47, 0.38, 0.78 if fire_held else 0.48)
	pad.draw_circle(center, 44.0, Color(0.015, 0.028, 0.038, 0.30 if not fire_held else 0.52))
	pad.draw_arc(center, 44.0, 0.0, TAU, 64, Color(0.82, 0.89, 0.91, 0.46), 1.1)
	pad.draw_arc(center, 39.0, -PI * 0.5, -PI * 0.5 + TAU * (0.86 if fire_held else 0.58),
		48, ring, 2.0)
	for tick in range(4):
		var a := -PI * 0.5 + float(tick) * PI * 0.5
		var direction := Vector2(cos(a), sin(a))
		pad.draw_line(center + direction * 48.0, center + direction * 53.0, ring, 1.2)
	var font := ThemeDB.fallback_font
	var text_size := font.get_string_size("FIRE", HORIZONTAL_ALIGNMENT_CENTER, -1.0, 11)
	pad.draw_string(font, center - Vector2(text_size.x * 0.5, -4.0), "FIRE",
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color(0.96, 0.93, 0.91, 0.92))


func _draw_fighter_system(pad: Control) -> void:
	# Small SYS latch: hold for 0.34 s to fan out the radial menu.
	var center := _btn_aux
	var active := _radial_open or _radial_anchor_touch >= 0
	var ring := Color(0.43, 0.82, 0.86, 0.88 if active else 0.58)
	pad.draw_circle(center, 26.0, Color(0.012, 0.03, 0.04, 0.28 if not active else 0.56))
	pad.draw_arc(center, 26.0, 0.0, TAU, 48, ring, 1.5)
	pad.draw_arc(center, 20.0, -PI * 0.5, -PI * 0.5 + TAU * (0.92 if active else 0.66),
		40, Color(0.62, 0.86, 0.88, 0.62), 1.1)
	var font := ThemeDB.fallback_font
	var text_size := font.get_string_size("SYS", HORIZONTAL_ALIGNMENT_CENTER, -1.0, 9)
	pad.draw_string(font, center - Vector2(text_size.x * 0.5, -3.5), "SYS",
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, 9, Color(0.88, 0.96, 0.97, 0.92))


func _draw_button(pad: Control, center: Vector2, radius: float, label: String,
		color: Color, pressed: bool, font_size: int = 16) -> void:
	var fill_alpha: float = 0.48 if pressed else 0.24
	pad.draw_circle(center, radius, Color(0.018, 0.032, 0.042, fill_alpha))
	pad.draw_arc(center, radius, 0.0, TAU, 48, Color(0.83, 0.91, 0.92, 0.52), 1.2)
	pad.draw_arc(center, radius - 3.0, -PI * 0.5, -PI * 0.5 + TAU * (0.82 if pressed else 0.58),
		40, Color(color.r, color.g, color.b, 0.86 if pressed else 0.52), 2.0)
	var font := ThemeDB.fallback_font
	var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1.0, font_size)
	pad.draw_string(font, center - Vector2(text_size.x * 0.5, -font_size * 0.34), label,
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color(0.91, 0.95, 0.95, 0.90))
