extends Node3D
# NIGHTNET - solo late-night hoops. Original build, all geometry, shaders and sound made in code.

const G := 9.8
const RIM_C := Vector3(0.0, 3.05, 1.575)
const RIM_R := 0.23
const RIM_TUBE := 0.018
const BALL_R := 0.12
const BOARD_Z := 1.215
const THREE_R := 6.75
const GAME_TIME := 60.0
const SHOT_CLOCK := 12.0
const SAVE_PATH := "user://nightnet.cfg"

var font: Font
var cam: Camera3D
var env: Environment
var floor_mat: ShaderMaterial
var ball_mat: ShaderMaterial
var net_mat: ShaderMaterial
var rim_mat: StandardMaterial3D
var crowd_mat: ShaderMaterial
var rim_node: Node3D
var net_node: MeshInstance3D
var player: Node3D
var torso: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var ball: MeshInstance3D
var ball_shadow: MeshInstance3D
var jumbo_score: Label3D
var jumbo_time: Label3D
var jumbo_shot: Label3D

# HUD
var hud: Control
var ui_root: Control
var lbl_score: Label
var lbl_time: Label
var lbl_shot: Label
var lbl_best: Label
var lbl_feed: Label
var lbl_feed2: Label
var lbl_btn: Label
var panel_title: Control
var panel_over: Control
var lbl_over_score: Label
var lbl_over_stats: Label
var lbl_over_best: Label

# state
var state := "title"
var score := 0
var best := 0
var game_t := GAME_TIME
var shot_t := SHOT_CLOCK
var makes := 0
var attempts := 0
var greens := 0
var streak := 0
var heat := 0.0
var buzzer_done := false
var over_wait := 0.0
var feed_t := 0.0

# player
var ppos := Vector3(1.2, 0.0, 8.2)
var pvel := Vector3.ZERO
var yaw := 0.0
var jump_y := 0.0
var run_phase := 0.0
var dribble_phase := 0.0
var shooting := false
var shot_kind := ""
var shot_timer := 0.0
var fill_time := 1.0
var meter := 0.0
var meter_result := ""
var released := false
var land_t := 0.0
var dunk_from := Vector3.ZERO
var dunk_to := Vector3.ZERO
var shot_from_dist := 0.0
var shot_pts := 2
var dunk_make := true
var qa_force_dunk_miss := false

# ball
var ball_state := "held"
var bpos := Vector3.ZERO
var bvel := Vector3.ZERO
var bspin_axis := Vector3.RIGHT
var bspin := 0.0
var touched_rim := false
var scored := false
var bounces := 0
var resolve_t := -1.0
var return_t := 0.0
var return_from := Vector3.ZERO
var flight_t := 0.0
var rim_flex := 0.0
var net_swish := 0.0
var shake := 0.0
var cam_look := Vector3(0, 2, 4)
var cam_pos_s := Vector3(0, 4, 14)

# input
var move_vec := Vector2.ZERO
var joy_idx := -1
var joy_origin := Vector2.ZERO
var shoot_idx := -1
var touch_shoot := false
var shoot_held := false
var prev_shoot := false
var muted := false
var show_touch := false

# audio
var sfx := {}
var players: Array = []
var amb: AudioStreamPlayer

# QA autoplay
var qa := false
var qa_out := ""
var qa_t := 0.0
var qa_steps: Array = []
var qa_i := 0
var qa_step_t := 0.0
var qa_caps := {}
var qa_pending: Array = []
var qa_release_at := -1.0
var qa_plan := "a"
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 7
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "--qa":
			qa = true
		elif a.begins_with("--plan="):
			qa_plan = a.substr(7)
		elif a == "--touchui":
			show_touch = true
		elif a.begins_with("--out="):
			qa_out = a.substr(6)
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("window.location.search", true)
		if typeof(q) == TYPE_STRING and String(q).find("qa=1") != -1:
			qa = true
	if OS.has_feature("web"):
		var tv = JavaScriptBridge.eval("(('ontouchstart' in window) || navigator.maxTouchPoints > 0) ? 1 : 0", true)
		if typeof(tv) != TYPE_NIL and int(tv) == 1:
			show_touch = true
	elif OS.has_feature("mobile"):
		show_touch = true
	font = load("res://fonts/oswald.ttf")
	_load_save()
	_build_world()
	_build_player()
	_build_ball()
	_build_ui()
	_build_audio()
	_set_mute(muted)
	yaw = _yaw_to_rim(ppos)
	bpos = ppos + Vector3(0.3, 0.6, -0.3)
	if qa:
		_qa_setup()

