extends Control
const SceneResolution=preload("res://scripts/systems/scene_resolution.gd")
const FPS=preload("res://scripts/systems/first_person_input.gd")
## A disposable 3D world. Only the successful/aborted result crosses into the house.
signal arena_reached
signal back_at_house

const Layout := preload("res://scripts/jigota/layout.gd")
const GRID := Layout.GRID
const SIGHT := 2.85 * 2.5
const CELL := 2.45
const WALL_HEIGHT := 2.65
const WALL_THICKNESS := 0.18
const EYE := 1.55
const STEP_SPEED := 3.25

var viewport_3d: SubViewport
var camera: Camera3D
var avatar: CharacterBody3D
var arena_root: Node3D
var entry_path: Array[Vector3] = []
var navigation_path: Array[Vector3] = []
var map_signature := ""
var input_enabled := true:
	set(value):
		input_enabled=value
		if not value:_reset_input()
var in_arena := false
var reversing := false

var _seed := 0
var _previous_map := ""
var _world: Node3D
var _wall_material: ShaderMaterial
var _slab_material: ShaderMaterial
var _trail: Array[Vector4] = []
var _reverse_index := 0
var _reverse_clock := 0.0
var _reverse_speed := 0.0
var _reverse_duration := 6.0
var _reverse_distance := 0.0
var reduced_motion := false
var _trail_length := 0.0
var _playback := false
var _playback_speed := STEP_SPEED
var _playback_index := 0
var fps:=FPS.new()
var _mouse_owned := false
var _pitch := 0.0
var _bob := 0.0
var _exit_z := 0.0

func setup(seed_value: int, previous_map: String = "") -> void:
	_seed = seed_value
	_previous_map = previous_map

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	viewport_3d = SubViewport.new()
	viewport_3d.own_world_3d = true
	viewport_3d.msaa_3d = Viewport.MSAA_DISABLED
	viewport_3d.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport_3d)
	var surface := TextureRect.new()
	surface.texture = viewport_3d.get_texture()
	surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(surface)
	SceneResolution.watch(surface, viewport_3d, false, Viewport.MSAA_2X)
	_world = Node3D.new()
	viewport_3d.add_child(_world)
	_make_materials()
	_make_maze()
	_make_player()
	_update_darkness()
	grab_focus()

func _reset_input()->void:
	fps.reset_all()
	if _mouse_owned and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_mouse_owned=false

func _notification(what:int)->void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_reset_input()

func _exit_tree() -> void:
	_reset_input()

func _center(cell_pos: Vector2i) -> Vector3:
	return Vector3(float(cell_pos.x) * CELL, 0.0, float(cell_pos.y) * CELL)

