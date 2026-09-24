extends Control
# Draws touch controls, the release meter and the mute icon for NIGHTNET.
var m = null

func _process(_d):
	queue_redraw()

func _draw():
	if m == null:
		return
	var ink := Color(0.95, 0.93, 0.9, 1.0)
	# mute button
	var mc: Vector2 = m.mute_center()
	draw_circle(mc, 20.0, Color(0, 0, 0, 0.35))
	draw_arc(mc, 20.0, 0, TAU, 32, Color(1, 1, 1, 0.35), 1.5, true)
	var sp := PackedVector2Array([mc + Vector2(-9, -4), mc + Vector2(-4, -4), mc + Vector2(2, -10), mc + Vector2(2, 10), mc + Vector2(-4, 4), mc + Vector2(-9, 4)])
	draw_colored_polygon(sp, ink)
	if m.muted:
		draw_line(mc + Vector2(5, -5), mc + Vector2(13, 5), ink, 2.0, true)
		draw_line(mc + Vector2(13, -5), mc + Vector2(5, 5), ink, 2.0, true)
	else:
		draw_arc(mc + Vector2(3, 0), 6.0, -0.9, 0.9, 10, ink, 1.8, true)
		draw_arc(mc + Vector2(3, 0), 10.0, -0.9, 0.9, 12, Color(ink, 0.6), 1.8, true)
	if m.state != "play":
		return
	if m.show_touch:
		# joystick
		var r: float = m.joy_radius()
		var base: Vector2 = m.joy_origin if m.joy_idx != -1 else m.joy_home()
		var alpha := 0.55 if m.joy_idx != -1 else 0.22
		draw_circle(base, r, Color(0, 0, 0, alpha * 0.6))
		draw_arc(base, r, 0, TAU, 48, Color(1, 1, 1, alpha), 2.0, true)
		var knob: Vector2 = base + m.move_vec * r
		draw_circle(knob, r * 0.42, Color(1, 1, 1, alpha + 0.15))
		# shoot button
		var sc: Vector2 = m.shoot_center()
		var sr: float = m.shoot_radius()
		var hot: bool = m.shoot_held
		draw_circle(sc, sr, Color(0.55, 0.22, 0.9, 0.55 if hot else 0.32))
		draw_arc(sc, sr, 0, TAU, 48, Color(1, 1, 1, 0.7 if hot else 0.4), 2.5, true)
		m.draw_btn_label(self, sc, m.shot_hint())
	# release meter: curved bar beside the player, fills bottom -> top
	if m.meter_visible():
		var c: Vector2 = m.meter_screen_pos()
		var R: float = 46.0 * m.ui_scale()
		var start := PI * 0.38
		var span := -PI * 0.76
		draw_arc(c, R, start, start + span, 40, Color(0, 0, 0, 0.55), 10.0 * m.ui_scale(), true)
		var g0: float = m.green_lo()
		var g1: float = m.green_hi()
		draw_arc(c, R, start + span * g0, start + span * g1, 12, Color(0.2, 0.95, 0.45, 0.95), 10.0 * m.ui_scale(), true)
		var f: float = clamp(m.meter, 0.0, 1.0)
		var fc := Color(1.0, 0.62, 0.2, 0.95)
		if m.meter_result != "":
			fc = Color(0.2, 0.95, 0.45, 1.0) if m.meter_result == "green" else (Color(1.0, 0.85, 0.3, 1.0) if m.meter_result == "good" else Color(1.0, 0.3, 0.25, 1.0))
		if f > 0.001:
			draw_arc(c, R, start, start + span * f, 40, fc, 5.0 * m.ui_scale(), true)
		var tip: Vector2 = c + Vector2(cos(start + span * f), sin(start + span * f)) * R
		draw_circle(tip, 6.0 * m.ui_scale(), Color(1, 1, 1, 0.95))