# ---------------------------------------------------------------- world
func _mat(c: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _build_world() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.035)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.28, 0.45)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.06, 0.05, 0.1)
	env.fog_density = 0.018
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	cam = Camera3D.new()
	cam.fov = 60
	cam.far = 120
	add_child(cam)

	# court floor
	var fm := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(20, 19)
	pm.subdivide_width = 8
	pm.subdivide_depth = 8
	fm.mesh = pm
	fm.position = Vector3(0, 0, 7.0)
	floor_mat = ShaderMaterial.new()
	floor_mat.shader = load("res://shaders/floor.gdshader")
	fm.material_override = floor_mat
	add_child(fm)
	var outer := MeshInstance3D.new()
	var om := PlaneMesh.new()
	om.size = Vector2(80, 80)
	outer.mesh = om
	outer.position = Vector3(0, -0.01, 8)
	outer.material_override = _mat(Color(0.03, 0.03, 0.05), 0.6)
	add_child(outer)

	# floor branding
	_floor_text("NIGHTNET", Vector3(0, 0.012, -0.75), 150, Color(0.85, 0.8, 0.95, 0.5), 0.0)
	_floor_text("N", Vector3(0, 0.012, 14.3), 260, Color(0.9, 0.85, 1.0, 0.45), PI)

	# hoop: stanchion, arm, backboard, rim, net
	var pad := _mat(Color(0.12, 0.07, 0.2), 0.8)
	var steel := _mat(Color(0.18, 0.18, 0.22), 0.4, 0.6)
	_box(Vector3(1.3, 1.0, 1.7), Vector3(0, 0.5, -1.9), pad)
	_box(Vector3(1.32, 0.1, 1.72), Vector3(0, 1.0, -1.9), _mat(Color(0.5, 0.22, 0.9), 0.6))
	_box(Vector3(0.24, 3.0, 0.24), Vector3(0, 2.5, -1.7), steel)
	var arm := _box(Vector3(0.18, 0.18, 2.9), Vector3(0, 3.75, -0.25), steel)
	arm.rotation.x = -0.05
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.7, 0.8, 1.0, 0.16)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic_specular = 1.0
	_box(Vector3(1.83, 1.07, 0.03), Vector3(0, 3.435, 1.2), glass)
	var white := _mat(Color(0.95, 0.95, 0.95), 0.5)
	white.emission_enabled = true
	white.emission = Color(0.3, 0.3, 0.32)
	_box(Vector3(1.87, 0.05, 0.05), Vector3(0, 3.97, 1.2), white)
	_box(Vector3(1.87, 0.05, 0.05), Vector3(0, 2.9, 1.2), white)
	_box(Vector3(0.05, 1.1, 0.05), Vector3(-0.92, 3.435, 1.2), white)
	_box(Vector3(0.05, 1.1, 0.05), Vector3(0.92, 3.435, 1.2), white)
	_box(Vector3(0.59, 0.04, 0.02), Vector3(0, 3.07, 1.218), white)
	_box(Vector3(0.59, 0.04, 0.02), Vector3(0, 3.5, 1.218), white)
	_box(Vector3(0.04, 0.45, 0.02), Vector3(-0.275, 3.285, 1.218), white)
	_box(Vector3(0.04, 0.45, 0.02), Vector3(0.275, 3.285, 1.218), white)
	rim_node = Node3D.new()
	rim_node.position = Vector3(0, RIM_C.y, 1.23)
	add_child(rim_node)
	rim_mat = _mat(Color(1.0, 0.32, 0.08), 0.35, 0.5)
	rim_mat.emission_enabled = true
	rim_mat.emission = Color(1.0, 0.3, 0.05)
	rim_mat.emission_energy_multiplier = 0.0
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = RIM_R - RIM_TUBE
	tm.outer_radius = RIM_R + RIM_TUBE
	tm.rings = 32
	tm.ring_segments = 10
	rim.mesh = tm
	rim.material_override = rim_mat
	rim.position = Vector3(0, 0, RIM_C.z - 1.23)
	rim_node.add_child(rim)
	_box(Vector3(0.12, 0.05, 0.12), Vector3(0, -0.01, 0.06), rim_mat, rim_node)
	net_node = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = RIM_R
	cm.bottom_radius = 0.14
	cm.height = 0.42
	cm.cap_top = false
	cm.cap_bottom = false
	cm.radial_segments = 24
	cm.rings = 6
	net_node.mesh = cm
	net_mat = ShaderMaterial.new()
	net_mat.shader = load("res://shaders/net.gdshader")
	net_node.material_override = net_mat
	net_node.position = Vector3(0, -0.22, RIM_C.z - 1.23)
	rim_node.add_child(net_node)

	# stands, ribbon boards, rack, jumbotron
	crowd_mat = ShaderMaterial.new()
	crowd_mat.shader = load("res://shaders/crowd.gdshader")
	for i in 7:
		var y := 0.6 + i * 0.75
		_box(Vector3(34, 0.75 + i * 0.0, 1.2), Vector3(0, y, -4.2 - i * 1.0), crowd_mat)
		_box(Vector3(1.2, 0.75, 26), Vector3(10.4 + i * 1.0, y, 8.0), crowd_mat)
		_box(Vector3(1.2, 0.75, 26), Vector3(-10.4 - i * 1.0, y, 8.0), crowd_mat)
	var ribbon := _mat(Color(0.05, 0.02, 0.08), 0.5)
	ribbon.emission_enabled = true
	ribbon.emission = Color(0.42, 0.15, 0.85)
	ribbon.emission_energy_multiplier = 0.9
	_box(Vector3(34, 0.35, 0.1), Vector3(0, 0.4, -3.55), ribbon)
	_box(Vector3(0.1, 0.35, 26), Vector3(9.75, 0.4, 8.0), ribbon)
	_box(Vector3(0.1, 0.35, 26), Vector3(-9.75, 0.4, 8.0), ribbon)
	for x in [-8.0, 0.0, 8.0]:
		var rl := Label3D.new()
		rl.text = "NIGHTNET  ·  AFTER HOURS"
		rl.font = font
		rl.font_size = 64
		rl.pixel_size = 0.004
		rl.modulate = Color(1.0, 0.92, 1.0)
		rl.position = Vector3(x, 0.4, -3.49)
		add_child(rl)
	for z in [2.0, 9.0]:
		for s in [-1, 1]:
			var rl2 := Label3D.new()
			rl2.text = "NIGHTNET"
			rl2.font = font
			rl2.font_size = 64
			rl2.pixel_size = 0.004
			rl2.modulate = Color(1.0, 0.92, 1.0)
			rl2.position = Vector3(9.69 * s, 0.4, z)
			rl2.rotation.y = -PI * 0.5 * s
			add_child(rl2)
	# ball rack on the sideline
	_box(Vector3(0.5, 0.05, 1.3), Vector3(8.35, 0.55, 4.0), steel)
	_box(Vector3(0.5, 0.05, 1.3), Vector3(8.35, 0.95, 4.0), steel)
	_box(Vector3(0.04, 1.0, 0.04), Vector3(8.12, 0.5, 3.4), steel)
	_box(Vector3(0.04, 1.0, 0.04), Vector3(8.58, 0.5, 4.6), steel)
	_box(Vector3(0.04, 1.0, 0.04), Vector3(8.12, 0.5, 4.6), steel)
	_box(Vector3(0.04, 1.0, 0.04), Vector3(8.58, 0.5, 3.4), steel)
	for i in 5:
		for tier in 2:
			var rb := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = BALL_R
			sm.height = BALL_R * 2
			rb.mesh = sm
			rb.position = Vector3(8.35, 0.7 + tier * 0.4, 3.52 + i * 0.24)
			rb.rotation = Vector3(i, i * 2.0, tier)
			rb.material_override = null
			add_child(rb)
			rb.set_meta("rack", true)
	# jumbotron
	var jb := Node3D.new()
	jb.position = Vector3(0, 10.5, 5.0)
	add_child(jb)
	_box(Vector3(3.6, 2.0, 3.6), Vector3.ZERO, _mat(Color(0.04, 0.04, 0.06), 0.4, 0.4), jb)
	var scr := _mat(Color(0.02, 0.01, 0.04), 0.3)
	scr.emission_enabled = true
	scr.emission = Color(0.1, 0.04, 0.2)
	_box(Vector3(3.3, 1.7, 0.02), Vector3(0, 0, 1.81), scr, jb)
	jumbo_score = _jumbo_label(jb, Vector3(0, 0.25, 1.83), 150, Color(1, 1, 1))
	jumbo_time = _jumbo_label(jb, Vector3(-1.05, -0.5, 1.83), 90, Color(1.0, 0.75, 0.3))
	jumbo_shot = _jumbo_label(jb, Vector3(1.05, -0.5, 1.83), 90, Color(1.0, 0.3, 0.25))
	var rlb := _mat(Color(0.05, 0.02, 0.08))
	rlb.emission_enabled = true
	rlb.emission = Color(0.5, 0.2, 1.0)
	for e in [Vector3(0, -1.02, 1.8), Vector3(0, -1.02, -1.8)]:
		_box(Vector3(3.62, 0.05, 0.05), e, rlb, jb)
	for e in [Vector3(1.8, -1.02, 0), Vector3(-1.8, -1.02, 0)]:
		_box(Vector3(0.05, 0.05, 3.62), e, rlb, jb)
	# shot clock above backboard
	_box(Vector3(0.7, 0.35, 0.2), Vector3(0, 4.25, 1.15), _mat(Color(0.03, 0.03, 0.04)))

	# lights: a few hard spots in a dark room, plus visible beams
	_spot(Vector3(0, 11, 3.2), Vector3(0, 0, 3.2), 26.0, 5.5, true, Color(1.0, 0.9, 0.78))
	_spot(Vector3(-3.5, 11, 9.0), Vector3(-2.0, 0, 8.0), 30.0, 3.2, false, Color(1.0, 0.86, 0.72))
	_spot(Vector3(3.5, 11, 9.0), Vector3(2.0, 0, 8.0), 30.0, 3.2, false, Color(1.0, 0.86, 0.72))
	_spot(Vector3(0, 9, 13.5), Vector3(0, 1.5, 6.0), 34.0, 1.6, false, Color(0.75, 0.7, 1.0))
	var beam_mat := ShaderMaterial.new()
	beam_mat.shader = load("res://shaders/beam.gdshader")
	for bp in [Vector3(0, 11, 3.2), Vector3(-3.5, 11, 9.0), Vector3(3.5, 11, 9.0)]:
		var bm := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.35
		cyl.bottom_radius = 4.6
		cyl.height = 11.0
		cyl.cap_top = false
		cyl.cap_bottom = false
		cyl.radial_segments = 32
		bm.mesh = cyl
		bm.material_override = beam_mat
		bm.position = bp - Vector3(0, 5.5, 0)
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bm)
		var lamp := _mat(Color(1, 1, 1))
		lamp.emission_enabled = true
		lamp.emission = Color(1.0, 0.92, 0.8)
		lamp.emission_energy_multiplier = 3.0
		var disc := _box(Vector3(0.8, 0.1, 0.8), bp + Vector3(0, 0.05, 0), lamp)
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _floor_text(t: String, pos: Vector3, size: int, c: Color, rot: float) -> void:
	var l := Label3D.new()
	l.text = t
	l.font = font
	l.font_size = size
	l.pixel_size = 0.005
	l.modulate = c
	l.position = pos
	l.rotation = Vector3(-PI * 0.5, rot, 0)
	l.shaded = false
	l.double_sided = false
	add_child(l)

func _jumbo_label(parent: Node3D, pos: Vector3, size: int, c: Color) -> Label3D:
	var l := Label3D.new()
	l.font = font
	l.font_size = size
	l.pixel_size = 0.006
	l.modulate = c
	l.position = pos
	l.outline_size = 0
	parent.add_child(l)
	return l

func _spot(pos: Vector3, target: Vector3, angle: float, energy: float, shadow: bool, c: Color) -> void:
	var s := SpotLight3D.new()
	s.position = pos
	add_child(s)
	s.look_at(target, Vector3.UP if absf((target - pos).normalized().y) < 0.99 else Vector3.FORWARD)
	s.spot_angle = angle
	s.spot_range = 26.0
	s.spot_attenuation = 0.6
	s.spot_angle_attenuation = 1.4
	s.light_energy = energy
	s.light_color = c
	s.shadow_enabled = shadow
	s.light_specular = 1.0

# ---------------------------------------------------------------- player
func _limb(parent: Node3D, pivot: Vector3, r: float, h: float, mat: Material) -> Node3D:
	var p := Node3D.new()
	p.position = pivot
	parent.add_child(p)
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = h
	cm.radial_segments = 12
	cm.rings = 4
	mi.mesh = cm
	mi.material_override = mat
	mi.position = Vector3(0, -h * 0.5 + r * 0.5, 0)
	p.add_child(mi)
	return p