func _make_maze() -> void:
	var layout := Layout.build(_seed, _previous_map)
	var finish: Vector2i = layout.finish
	var removed: Dictionary = layout.openings
	for cell_pos in layout.path:
		entry_path.append(_center(cell_pos))
	map_signature = Layout.signature(layout)
	var architecture := StaticBody3D.new()
	_world.add_child(architecture)
	var span := GRID * CELL
	var midpoint := float(GRID - 1) * CELL * 0.5
	_box(architecture, Vector3(midpoint, -0.10, midpoint), Vector3(span, 0.20, span), _slab_material)
	_box(architecture, Vector3(midpoint, WALL_HEIGHT + 0.10, midpoint), Vector3(span, 0.20, span), _slab_material)
	for y in range(GRID):
		for x in range(GRID):
			var cell_pos := Vector2i(x, y)
			var center := _center(cell_pos) + Vector3.UP * WALL_HEIGHT * 0.5
			if x == 0:
				_box(architecture, center - Vector3.RIGHT * CELL * 0.5, Vector3(WALL_THICKNESS, WALL_HEIGHT, CELL + WALL_THICKNESS), _wall_material)
			if y == 0 and cell_pos != finish:
				_box(architecture, center - Vector3.BACK * CELL * 0.5, Vector3(CELL + WALL_THICKNESS, WALL_HEIGHT, WALL_THICKNESS), _wall_material)
			if x == GRID - 1 or not removed.has(Layout.edge(cell_pos, cell_pos + Vector2i.RIGHT)):
				_box(architecture, center + Vector3.RIGHT * CELL * 0.5, Vector3(WALL_THICKNESS, WALL_HEIGHT, CELL + WALL_THICKNESS), _wall_material)
			if y == GRID - 1 or not removed.has(Layout.edge(cell_pos, cell_pos + Vector2i.DOWN)):
				_box(architecture, center + Vector3.BACK * CELL * 0.5, Vector3(CELL + WALL_THICKNESS, WALL_HEIGHT, WALL_THICKNESS), _wall_material)
	var finish_center := _center(finish)
	var corridor_length := 3.25
	var corridor_z := -CELL * 0.5 - corridor_length * 0.5
	var corridor_center := Vector3(finish_center.x, 0.0, corridor_z)
	_exit_z = -CELL * 0.5 - corridor_length
	_box(architecture, corridor_center + Vector3.DOWN * 0.10, Vector3(CELL, 0.20, corridor_length + 0.04), _slab_material)
	_box(architecture, corridor_center + Vector3.UP * (WALL_HEIGHT + 0.10), Vector3(CELL, 0.20, corridor_length + 0.04), _slab_material)
	for sign_x in [-1, 1]:
		_box(architecture, corridor_center + Vector3(float(sign_x) * CELL * 0.5, WALL_HEIGHT * 0.5, 0.0), Vector3(WALL_THICKNESS, WALL_HEIGHT, corridor_length + 0.04), _wall_material)
	arena_root = Node3D.new()
	arena_root.name = "LakeThreshold"
	_world.add_child(arena_root)
	arena_root.position = Vector3(finish_center.x, 0.0, _exit_z)
	entry_path.append(arena_root.position + Vector3.BACK * 0.85)
	navigation_path = entry_path.duplicate()
	# Keep the capsule on the shallow stone shore, not falling through water.
	_box(architecture, arena_root.position + Vector3(0, 0.9, -0.46), Vector3(7.7, 1.8, 0.12), null)
	for side in [-1, 1]:
		_box(architecture, arena_root.position + Vector3(float(side) * 3.72, 0.9, 0.51), Vector3(0.14, 1.8, 1.97), null)
		# The shore's rear edges border the opaque maze exterior on both sides.
		_box(architecture, arena_root.position + Vector3(float(side) * 2.46, 0.9, 1.53), Vector3(2.55, 1.8, 0.14), null)

func _box(body: StaticBody3D, at: Vector3, dims: Vector3, mat: Material) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dims
	collider.shape = shape
	collider.position = at
	body.add_child(collider)
	if mat == null:
		return
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dims
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = at
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(instance)

func _make_materials() -> void:
	var brick := Shader.new()
	brick.code = """
shader_type spatial;
render_mode unshaded;
uniform vec3 eye;
uniform bool slab = false;
uniform float sight;
uniform sampler2D finish_tex:source_color,repeat_enable,filter_linear_mipmap;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
float noise(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 plane = abs(wn.y) > 0.5 ? wp.xz : vec2(abs(wn.x) > 0.5 ? wp.z : wp.x, wp.y);
	vec2 grid = plane / vec2(0.61, slab ? 0.61 : 0.285);
	if (!slab) { grid.x += mod(floor(grid.y), 2.0) * 0.5; }
	vec2 brick_uv = fract(grid);
	vec2 border = min(brick_uv, 1.0 - brick_uv);
	float edge = min(border.x, border.y);
	float tile = smoothstep(0.022, 0.042, edge);
	float bevel = smoothstep(0.04, 0.10, edge);
	float n = noise(floor(grid));
	vec3 pigment = texture(finish_tex,plane*.87).rgb;
	float grain = dot(pigment,vec3(0.2126,0.7152,0.0722));
	float soft_volume = smoothstep(0.04,0.17,edge);
	vec3 baked = mix(vec3(0.078, 0.083, 0.078), slab ? vec3(0.17, 0.18, 0.18) : vec3(0.40, 0.22, 0.145), tile);
	baked *= (0.76 + 0.29*n + 0.12*bevel + 0.16*soft_volume + 0.16*grain);
	baked += tile * (1.0 - smoothstep(0.03, 0.085, brick_uv.y)) * vec3(0.052, 0.029, 0.016);
	float dist = distance(wp, eye);
	float halo = 1.0 - smoothstep(sight * (0.75 / 2.85), sight, dist);
	float incidence = max(0.0, dot(normalize(eye - wp), wn));
	ALBEDO = baked * halo * (0.65 + 0.35*incidence);
}
"""
	_wall_material = ShaderMaterial.new()
	_wall_material.shader = brick
	_wall_material.set_shader_parameter("sight", SIGHT)
	_wall_material.set_shader_parameter("finish_tex", preload("res://assets/nightshift/art/materials/brick_color.png"))
	_slab_material = ShaderMaterial.new()
	_slab_material.shader = brick
	_slab_material.set_shader_parameter("sight", SIGHT)
	_slab_material.set_shader_parameter("finish_tex", preload("res://assets/nightshift/art/materials/concrete_color.png"))
	_slab_material.set_shader_parameter("slab", true)