func _build_player() -> void:
	player = Node3D.new()
	add_child(player)
	var skin := _mat(Color(0.42, 0.26, 0.17), 0.55)
	var kit := _mat(Color(0.93, 0.92, 0.95), 0.6)
	var trim := _mat(Color(0.48, 0.2, 0.85), 0.6)
	var shoe := _mat(Color(0.06, 0.06, 0.07), 0.4)
	torso = Node3D.new()
	torso.position = Vector3(0, 0.98, 0)
	player.add_child(torso)
	# shorts
	var shorts := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.2
	sc.bottom_radius = 0.24
	sc.height = 0.34
	shorts.mesh = sc
	shorts.material_override = kit
	shorts.position = Vector3(0, -0.05, 0)
	torso.add_child(shorts)
	_box(Vector3(0.44, 0.04, 0.3), Vector3(0, -0.2, 0), trim, torso)
	# jersey
	var chest := MeshInstance3D.new()
	var cc := CapsuleMesh.new()
	cc.radius = 0.19
	cc.height = 0.66
	chest.mesh = cc
	chest.material_override = kit
	chest.position = Vector3(0, 0.36, 0)
	chest.scale = Vector3(1.18, 1.0, 0.72)
	torso.add_child(chest)
	var num := Label3D.new()
	num.text = "11"
	num.font = font
	num.font_size = 120
	num.pixel_size = 0.0022
	num.modulate = Color(0.45, 0.18, 0.82)
	num.position = Vector3(0, 0.4, 0.145)
	num.shaded = true
	torso.add_child(num)
	var num2 := num.duplicate()
	num2.position = Vector3(0, 0.42, -0.145)
	num2.rotation.y = PI
	num2.pixel_size = 0.0014
	torso.add_child(num2)
	# neck + head
	var neck := MeshInstance3D.new()
	var nk := CylinderMesh.new()
	nk.top_radius = 0.05
	nk.bottom_radius = 0.06
	nk.height = 0.14
	neck.mesh = nk
	neck.material_override = skin
	neck.position = Vector3(0, 0.72, 0)
	torso.add_child(neck)
	head = Node3D.new()
	head.position = Vector3(0, 0.84, 0)
	torso.add_child(head)
	var hm := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.115
	hs.height = 0.25
	hm.mesh = hs
	hm.material_override = skin
	head.add_child(hm)
	var band := MeshInstance3D.new()
	var bt := TorusMesh.new()
	bt.inner_radius = 0.105
	bt.outer_radius = 0.125
	band.mesh = bt
	band.material_override = trim
	band.position = Vector3(0, 0.04, 0)
	head.add_child(band)
	var band_m := trim
	var sole := _mat(Color(0.96, 0.96, 0.95), 0.5)
	var hair := _mat(Color(0.05, 0.04, 0.04), 0.9)
	var hc := MeshInstance3D.new()
	var hsm := SphereMesh.new()
	hsm.radius = 0.12
	hsm.height = 0.13
	hsm.is_hemisphere = true
	hc.mesh = hsm
	hc.material_override = hair
	hc.position = Vector3(0, 0.03, -0.005)
	head.add_child(hc)
	# arms: shoulder -> Elbow -> Hand
	arm_l = _limb(torso, Vector3(-0.27, 0.6, 0), 0.058, 0.38, skin)
	arm_r = _limb(torso, Vector3(0.27, 0.6, 0), 0.058, 0.38, skin)
	for a in [arm_l, arm_r]:
		var sl := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.08
		sm.height = 0.16
		sl.mesh = sm
		sl.material_override = kit
		a.add_child(sl)
		var elb := _limb(a, Vector3(0, -0.33, 0), 0.05, 0.36, skin)
		elb.name = "Elbow"
		var wb := MeshInstance3D.new()
		var wc := CylinderMesh.new()
		wc.top_radius = 0.056
		wc.bottom_radius = 0.056
		wc.height = 0.07
		wb.mesh = wc
		wb.material_override = band_m
		wb.position = Vector3(0, -0.27, 0)
		elb.add_child(wb)
		var hand := Node3D.new()
		hand.name = "Hand"
		hand.position = Vector3(0, -0.33, 0)
		elb.add_child(hand)
		_box(Vector3(0.07, 0.11, 0.1), Vector3(0, -0.04, 0), skin, hand)
	# legs: hip -> Knee
	leg_l = _limb(torso, Vector3(-0.11, -0.12, 0), 0.075, 0.48, skin)
	leg_r = _limb(torso, Vector3(0.11, -0.12, 0), 0.075, 0.48, skin)
	for l in [leg_l, leg_r]:
		var sleg := MeshInstance3D.new()
		var slc := CylinderMesh.new()
		slc.top_radius = 0.1
		slc.bottom_radius = 0.09
		slc.height = 0.26
		sleg.mesh = slc
		sleg.material_override = kit
		sleg.position = Vector3(0, -0.1, 0)
		l.add_child(sleg)
		var knee := _limb(l, Vector3(0, -0.43, 0), 0.062, 0.46, skin)
		knee.name = "Knee"
		var sock := MeshInstance3D.new()
		var sk := CylinderMesh.new()
		sk.top_radius = 0.066
		sk.bottom_radius = 0.066
		sk.height = 0.14
		sock.mesh = sk
		sock.material_override = kit
		sock.position = Vector3(0, -0.33, 0)
		knee.add_child(sock)
		_box(Vector3(0.13, 0.08, 0.28), Vector3(0, -0.43, -0.05), shoe, knee)
		_box(Vector3(0.135, 0.025, 0.285), Vector3(0, -0.48, -0.05), sole, knee)
		_box(Vector3(0.14, 0.02, 0.06), Vector3(0, -0.4, -0.05), band_m, knee)
	# soft contact shadow blob
	var sh := MeshInstance3D.new()
	var shm := PlaneMesh.new()
	shm.size = Vector2(0.9, 0.9)
	sh.mesh = shm
	var shmat := StandardMaterial3D.new()
	shmat.albedo_color = Color(0, 0, 0, 0.45)
	shmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	shmat.albedo_texture = gt
	sh.material_override = shmat
	sh.position = Vector3(0, 0.005, 0)
	sh.name = "Blob"
	player.add_child(sh)

func _build_ball() -> void:
	ball_mat = ShaderMaterial.new()
	ball_mat.shader = load("res://shaders/ball.gdshader")
	ball = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = BALL_R
	sm.height = BALL_R * 2
	sm.radial_segments = 32
	sm.rings = 16
	ball.mesh = sm
	ball.material_override = ball_mat
	add_child(ball)
	for c in get_children():
		if c.has_meta("rack"):
			c.material_override = ball_mat
	ball_shadow = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.4, 0.4)
	ball_shadow.mesh = pm
	ball_shadow.material_override = player.get_node("Blob").material_override
	add_child(ball_shadow)

# ---------------------------------------------------------------- UI
func _ls(size: int, c := Color.WHITE, outline := 0) -> LabelSettings:
	var s := LabelSettings.new()
	s.font = font
	s.font_size = size
	s.font_color = c
	if outline > 0:
		s.outline_size = outline
		s.outline_color = Color(0, 0, 0, 0.6)
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 4
	s.shadow_offset = Vector2(0, 2)
	return s

func _label(parent: Control, text: String, s: LabelSettings, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.label_settings = s
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui_root = Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui_root)
	hud = Control.new()
	hud.set_script(load("res://hud.gd"))
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(hud)
	hud.m = self
	# top bar
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_top = 14
	bar.offset_left = 16
	bar.offset_right = -70
	bar.add_theme_constant_override("separation", 18)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(bar)
	lbl_score = _label(bar, "0", _ls(40, Color.WHITE), HORIZONTAL_ALIGNMENT_LEFT)
	lbl_time = _label(bar, "1:00", _ls(26, Color(1.0, 0.78, 0.35)), HORIZONTAL_ALIGNMENT_LEFT)
	lbl_shot = _label(bar, "12", _ls(26, Color(1.0, 0.36, 0.3)), HORIZONTAL_ALIGNMENT_LEFT)
	lbl_best = _label(bar, "", _ls(16, Color(0.75, 0.7, 0.85)), HORIZONTAL_ALIGNMENT_LEFT)
	for l in [lbl_time, lbl_shot, lbl_best]:
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl_feed = _label(ui_root, "", _ls(44, Color.WHITE, 6))
	lbl_feed.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	lbl_feed.offset_top = 96
	lbl_feed2 = _label(ui_root, "", _ls(20, Color(0.9, 0.86, 1.0), 4))
	lbl_feed2.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	lbl_feed2.offset_top = 152
	lbl_btn = _label(ui_root, "SHOOT", _ls(18, Color.WHITE))
	lbl_btn.size = Vector2(120, 30)
	# title
	panel_title = _panel()
	var t1 := _label(panel_title, "NIGHTNET", _ls(64, Color.WHITE, 0))
	var t2 := _label(panel_title, "after-hours solo hoops", _ls(20, Color(0.8, 0.7, 1.0)))
	var how := "Left thumb: drag to move\nRight thumb: hold SHOOT, let go at the top\nRelease in the green for a clean look\nDrive to the rim and tap to lay it in or dunk\n60 seconds. Beat your best."
	var t3 := _label(panel_title, how, _ls(17, Color(0.9, 0.88, 0.92)))
	var t4 := _label(panel_title, "TAP TO PLAY", _ls(26, Color(1.0, 0.7, 0.3)))
	var t5 := _label(panel_title, "desktop: WASD / arrows + hold Space", _ls(13, Color(0.6, 0.58, 0.68)))
	t4.name = "Blink"
	for l in [t1, t2, t3, t4, t5]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
	# game over
	panel_over = _panel()
	_label(panel_over, "FINAL", _ls(22, Color(0.8, 0.7, 1.0)))
	lbl_over_score = _label(panel_over, "0", _ls(96, Color.WHITE))
	lbl_over_stats = _label(panel_over, "", _ls(18, Color(0.9, 0.88, 0.92)))
	lbl_over_best = _label(panel_over, "", _ls(22, Color(1.0, 0.75, 0.35)))
	var again := _label(panel_over, "TAP TO RUN IT BACK", _ls(24, Color(1.0, 0.7, 0.3)))
	again.name = "Blink"
	panel_over.get_parent().visible = false
	hud.get_parent().move_child(hud, -1)

func _panel() -> Control:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.01, 0.05, 0.62)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(bg)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_CENTER)
	vb.custom_minimum_size = Vector2(340, 0)
	vb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vb.grow_vertical = Control.GROW_DIRECTION_BOTH
	vb.add_theme_constant_override("separation", 14)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(vb)
	return vb

func ui_scale() -> float:
	return 1.0

func mute_center() -> Vector2:
	var vs := get_viewport().get_visible_rect().size
	return Vector2(vs.x - 36, 38)

func joy_radius() -> float:
	return 58.0

func joy_home() -> Vector2:
	var vs := get_viewport().get_visible_rect().size
	return Vector2(96, vs.y - 120)

func shoot_center() -> Vector2:
	var vs := get_viewport().get_visible_rect().size
	return Vector2(vs.x - 92, vs.y - 120)

func shoot_radius() -> float:
	return 54.0

func shot_hint() -> String:
	if ball_state != "held" and not shooting:
		return "..."
	var d := _dist_to_rim(ppos)
	if d < 1.9:
		return "DUNK"
	if d < 3.0:
		return "LAYUP"
	return "SHOOT"

func draw_btn_label(_c: Control, sc: Vector2, t: String) -> void:
	lbl_btn.text = t
	lbl_btn.position = sc - lbl_btn.size * 0.5

func meter_visible() -> bool:
	return state == "play" and (shooting and shot_kind != "dunk") or (meter_result != "" and land_t > 0.0)

func meter_screen_pos() -> Vector2:
	var p := player.global_position + Vector3(0, 1.3 + jump_y, 0)
	return cam.unproject_position(p) + Vector2(34, 0)

func green_lo() -> float:
	return _green_center() - _green_half()

func green_hi() -> float:
	return _green_center() + _green_half()

func _green_center() -> float:
	return 0.78

func _green_half() -> float:
	var h := 0.05 if shot_kind == "jumper" else 0.09
	if shot_kind == "jumper" and shot_from_dist > 7.8:
		h = 0.035
	return h

# ---------------------------------------------------------------- audio (synthesised, soft, highs rolled off)
func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = 22050
	s.stereo = false
	var b := PackedByteArray()
	b.resize(samples.size() * 2)
	for i in samples.size():
		b.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	s.data = b
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = samples.size()
	return s

func _lp(x: PackedFloat32Array, cutoff: float) -> PackedFloat32Array:
	var a := 1.0 - exp(-TAU * cutoff / 22050.0)
	var y := 0.0
	var y2 := 0.0
	for i in x.size():
		y += a * (x[i] - y)
		y2 += a * (y - y2)
		x[i] = y2
	return x

func _norm(x: PackedFloat32Array, peak: float) -> PackedFloat32Array:
	var m := 0.0001
	for v in x:
		m = maxf(m, absf(v))
	for i in x.size():
		x[i] = x[i] / m * peak
	return x

func _synth(len_s: float, f: Callable) -> PackedFloat32Array:
	var n := int(len_s * 22050.0)
	var x := PackedFloat32Array()
	x.resize(n)
	for i in n:
		x[i] = f.call(float(i) / 22050.0)
	return x

func _build_audio() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 3
	# dribble: low rubber thump
	var dr := _synth(0.16, func(t): return sin(TAU * (95.0 - 120.0 * t) * t) * exp(-t * 32.0) + r.randf_range(-1, 1) * 0.15 * exp(-t * 90.0))
	sfx["dribble"] = _wav(_norm(_lp(dr, 900.0), 0.3))
	# rim: dull ring, no bright ping
	var rm := _synth(0.45, func(t): return (sin(TAU * 410.0 * t) * 0.6 + sin(TAU * 980.0 * t) * 0.3 + sin(TAU * 1530.0 * t) * 0.15) * exp(-t * 11.0) + r.randf_range(-1, 1) * 0.3 * exp(-t * 60.0))
	sfx["rim"] = _wav(_norm(_lp(rm, 2600.0), 0.22))
	# backboard: thud
	var bd := _synth(0.25, func(t): return sin(TAU * 150.0 * t) * exp(-t * 20.0) + r.randf_range(-1, 1) * 0.4 * exp(-t * 40.0))
	sfx["board"] = _wav(_norm(_lp(bd, 1200.0), 0.26))
	# swish: shaped soft noise
	var sw := _synth(0.42, func(t): return r.randf_range(-1, 1) * sin(PI * clampf(t / 0.42, 0.0, 1.0)) * (0.6 + 0.4 * sin(TAU * 9.0 * t)))
	sfx["swish"] = _wav(_norm(_lp(sw, 2400.0), 0.2))
	# floor bounce of a loose ball
	var fl := _synth(0.14, func(t): return sin(TAU * 120.0 * t) * exp(-t * 36.0))
	sfx["floor"] = _wav(_norm(_lp(fl, 800.0), 0.2))
	# buzzer: warm, not a klaxon
	var bz := _synth(0.7, func(t): return (sin(TAU * 196.0 * t) + 0.35 * sin(TAU * 392.0 * t) + 0.15 * sin(TAU * 588.0 * t)) * minf(1.0, t * 30.0) * minf(1.0, (0.7 - t) * 8.0))
	sfx["buzzer"] = _wav(_norm(_lp(bz, 1400.0), 0.2))
	# crowd swell for makes
	var ch := _synth(1.2, func(t): return r.randf_range(-1, 1) * sin(PI * clampf(t / 1.2, 0.0, 1.0)) * (0.7 + 0.3 * sin(TAU * 5.0 * t + sin(t * 17.0))))
	sfx["crowd"] = _wav(_norm(_lp(ch, 700.0), 0.2))
	# release tick
	var tk := _synth(0.05, func(t): return sin(TAU * 660.0 * t) * exp(-t * 80.0))
	sfx["tick"] = _wav(_norm(_lp(tk, 1800.0), 0.12))
	var gtk := _synth(0.22, func(t): return (sin(TAU * 523.0 * t) + sin(TAU * 784.0 * t) * 0.6) * exp(-t * 14.0))
	sfx["green"] = _wav(_norm(_lp(gtk, 2000.0), 0.14))
	# arena room tone loop
	var am := _synth(4.0, func(t): return r.randf_range(-1, 1))
	am = _lp(am, 260.0)
	var n := am.size()
	var fade := 2205
	for i in fade:
		var k := float(i) / fade
		am[i] = am[i] * k + am[n - fade + i] * (1.0 - k)
	am = am.slice(0, n - fade)
	amb = AudioStreamPlayer.new()
	amb.stream = _wav(_norm(am, 0.12), true)
	amb.volume_db = -14
	add_child(amb)
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)

func play(name: String, vol := 0.0, pitch := 1.0) -> void:
	if not sfx.has(name):
		return
	for p in players:
		if not p.playing:
			p.stream = sfx[name]
			p.volume_db = vol
			p.pitch_scale = pitch
			p.play()
			return

func _set_mute(v: bool) -> void:
	muted = v
	AudioServer.set_bus_mute(0, v)
	_save()

# ---------------------------------------------------------------- save
func _load_save() -> void:
	var c := ConfigFile.new()
	if c.load(SAVE_PATH) == OK:
		best = int(c.get_value("s", "best", 0))
		muted = bool(c.get_value("s", "muted", false))

func _save() -> void:
	if qa:
		return
	var c := ConfigFile.new()
	c.set_value("s", "best", best)
	c.set_value("s", "muted", muted)
	c.save(SAVE_PATH)