func _make_player() -> void:
	avatar = CharacterBody3D.new()
	avatar.name = "BeaverFirstPerson"
	avatar.position = entry_path[0] + Vector3.UP * 0.04
	avatar.floor_snap_length = 0.2
	_world.add_child(avatar)
	var hit_shape := CapsuleShape3D.new()
	hit_shape.radius = 0.30
	hit_shape.height = 1.70
	var collider := CollisionShape3D.new()
	collider.position.y = hit_shape.height * 0.5
	collider.shape = hit_shape
	avatar.add_child(collider)
	camera = Camera3D.new()
	camera.current = true
	camera.position.y = EYE
	camera.near = 0.045
	camera.far = 95.0
	camera.fov = 77.0
	avatar.add_child(camera)
	var bg := Environment.new()
	bg.background_mode = Environment.BG_COLOR
	bg.background_color = Color("#07080d")
	bg.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	bg.ambient_light_color = Color("#8799ac")
	bg.ambient_light_energy = 0.38
	camera.environment = bg
	_face(entry_path[1] - entry_path[0], 1.0)
	_record(true)

func _face(direction: Vector3, weight: float) -> void:
	avatar.rotation.y = lerp_angle(avatar.rotation.y, atan2(-direction.x, -direction.z), weight)

func start_autowalk(speed: float = STEP_SPEED) -> void:
	## Traverses the shortest legal solution via the same physics as manual movement.
	_playback_speed = speed
	_playback_index = 1
	_playback = true

func begin_reverse() -> void:
	if reversing:
		return
	_record(true)
	reversing = true
	_reset_input()
	_reverse_index = _trail.size() - 1
	_reverse_clock = 0.0
	_playback = false
	# A long exploration still rewinds along the exact trail, without a long wait.
	_reverse_duration = clampf(4.0 + _trail_length * 0.026, 4.8, 9.0)
	_reverse_distance = 0.0
	_reverse_speed = 0.0

func _record(force: bool = false) -> void:
	var at := avatar.position
	var sample := Vector4(at.x, at.y, at.z, avatar.rotation.y)
	if force or _trail.is_empty() or Vector2(at.x - _trail[-1].x, at.z - _trail[-1].z).length_squared() >= 0.0049:
		if not _trail.is_empty():
			var last: Vector4 = _trail[-1]
			_trail_length += Vector3(last.x, last.y, last.z).distance_to(at)
		_trail.append(sample)

func _reverse(delta: float) -> void:
	_reverse_clock += delta
	var progress := clampf(_reverse_clock / _reverse_duration, 0.0, 1.0)
	var travel := _trail_length * (0.13 * progress + 0.87 * pow(progress, 3.0))
	var budget := maxf(0.0, travel - _reverse_distance)
	if progress >= 1.0:budget += 0.001
	_reverse_speed = budget / maxf(delta, 0.00001)
	_reverse_distance = travel
	while _reverse_index > 0 and budget > 0.0:
		var milestone: Vector4 = _trail[_reverse_index - 1]
		var point := Vector3(milestone.x, milestone.y, milestone.z)
		var dist := avatar.position.distance_to(point)
		if dist <= budget:
			budget -= dist
			avatar.position = point
			_reverse_index -= 1
		else:
			avatar.position = avatar.position.move_toward(point, budget)
			budget = 0.0
		avatar.rotation.y = lerp_angle(avatar.rotation.y, milestone.w, minf(delta * 9.0, 1.0))
	if not reduced_motion:
		var pull := progress * progress
		camera.rotation = Vector3(sin(_reverse_clock * 18.0) * (0.045 + pull * 0.075), 0.0, sin(_reverse_clock * 26.0) * (0.075 + pull * 0.13))
		camera.fov = lerpf(77.0, 104.0, pull)
	else:
		camera.rotation = Vector3.ZERO
		camera.fov = 77.0
	if _reverse_index <= 0:
		set_physics_process(false)
		back_at_house.emit()