# ---------------------------------------------------------------- helpers
func _rim_floor() -> Vector3:
	return Vector3(RIM_C.x, 0, RIM_C.z)

func _dist_to_rim(p: Vector3) -> float:
	return Vector2(p.x - RIM_C.x, p.z - RIM_C.z).length()

func _yaw_to_rim(p: Vector3) -> float:
	var d := _rim_floor() - Vector3(p.x, 0, p.z)
	return atan2(-d.x, -d.z)

func _is_three(p: Vector3) -> bool:
	return _dist_to_rim(p) > THREE_R or absf(p.x) > 6.6

func _hand_r() -> Vector3:
	return arm_r.get_node("Elbow/Hand").to_global(Vector3(0, -0.05, 0))

func _hand_l() -> Vector3:
	return arm_l.get_node("Elbow/Hand").to_global(Vector3(0, -0.05, 0))

func feed(a: String, b := "", c := Color.WHITE) -> void:
	lbl_feed.text = a
	lbl_feed.label_settings.font_color = c
	lbl_feed2.text = b
	feed_t = 1.6

# ---------------------------------------------------------------- flow
func start_game() -> void:
	state = "play"
	score = 0
	game_t = GAME_TIME
	shot_t = SHOT_CLOCK
	makes = 0
	attempts = 0
	greens = 0
	streak = 0
	heat = 0.0
	buzzer_done = false
	over_wait = 0.0
	ppos = Vector3(1.2, 0, 8.2)
	pvel = Vector3.ZERO
	ball_state = "held"
	shooting = false
	jump_y = 0.0
	meter_result = ""
	panel_title.get_parent().visible = false
	panel_over.get_parent().visible = false
	if not amb.playing:
		amb.play()
	feed("TIP-OFF", "60 seconds on the clock", Color(1.0, 0.75, 0.35))

func end_game() -> void:
	state = "over"
	var new_best := score > best
	if new_best:
		best = score
		_save()
	lbl_over_score.text = str(score)
	var pct := 0 if attempts == 0 else int(round(100.0 * makes / attempts))
	lbl_over_stats.text = "%d / %d made  ·  %d%%\n%d green releases" % [makes, attempts, pct, greens]
	lbl_over_best.text = "NEW BEST" if new_best and score > 0 else "best  %d" % best
	panel_over.get_parent().visible = true
	shoot_held = false
	touch_shoot = false
	joy_idx = -1
	shoot_idx = -1
	move_vec = Vector2.ZERO
	if qa:
		qa_event("over", 0.6)

# ---------------------------------------------------------------- input
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var pos: Vector2 = e.position
		if e.pressed:
			if pos.distance_to(mute_center()) < 34.0:
				_set_mute(not muted)
				return
			if state != "play":
				if state == "over" and over_wait < 0.8:
					return
				start_game()
				return
			var vs := get_viewport().get_visible_rect().size
			if pos.x < vs.x * 0.5 and joy_idx == -1:
				joy_idx = e.index
				joy_origin = pos
				move_vec = Vector2.ZERO
			elif pos.x >= vs.x * 0.5 and shoot_idx == -1:
				shoot_idx = e.index
				touch_shoot = true
		else:
			if e.index == joy_idx:
				joy_idx = -1
				move_vec = Vector2.ZERO
			if e.index == shoot_idx:
				shoot_idx = -1
				touch_shoot = false
	elif e is InputEventScreenDrag:
		if e.index == joy_idx:
			var v: Vector2 = (e.position - joy_origin) / joy_radius()
			if v.length() > 1.0:
				joy_origin += (e.position - joy_origin) - v.normalized() * joy_radius()
				v = v.normalized()
			move_vec = v
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_M:
			_set_mute(not muted)
		elif state != "play" and (e.keycode == KEY_SPACE or e.keycode == KEY_ENTER):
			if state == "over" and over_wait < 0.8:
				return
			start_game()

func _read_input() -> void:
	if qa:
		return
	var k := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		k.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		k.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		k.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		k.y += 1
	if k != Vector2.ZERO:
		move_vec = k.normalized()
	elif joy_idx == -1:
		move_vec = Vector2.ZERO
	shoot_held = touch_shoot or Input.is_key_pressed(KEY_SPACE)

# ---------------------------------------------------------------- main loop
func _process(dt: float) -> void:
	dt = minf(dt, 1.0 / 20.0)
	if qa:
		_qa_tick(dt)
	_read_input()
	if state == "play":
		_tick_clocks(dt)
		_tick_player(dt)
	elif state == "over":
		over_wait += dt
	else:
		_attract(dt)
	_tick_ball(dt)
	_pose_player(dt)
	_tick_fx(dt)
	_tick_camera(dt)
	_tick_ui(dt)
	prev_shoot = shoot_held

func _attract(dt: float) -> void:
	# title screen: the player idles and dribbles at the top of the key
	dribble_phase += dt * 1.6
	yaw = lerp_angle(yaw, _yaw_to_rim(ppos), 1.0 - exp(-dt * 4.0))

func _tick_clocks(dt: float) -> void:
	if game_t > 0.0:
		game_t = maxf(0.0, game_t - dt)
		if ball_state == "held" and not shooting:
			shot_t -= dt
			if shot_t <= 0.0:
				shot_t = SHOT_CLOCK
				streak = 0
				play("buzzer", -10.0)
				feed("SHOT CLOCK", "streak reset", Color(1.0, 0.4, 0.3))
	if game_t <= 0.0:
		if not buzzer_done:
			buzzer_done = true
			play("buzzer", -4.0)
			if ball_state == "shot":
				feed("BUZZER", "ball's in the air...", Color(1.0, 0.75, 0.35))
		var busy := ball_state == "shot" or (shooting and released) or (shot_kind == "dunk" and shooting)
		if not busy:
			if shooting and not released:
				shooting = false
			end_game()

func _tick_player(dt: float) -> void:
	# camera-relative movement
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var right := cam.global_transform.basis.x
	right.y = 0
	right = right.normalized()
	var want := (right * move_vec.x + fwd * -move_vec.y)
	var spd := 5.2
	if shooting:
		want *= 0.0 if shot_kind != "dunk" else 0.0
	if game_t <= 0.0:
		want = Vector3.ZERO
	pvel = pvel.lerp(want * spd, 1.0 - exp(-dt * 10.0))
	if not (shooting and shot_kind == "dunk"):
		ppos += pvel * dt
	ppos.x = clampf(ppos.x, -7.8, 7.8)
	ppos.z = clampf(ppos.z, 0.25, 14.0)
	# keep out of the stanchion / under-rim pole
	var hr := Vector2(ppos.x - RIM_C.x, ppos.z - RIM_C.z)
	if hr.length() < 0.55 and not shooting:
		hr = hr.normalized() * 0.55 if hr.length() > 0.01 else Vector2(0, 0.55)
		ppos.x = RIM_C.x + hr.x
		ppos.z = RIM_C.z + hr.y
	var speed := Vector2(pvel.x, pvel.z).length()
	run_phase += dt * speed * 2.4
	dribble_phase += dt * (1.6 + speed * 0.28)
	# facing: movement direction while running, the rim otherwise
	var target_yaw := _yaw_to_rim(ppos)
	if speed > 1.2 and not shooting:
		target_yaw = atan2(-pvel.x, -pvel.z)
		# drift back toward the rim when running roughly at it
	yaw = lerp_angle(yaw, target_yaw, 1.0 - exp(-dt * (14.0 if shooting else 9.0)))

	# shot start
	if shoot_held and not prev_shoot and ball_state == "held" and not shooting and game_t > 0.0:
		_begin_shot()
	if shooting:
		_tick_shot(dt)

func _begin_shot() -> void:
	var d := _dist_to_rim(ppos)
	shooting = true
	released = false
	shot_timer = 0.0
	meter = 0.0
	meter_result = ""
	land_t = 0.0
	shot_from_dist = d
	shot_pts = 3 if _is_three(ppos) else 2
	if d < 1.9:
		shot_kind = "dunk"
		dunk_from = ppos
		var away := Vector3(ppos.x - RIM_C.x, 0, ppos.z - RIM_C.z)
		away = away.normalized() if away.length() > 0.05 else Vector3(0, 0, 1)
		dunk_to = Vector3(RIM_C.x, 0, RIM_C.z) + away * 0.62
		fill_time = 0.72
		shot_pts = 2
		var sp := Vector2(pvel.x, pvel.z).length()
		var chance := 0.72 if sp < 1.5 else 0.9
		if streak >= 4:
			chance = 0.97
		dunk_make = rng.randf() < chance and not qa_force_dunk_miss
		if qa:
			for i in 6:
				qa_pending.append({"at": qa_t + 0.08 + i * 0.12, "name": "dunkseq_%d_%d" % [attempts, i]})
	elif d < 3.0:
		shot_kind = "layup"
		fill_time = 0.62
	else:
		shot_kind = "jumper"
		fill_time = 0.95 + clampf((d - 5.0) * 0.02, 0.0, 0.1)
	play("tick", -8.0, 0.9)

func _tick_shot(dt: float) -> void:
	shot_timer += dt
	if shot_kind == "dunk":
		var u: float = clampf(shot_timer / fill_time, 0.0, 1.0)
		var e := u * u * (3.0 - 2.0 * u)
		ppos = dunk_from.lerp(dunk_to, minf(1.0, e * 1.25))
		jump_y = sin(PI * u) * 0.98
		yaw = lerp_angle(yaw, _yaw_to_rim(dunk_from), 0.3)
		if u >= 0.56 and not released:
			released = true
			var away := (Vector3(ppos.x, 0, ppos.z) - _rim_floor()).normalized()
			if dunk_make:
				bpos = Vector3(RIM_C.x, RIM_C.y + 0.28, RIM_C.z) + away * 0.04
				bvel = Vector3(0, -5.5, 0)
			else:
				# jammed off the front rim
				bpos = RIM_C + away * (RIM_R + 0.02) + Vector3(0, 0.2, 0)
				bvel = away * 0.6 + Vector3(0, -4.5, 0)
			_launch_common()
			shot_pts = 2
			rim_flex = 1.0
			shake = 0.45 if dunk_make else 0.25
			meter_result = "green" if dunk_make else "bad"
			play("board", -4.0, 0.8)
			if dunk_make:
				feed("SLAM", "", Color(1.0, 0.6, 0.25))
			else:
				feed("RIMMED OUT", "jam it on the move", Color(1.0, 0.4, 0.3))
			if qa:
				qa_event("dunk", 0.02)
		if u >= 1.0:
			shooting = false
			jump_y = 0.0
		return
	if not released:
		meter = shot_timer / fill_time
		var up: float = clampf(shot_timer / (fill_time * 0.8), 0.0, 1.0)
		jump_y = sin(clampf((shot_timer - 0.08) / (fill_time * 1.25), 0.0, 1.0) * PI) * (0.45 if shot_kind == "jumper" else 0.6)
		if qa and qa_release_at > 0.0 and meter >= qa_release_at:
			shoot_held = false
			qa_release_at = -1.0
		if qa and meter >= 0.5 and not qa_caps.has("meter_" + str(attempts)):
			qa_caps["meter_" + str(attempts)] = true
			qa_event("meter", 0.0)
		if not shoot_held or meter >= 1.12:
			_release()
	else:
		land_t += dt
		jump_y = maxf(0.0, jump_y - dt * 2.2)
		if land_t > 0.45:
			shooting = false
			jump_y = 0.0

func _release() -> void:
	released = true
	land_t = 0.0
	attempts += 1
	var diff := meter - _green_center()
	var ad := absf(diff)
	var gh := _green_half()
	var dir := Vector3(RIM_C.x - ppos.x, 0, RIM_C.z - ppos.z).normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	var err_long := 0.0
	var err_side := 0.0
	var dist_k := 1.0 + maxf(0.0, shot_from_dist - 7.0) * 0.18
	if ad <= gh:
		meter_result = "green"
		greens += 1
		err_long = rng.randf_range(-0.025, 0.025)
		err_side = rng.randf_range(-0.02, 0.02)
		play("green", -6.0)
	elif ad <= gh * 2.6:
		meter_result = "good"
		err_long = signf(diff) * rng.randf_range(0.06, 0.15) * dist_k
		err_side = rng.randf_range(-0.07, 0.07) * dist_k
	else:
		meter_result = "bad"
		err_long = signf(diff) * rng.randf_range(0.18, 0.36) * dist_k
		err_side = rng.randf_range(-0.14, 0.14) * dist_k
	if pvel.length() > 2.0:
		err_side += rng.randf_range(-0.08, 0.08)
	var target := RIM_C + dir * err_long + side * err_side + Vector3(0, 0.02, 0)
	var p0 := _hand_r() + Vector3(0, 0.12, 0) - dir * 0.02
	var theta := deg_to_rad(52.0 if shot_kind == "jumper" else 60.0)
	var D := Vector2(target.x - p0.x, target.z - p0.z).length()
	var dy := target.y - p0.y
	var T := sqrt(maxf(0.1, 2.0 * (D * tan(theta) - dy) / G))
	var hv := Vector3(target.x - p0.x, 0, target.z - p0.z) / T
	var vy := (dy + 0.5 * G * T * T) / T
	bpos = p0
	bvel = hv + Vector3(0, vy, 0)
	_launch_common()
	var tag: String = {"green": "GREEN", "good": ("SLIGHTLY EARLY" if diff < 0 else "SLIGHTLY LATE"), "bad": ("EARLY" if diff < 0 else "LATE")}[meter_result]
	var col := Color(0.3, 1.0, 0.5) if meter_result == "green" else (Color(1.0, 0.85, 0.35) if meter_result == "good" else Color(1.0, 0.4, 0.3))
	feed(tag, "", col)
	if qa:
		qa_event("release", 0.0)

func _launch_common() -> void:
	ball_state = "shot"
	touched_rim = false
	scored = false
	bounces = 0
	resolve_t = -1.0
	flight_t = 0.0
	shot_t = SHOT_CLOCK
	bspin_axis = Vector3(-bvel.z, 0, bvel.x).normalized() if Vector2(bvel.x, bvel.z).length() > 0.1 else Vector3.RIGHT
	bspin = -12.0
	if shot_kind == "dunk":
		attempts += 1

# ---------------------------------------------------------------- ball
func _tick_ball(dt: float) -> void:
	match ball_state:
		"held":
			_ball_in_hand(dt)
		"shot", "loose":
			var steps := 8
			var h := dt / steps
			for i in steps:
				_ball_step(h)
			flight_t += dt
			ball.rotate(bspin_axis, bspin * dt)
			if resolve_t >= 0.0:
				resolve_t += dt
				if resolve_t > 0.9:
					ball_state = "return"
					return_t = 0.0
					return_from = bpos
			elif flight_t > 4.0:
				_resolve_miss()
				resolve_t = 0.5
		"return":
			return_t += dt
			var u: float = clampf(return_t / 0.5, 0.0, 1.0)
			var to := _hand_r() + Vector3(0, -0.1, -0.1)
			var mid := (return_from + to) * 0.5 + Vector3(0, 1.2, 0)
			var a := return_from.lerp(mid, u)
			var b := mid.lerp(to, u)
			bpos = a.lerp(b, u)
			ball.rotate(Vector3.RIGHT, dt * 8.0)
			if u >= 1.0:
				ball_state = "held"
				shot_t = SHOT_CLOCK
	ball.global_position = bpos
	ball_shadow.global_position = Vector3(bpos.x, 0.006, bpos.z)
	var hgt: float = clampf(bpos.y / 4.0, 0.0, 1.0)
	ball_shadow.scale = Vector3.ONE * (1.0 + hgt * 1.4)
	ball_shadow.transparency = hgt * 0.7

var _last_dribble_b := 0.0
func _ball_in_hand(_dt: float) -> void:
	if shooting and shot_kind != "dunk":
		var k: float = clampf(shot_timer / 0.14, 0.0, 1.0)
		var hold := _hand_r() + Vector3(0, 0.11, 0) + player.global_transform.basis.z * -0.04
		bpos = bpos.lerp(hold, k)
		return
	if shooting and shot_kind == "dunk":
		bpos = _hand_r() + Vector3(0, 0.1, 0)
		return
	var b := fmod(dribble_phase, 1.0)
	if b < _last_dribble_b:
		play("dribble", -9.0 if state == "play" else -16.0, rng.randf_range(0.95, 1.05))
	_last_dribble_b = b
	# the ball leaves and returns to the right hand: top of the bounce sits just under the palm
	var hand := _hand_r()
	var top: float = hand.y - BALL_R - 0.02
	var y: float = top - (top - BALL_R) * (1.0 - pow(2.0 * b - 1.0, 2.0))
	var lead := player.global_transform.basis.z * -0.06 * clampf(Vector2(pvel.x, pvel.z).length() / 5.0, 0.0, 1.0)
	bpos = Vector3(hand.x, y, hand.z) + lead
	ball.rotate(player.global_transform.basis.x, _dt * 6.0)