func _physics_process(delta: float) -> void:
	if reversing:
		_reverse(delta)
		_update_darkness()
		return
	var movement := fps.movement_axis() if input_enabled else Vector2.ZERO
	var intent := FPS.horizontal_move(movement,avatar.rotation.y)
	var speed := STEP_SPEED
	if _playback and not reversing:
		var waypoint := entry_path[_playback_index]
		var to_point := waypoint - avatar.position
		to_point.y = 0.0
		if to_point.length() < 0.11:
			_playback_index += 1
			if _playback_index >= entry_path.size():
				_playback = false
				_face(Vector3.FORWARD, 1.0)
			else:
				waypoint = entry_path[_playback_index]
				to_point = waypoint - avatar.position
				to_point.y = 0.0
		if _playback:
			_face(to_point, minf(delta * 8.0, 1.0))
			intent = to_point.normalized()
			speed = minf(_playback_speed, to_point.length() / delta)
	avatar.velocity.x = intent.x * speed
	avatar.velocity.z = intent.z * speed
	avatar.velocity.y = -0.4 if avatar.is_on_floor() else maxf(avatar.velocity.y - 13.0 * delta, -9.0)
	avatar.move_and_slide()
	var fraction := minf(1.0, avatar.get_real_velocity().length() / STEP_SPEED)
	_bob += delta * fraction * 10.1
	camera.position.y = lerpf(camera.position.y, EYE + sin(_bob) * fraction * 0.035, minf(delta * 11.0, 1.0))
	_record()
	if not in_arena and avatar.position.z <= _exit_z + 0.92:
		in_arena = true
		arena_reached.emit()
	_update_darkness()

func _update_darkness() -> void:
	_wall_material.set_shader_parameter("eye", camera.global_position)
	_slab_material.set_shader_parameter("eye", camera.global_position)

func _look(relative: Vector2) -> void:
	# Maze keeps its authored pitch range and camera response.
	var angles:=FPS.angles_after_drag(avatar.rotation.y,_pitch,relative,.0046)
	avatar.rotation.y=angles.x
	_pitch=clampf(angles.y,-1.02,1.02)
	camera.rotation.x=_pitch

func _gui_input(event: InputEvent) -> void:
	if not input_enabled or reversing:return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if fps.move_input(event,size.x) or fps.look_input(event,true,Callable(),_look,Callable()):
			accept_event()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			_mouse_owned = true
		accept_event()

func _input(event: InputEvent) -> void:
	if not input_enabled or reversing or avatar==null:return
	# Movement retains its pointer even if a drag crosses an overlay button;
	# release never becomes a throw or back gesture.
	if (event is InputEventScreenTouch or event is InputEventScreenDrag) and fps.move_contacts.has(event.index):
		var local_event:=event.xformed_by(get_global_transform_with_canvas().affine_inverse())
		fps.move_input(local_event,size.x)
		get_viewport().set_input_as_handled();return
	if event is InputEventScreenTouch and (not event.pressed or event.canceled) and event.index==fps.look_pointer:
		fps.reset_look()
	if event is InputEventMouseMotion and event.device!=InputEvent.DEVICE_ID_EMULATION and _mouse_owned and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(event.relative)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and _mouse_owned:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_mouse_owned = false
			get_viewport().set_input_as_handled()

func can_throw() -> bool:
	return input_enabled and in_arena and not reversing and avatar.position.z <= _exit_z + 1.70