func _ball_step(h: float) -> void:
	var prev := bpos
	bvel.y -= G * h
	bpos += bvel * h
	# backboard (front face)
	if bpos.z - BALL_R < BOARD_Z and prev.z - BALL_R >= BOARD_Z - 0.02 and absf(bpos.x) < 0.93 and bpos.y > 2.88 and bpos.y < 4.0 and bvel.z < 0.0:
		bpos.z = BOARD_Z + BALL_R
		bvel.z = -bvel.z * 0.55
		bvel.x *= 0.85
		bvel.y *= 0.9
		play("board", -10.0 + clampf(absf(bvel.z) * 1.5, 0.0, 6.0))
		touched_rim = true
	# rim as a torus
	var q := bpos - RIM_C
	var hq := Vector2(q.x, q.z)
	var r := hq.length()
	if r > 0.0001:
		var ring := RIM_C + Vector3(q.x / r * RIM_R, 0, q.z / r * RIM_R)
		var d := bpos - ring
		var dl := d.length()
		var lim := BALL_R + RIM_TUBE
		if dl < lim and dl > 0.0001:
			var n := d / dl
			bpos = ring + n * lim
			var vn := bvel.dot(n)
			if vn < 0.0:
				var impact := -vn
				bvel -= n * vn * 1.55
				bvel *= 0.86
				if impact > 0.6:
					play("rim", -14.0 + clampf(impact * 2.0, 0.0, 8.0), rng.randf_range(0.92, 1.06))
					rim_flex = maxf(rim_flex, clampf(impact * 0.15, 0.0, 0.5))
				touched_rim = true
				if qa and ball_state == "shot" and not qa_caps.has("rim_" + str(attempts)):
					qa_caps["rim_" + str(attempts)] = true
					qa_event("rim", 0.05)
	# stanchion arm / board top: crude, keep ball from passing through the board from above
	# score: crosses rim plane downward inside the ring
	if ball_state == "shot" and not scored and prev.y >= RIM_C.y and bpos.y < RIM_C.y:
		var rr := Vector2(bpos.x - RIM_C.x, bpos.z - RIM_C.z).length()
		if rr < RIM_R - 0.03:
			_score()
	# floor
	if bpos.y < BALL_R:
		bpos.y = BALL_R
		if bvel.y < 0.0:
			if absf(bvel.y) > 1.0:
				play("floor", -8.0 - bounces * 3.0)
			bvel.y = -bvel.y * 0.72
			bvel.x *= 0.9
			bvel.z *= 0.9
			bounces += 1
			if ball_state == "shot" and not scored:
				_resolve_miss()
			if resolve_t < 0.0:
				resolve_t = 0.0
	# stands / walls
	if absf(bpos.x) > 9.5:
		bpos.x = signf(bpos.x) * 9.5
		bvel.x = -bvel.x * 0.5
	if bpos.z < -3.4:
		bpos.z = -3.4
		bvel.z = -bvel.z * 0.5
	if bpos.z > 16.0:
		bpos.z = 16.0
		bvel.z = -bvel.z * 0.5

func _score() -> void:
	scored = true
	resolve_t = 0.0
	ball_state = "loose"
	makes += 1
	streak += 1
	var pts := shot_pts
	var hot := streak >= 4
	if hot:
		pts += 1
	score += pts
	net_swish = 1.0
	play("swish", -6.0)
	play("crowd", -12.0 + mini(streak, 5) * 1.0)
	var head_txt := "+%d" % pts
	var sub := ""
	if shot_kind == "dunk":
		head_txt = "SLAM  +%d" % pts
	elif not touched_rim:
		head_txt = "SWISH  +%d" % pts
		shake = maxf(shake, 0.12)
	else:
		sub = "friendly roll"
	if shot_pts == 3 and shot_kind != "dunk":
		sub = "from deep" if sub == "" else sub
	if streak == 4:
		sub = "HEATING UP - makes worth +1"
	elif hot:
		sub = "on fire x%d" % streak
	feed(head_txt, sub, Color(0.35, 1.0, 0.55) if not hot else Color(1.0, 0.55, 0.2))
	if qa:
		qa_event("score", 0.12)

func _resolve_miss() -> void:
	if ball_state != "shot":
		return
	ball_state = "loose"
	if streak >= 4:
		feed("COOLED OFF", "streak over", Color(0.6, 0.75, 1.0))
	else:
		feed("MISS", "", Color(0.8, 0.8, 0.85))
	streak = 0

# ---------------------------------------------------------------- animation
func _arm(a: Node3D, sh: float, elb: float, side: float = 0.0) -> void:
	a.rotation = Vector3(sh, 0, side)
	a.get_node("Elbow").rotation.x = elb

func _leg(l: Node3D, hip: float, knee: float) -> void:
	l.rotation.x = hip
	l.get_node("Knee").rotation.x = -knee

func _pose_player(dt: float) -> void:
	player.position = Vector3(ppos.x, 0, ppos.z)
	player.rotation.y = yaw
	var speed := Vector2(pvel.x, pvel.z).length()
	var run := clampf(speed / 4.0, 0.0, 1.0)
	var crouch := 0.05  # athletic stance
	if shooting and not released and shot_kind != "dunk":
		crouch += 0.12 * (1.0 - clampf(shot_timer / 0.18, 0.0, 1.0)) * clampf(shot_timer / 0.06, 0.0, 1.0)
	torso.position.y = 0.98 + jump_y - crouch - 0.03 * absf(sin(run_phase * PI)) * run
	torso.rotation.x = -0.08 - 0.12 * run
	var sw := sin(run_phase * PI) * 0.75 * run
	var air := clampf(jump_y / 0.5, 0.0, 1.0)
	var kb := 0.25 + crouch * 2.5
	_leg(leg_l, sw + 0.12 + air * 0.35, kb + maxf(0.0, -sw) * 1.1 + air * 0.4)
	_leg(leg_r, -sw + 0.12 + air * 0.15, kb + maxf(0.0, sw) * 1.1 + air * 0.2)
	head.rotation.x = 0.0
	if shooting and shot_kind == "dunk":
		var u: float = clampf(shot_timer / fill_time, 0.0, 1.0)
		var reach: float = lerpf(1.2, 3.05, clampf(u / 0.5, 0.0, 1.0))
		var e := lerpf(0.9, 0.1, clampf(u / 0.5, 0.0, 1.0))
		if u > 0.56:
			reach = lerpf(3.05, 2.2, clampf((u - 0.56) / 0.3, 0.0, 1.0))
			e = lerpf(0.1, 0.7, clampf((u - 0.56) / 0.3, 0.0, 1.0))
		_arm(arm_r, reach, e, 0.05)
		_arm(arm_l, reach * 0.55, 0.5, -0.35)
		head.rotation.x = 0.25
		# knee drive: lead knee up, trail leg long
		_leg(leg_l, 1.3 * air, 1.5 * air)
		_leg(leg_r, -0.25 * air, 0.3)
		return
	if shooting and shot_kind != "dunk":
		var k: float = clampf(shot_timer / 0.2, 0.0, 1.0)
		if shot_kind == "layup":
			_arm(arm_r, lerpf(0.6, 2.8, k), lerpf(1.0, 0.15, k), 0.0)
			_arm(arm_l, lerpf(0.3, 1.2, k), 0.6, -0.2)
			_leg(leg_l, 1.1 * air, 1.4 * air)
			head.rotation.x = 0.3 * k
			return
		# set point: shoulder ~1.95, elbow ~1.3 (ball above the forehead)
		var sh: float = lerpf(0.5, 1.95, k)
		var el: float = lerpf(1.6, 1.3, k)
		if released:
			var r: float = clampf(land_t / 0.12, 0.0, 1.0)
			sh = lerpf(1.95, 2.75, r)
			el = lerpf(1.3, 0.05, r)
			# gooseneck: wrist folds over
			arm_r.get_node("Elbow/Hand").rotation.x = lerpf(0.0, 1.1, r)
		else:
			arm_r.get_node("Elbow/Hand").rotation.x = -0.6 * k
		_arm(arm_r, sh, el, 0.0)
		_arm(arm_l, lerpf(0.3, 1.9 if not released else 1.1, k), 1.4 if not released else 0.4, -0.25 * k)
		head.rotation.x = 0.28 * k
		return
	arm_r.get_node("Elbow/Hand").rotation.x = 0.0
	# dribble: hand pushes down as the ball leaves, rises to meet it
	var b := fmod(dribble_phase, 1.0)
	var pump := 1.0 - pow(2.0 * b - 1.0, 2.0)
	_arm(arm_r, 0.55 - pump * 0.25, 0.7 - pump * 0.35, 0.2)
	_arm(arm_l, -sw * 0.8 + 0.3, 0.9, -0.12)
	if state == "title":
		_arm(arm_l, 0.35, 0.8, -0.3)

func _tick_fx(dt: float) -> void:
	rim_flex = move_toward(rim_flex, 0.0, dt * 3.0)
	rim_node.rotation.x = rim_flex * 0.14 * sin(rim_flex * 20.0)
	net_swish = move_toward(net_swish, 0.0, dt * 1.6)
	net_mat.set_shader_parameter("swish", net_swish)
	net_mat.set_shader_parameter("t", Time.get_ticks_msec() * 0.001)
	var hot_target := 1.0 if streak >= 4 else 0.0
	heat = move_toward(heat, hot_target, dt * 1.5)
	rim_mat.emission_energy_multiplier = heat * 2.0
	floor_mat.set_shader_parameter("heat", heat)
	ball_mat.set_shader_parameter("heat", heat)
	shake = move_toward(shake, 0.0, dt * 1.4)
	if feed_t > 0.0:
		feed_t -= dt
		var a: float = clampf(feed_t / 0.4, 0.0, 1.0)
		lbl_feed.modulate.a = a
		lbl_feed2.modulate.a = a

func _tick_camera(dt: float) -> void:
	var vs := get_viewport().get_visible_rect().size
	var portrait := vs.y > vs.x
	var away := Vector3(ppos.x - RIM_C.x, 0, ppos.z - RIM_C.z)
	if away.length() < 0.5:
		away = Vector3(0, 0, 1)
	away = away.normalized()
	var side := Vector3(away.z, 0, -away.x)
	var dist := 5.6 if portrait else 5.0
	var hgt := 3.1 if portrait else 2.6
	cam.fov = 64.0 if portrait else 52.0
	# pull back a little when close to the rim so the hoop stays in shot
	var close: float = clampf(1.0 - _dist_to_rim(ppos) / 4.0, 0.0, 1.0)
	dist += close * 1.6
	hgt += close * 0.6
	var want_pos := Vector3(ppos.x, 0, ppos.z) + away * dist + Vector3(0, hgt, 0) + side * 0.9
	want_pos.z = minf(want_pos.z, 17.5)
	want_pos.x = clampf(want_pos.x, -9.0, 9.0)
	var focus := Vector3(ppos.x, 1.6, ppos.z).lerp(RIM_C, 0.55)
	if ball_state == "shot":
		focus = focus.lerp((bpos + RIM_C) * 0.5, 0.45)
	if state == "title":
		var t := Time.get_ticks_msec() * 0.0001
		# keep the idle orbit well behind the player so it never clips into a close-up
		want_pos = Vector3(sin(t) * 2.0 + 1.0, 3.0, 14.5)
		focus = Vector3(0.5, 2.0, 3.0)
	var k := 1.0 - exp(-dt * 3.5)
	cam_pos_s = cam_pos_s.lerp(want_pos, k)
	cam_look = cam_look.lerp(focus, k)
	var sh := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), 0) * shake * 0.06
	cam.global_position = cam_pos_s + sh
	cam.look_at(cam_look, Vector3.UP)

func _tick_ui(dt: float) -> void:
	lbl_score.text = str(score)
	var s := int(ceil(game_t))
	lbl_time.text = "%d:%02d" % [s / 60, s % 60]
	lbl_shot.text = str(int(ceil(shot_t)))
	lbl_best.text = "BEST %d" % best if best > 0 else ""
	var in_play := state == "play"
	lbl_score.visible = in_play or state == "over"
	lbl_time.visible = in_play
	lbl_shot.visible = in_play
	lbl_btn.visible = in_play and show_touch
	jumbo_score.text = "%02d" % score
	jumbo_time.text = "%d:%02d" % [s / 60, s % 60]
	jumbo_shot.text = str(int(ceil(shot_t)))
	var blink := 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.005)
	for p in [panel_title, panel_over]:
		var bl = p.get_node_or_null("Blink")
		if bl:
			bl.modulate.a = blink

# ---------------------------------------------------------------- QA autoplay (only with --qa)
func _qa_setup() -> void:
	# scripted run used to capture review frames
	qa_steps = [
		{"do": "wait", "t": 0.9, "cap": "01_title"},
		{"do": "start"},
		{"do": "move", "to": Vector3(0.6, 0, 8.9)},
		{"do": "wait", "t": 0.5, "cap": "02_dribble"},
		{"do": "shoot", "at": 0.78},
		{"do": "wait", "t": 2.2},
		{"do": "move", "to": Vector3(4.6, 0, 4.2)},
		{"do": "shoot", "at": 0.55},
		{"do": "wait", "t": 2.4},
		{"do": "move", "to": Vector3(-5.2, 0, 6.8)},
		{"do": "shoot", "at": 0.8},
		{"do": "wait", "t": 2.2},
		{"do": "move", "to": Vector3(1.4, 0, 3.0)},
		{"do": "shoot", "at": 0.0},
		{"do": "wait", "t": 2.2},
		{"do": "move", "to": Vector3(-2.2, 0, 3.4)},
		{"do": "shoot", "at": 0.79},
		{"do": "wait", "t": 2.2},
		{"do": "move", "to": Vector3(-0.3, 0, 8.8)},
		{"do": "shoot", "at": 0.78},
		{"do": "wait", "t": 1.9},
		{"do": "move", "to": Vector3(0.5, 0, 8.9)},
		{"do": "shoot", "at": 0.78},
		{"do": "wait", "t": 1.9},
		{"do": "move", "to": Vector3(-0.6, 0, 9.0)},
		{"do": "shoot", "at": 0.78},
		{"do": "wait", "t": 1.9},
		{"do": "move", "to": Vector3(0.3, 0, 8.7)},
		{"do": "shoot", "at": 0.78},
		{"do": "wait", "t": 2.0, "cap": "12_hot"},
		{"do": "clock", "t": 0.3},
		{"do": "wait", "t": 3.0},
		{"do": "quit"},
	]
	if qa_plan == "b":
		qa_steps = [
			{"do": "start"},
			{"do": "streak", "n": 4},
			{"do": "move", "to": Vector3(0.8, 0, 2.7)},
			{"do": "shoot", "at": 0.0},
			{"do": "wait", "t": 2.0, "cap": "12_hot"},
			{"do": "clock", "t": 0.3},
			{"do": "wait", "t": 2.5},
			{"do": "quit"},
		]
	elif qa_plan == "c":
		qa_steps = [
			{"do": "start"},
			{"do": "dunkmiss"},
			{"do": "move", "to": Vector3(0.9, 0, 2.7)},
			{"do": "shoot", "at": 0.0},
			{"do": "wait", "t": 2.4},
			{"do": "quit"},
		]
	elif qa_plan == "desk":
		qa_steps = [
			{"do": "wait", "t": 0.6, "cap": "d01_title"},
			{"do": "start"},
			{"do": "move", "to": Vector3(-3.0, 0, 7.6)},
			{"do": "shoot", "at": 0.78},
			{"do": "wait", "t": 2.2},
			{"do": "move", "to": Vector3(-1.2, 0, 2.9)},
			{"do": "shoot", "at": 0.0},
			{"do": "wait", "t": 2.0},
			{"do": "quit"},
		]
	qa_i = 0
	qa_step_t = 0.0

func qa_event(name: String, delay: float) -> void:
	var key := "%s_%02d" % [name, attempts]
	if qa_caps.has("ev_" + key):
		return
	qa_caps["ev_" + key] = true
	qa_pending.append({"at": qa_t + delay, "name": key})


func _qa_tick(dt: float) -> void:
	qa_t += dt
	qa_step_t += dt
	var i := 0
	while i < qa_pending.size():
		if qa_t >= qa_pending[i]["at"]:
			_qa_cap(qa_pending[i]["name"])
			qa_pending.remove_at(i)
		else:
			i += 1
	if qa_i >= qa_steps.size():
		return
	var st: Dictionary = qa_steps[qa_i]
	var done := false
	match st["do"]:
		"wait":
			if st.has("cap") and not qa_caps.has(st["cap"]) and qa_step_t >= st["t"] * 0.6:
				qa_caps[st["cap"]] = true
				_qa_cap(st["cap"])
			done = qa_step_t >= st["t"]
		"start":
			start_game()
			done = true
		"move":
			var to: Vector3 = st["to"]
			var d := Vector3(to.x - ppos.x, 0, to.z - ppos.z)
			if d.length() < 0.25 or qa_step_t > 4.0:
				move_vec = Vector2.ZERO
				done = qa_step_t > 0.35 + (0.3 if d.length() < 0.25 else 0.0)
			else:
				# convert world direction into stick space
				var fwd := -cam.global_transform.basis.z
				fwd.y = 0
				fwd = fwd.normalized()
				var right := cam.global_transform.basis.x
				right.y = 0
				right = right.normalized()
				var w := d.normalized()
				move_vec = Vector2(w.dot(right), -w.dot(fwd)).limit_length(1.0) * clampf(d.length() * 1.2, 0.3, 1.0)
		"shoot":
			if ball_state == "held" and not shooting:
				shoot_held = true
				qa_release_at = st["at"] if st["at"] > 0.0 else 0.2
				done = true
		"dunkmiss":
			qa_force_dunk_miss = true
			done = true
		"streak":
			streak = st["n"]
			done = true
		"clock":
			game_t = st["t"]
			done = true
		"quit":
			get_tree().quit()
	if done:
		qa_i += 1
		qa_step_t = 0.0
	if not shooting:
		pass

func _qa_cap(name: String) -> void:
	if qa_out == "":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(qa_out + "/" + name + ".png")
