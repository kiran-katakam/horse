extends Node3D

const Rig = preload("res://rig.gd")
const DEFAULT_VIEW := Vector3(-0.27, 0.085, 1.0)
const COATS := ["Bay", "Black", "Chestnut", "Grey"]
const GAITS := ["Idle", "Walk", "Trot", "Gallop"]
var rig := Rig.new()
var camera := Camera3D.new()
var meadow := ShaderMaterial.new()
var body := ShaderMaterial.new()
var mane := ShaderMaterial.new()
var shadow := ShaderMaterial.new()
var view := DEFAULT_VIEW
var goal := DEFAULT_VIEW
var pan := Vector2.ZERO
var pan_goal := Vector2.ZERO
var selected_coat := 0
var colors := Vector4(1,0,0,0)
var playing := true
var time_scale := 1.0

var hud := preload("res://controls.gd").new()
var audio := preload("res://ambience.gd").new()
var sound := false
var closing := false
var travel := 100.0

func _ready():
	var window := get_window()
	get_tree().auto_accept_quit = false
	window.close_requested.connect(close_app)
	var scale_factor := DisplayServer.screen_get_scale(window.current_screen)
	var work_area := DisplayServer.screen_get_usable_rect(window.current_screen)
	if scale_factor > 1 and work_area.has_area() and window.mode == Window.MODE_WINDOWED:
		# Retina surfaces use physical pixels. Leave room for the menu bar and Dock.
		var fit := minf(work_area.size.x / 1240.0, work_area.size.y / 775.0)
		var factor := minf(scale_factor, fit * 0.90)
		if factor > 1:
			window.size = Vector2i(Vector2(1240,775) * factor)
			window.position = work_area.position + (work_area.size - window.size) / 2
	window.min_size = Vector2i(880,550)
	camera.fov = 23.0
	camera.near = 0.12
	camera.far = 35
	add_child(camera)
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	meadow.shader = preload("res://shaders/meadow.gdshader")
	meadow.render_priority = -120
	meadow.set_shader_parameter("meadow", preload("res://assets/meadow.webp"))
	add_mesh(quad, meadow)
	body.shader = preload("res://shaders/coat.gdshader")
	body.set_shader_parameter("fur", preload("res://assets/bay.jpg"))
	mane.shader = preload("res://shaders/mane.gdshader")
	shadow.render_priority = 8
	shadow.shader = preload("res://shaders/shadow.gdshader")
	add_mesh(preload("res://assets/horse.res"), body)
	add_mesh(preload("res://assets/mane.res"), mane)
	var plane := PlaneMesh.new()
	plane.size = Vector2(6,4)
	add_mesh(plane, shadow)
	add_child(audio)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud.app = self
	hud.action.connect(select)
	layer.add_child(hud)
	draw_pose()
	update_camera()

func close_app():
	if closing:
		return
	closing = true
	if sound:
		set_process_input(false)
		set_process_unhandled_input(false)
		hud.visible = false
		playing = false
		audio.toggle()
		# The audio mixer releases stopped WAV playback on its next buffers.
		await get_tree().create_timer(0.12).timeout
	get_tree().quit()

func add_mesh(mesh: Mesh, material: ShaderMaterial):
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.extra_cull_margin = 1.2
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

func draw_pose():
	for material: ShaderMaterial in [body,mane]:
		material.set_shader_parameter("bones",rig.bones)
		material.set_shader_parameter("coats",colors)
		material.set_shader_parameter("clock",rig.time)
		material.set_shader_parameter("speed",rig.rate)
	body.set_shader_parameter("blink", rig.blink)
	shadow.set_shader_parameter("feet", rig.feet)

func update_camera():
	var size := get_viewport().get_visible_rect().size
	var fraction := minf(0.686, size.x / size.y * 0.665)
	var vertical := minf(0.45, 1.0 - 159.0 / size.y - fraction * 0.52)
	var half_height := 1.1 / (view.z * fraction)
	var d := half_height / tan(deg_to_rad(camera.fov) * 0.5)
	var direction := Vector3(sin(view.x) * cos(view.y), sin(view.y), cos(view.x) * cos(view.y))
	var focus := Vector3(cos(view.x) * pan.x, 1.09 + pan.y, -sin(view.x) * pan.x)
	camera.position = focus + direction * d
	camera.look_at(focus)
	camera.v_offset = (2.0 * vertical - 1.0) * half_height
	var drift := Vector2(-0.018 * sin(view.x + 0.27), (0.085 - view.y)*0.23 + minf(0,view.z-1.0)*0.28)
	var zoom := 1.05 + 2.2 * absf(drift.y) + maxf(0,view.z-1.0)*0.16
	meadow.set_shader_parameter("scale", Vector2(maxf(1, 1.58 * size.y / size.x), 1) * zoom)
	meadow.set_shader_parameter("offset", drift)

func _process(delta: float):
	var dt := minf(0.08, delta)
	view = view.lerp(goal, 1 - exp(-14*dt))
	pan = pan.lerp(pan_goal, 1 - exp(-14*dt))
	var target := Vector4.ZERO
	target[selected_coat] = 1.0
	colors = colors.lerp(target, 1 - exp(-11*dt))
	if playing:
		rig.advance(dt * time_scale)
		audio.update(rig.feet, rig.rate)
	draw_pose()
	update_camera()

func reset_camera():
	view.x = DEFAULT_VIEW.x + wrapf(view.x - DEFAULT_VIEW.x, -PI, PI)
	goal = DEFAULT_VIEW
	pan_goal = Vector2.ZERO

func move_focus(movement: Vector2):
	var size := get_viewport().get_visible_rect().size
	var extra := maxf(0, 1 - 1 / goal.z)
	var unit := 2.2 / (goal.z * minf(0.686 * size.y, size.x * 0.665))
	pan_goal += movement * Vector2(-unit, unit)
	var limit := Vector2(1.65,1.24) * extra
	pan_goal = pan_goal.clamp(-limit,limit)

func zoom(factor: float, anchor: Vector2):
	var previous := goal.z
	goal.z = clampf(goal.z * factor, 0.8, 2.8)
	var center := get_viewport().get_visible_rect().size * Vector2(0.5,0.45)
	move_focus((anchor-center) * (1-goal.z/previous))

func orbit(delta: Vector2):
	goal.x -= delta.x * 0.007
	goal.y = clampf(goal.y + delta.y * 0.004,0.013,0.49)

func select(id: String):
	if id.begins_with("coat"):
		selected_coat = id.to_int()
	elif id.begins_with("gait"):
		rig.gait = id.to_int()
		playing = true
	else:
		match id:
			"help":
				hud.visible = true
				hud.help = not hud.help
			"play": playing = not playing
			"reset": reset_camera()
			"sound":
				audio.toggle()
				sound = audio.enabled
			"speed":
				time_scale = 0.5 if time_scale == 1.0 else (0.25 if time_scale == 0.5 else 1.0)
			"fullscreen":
				var fullscreen := get_window().mode == Window.MODE_FULLSCREEN
				get_window().mode = Window.MODE_WINDOWED if fullscreen else Window.MODE_FULLSCREEN
			"minus","plus":
				zoom(1.22 if id == "plus" else 1/1.22, get_viewport().get_visible_rect().size * Vector2(0.5,0.38))
			"call":
				rig.call_horse(view.x)
				playing = true
			"hide": hud.visible = not hud.visible
	hud.refresh()

func _input(event: InputEvent):
	if hud.help:
		if event.is_action_pressed("ui_cancel") or event is InputEventMouseButton and event.pressed:
			select("help")
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and not event.meta_pressed:
		match event.keycode:
			KEY_ESCAPE:
				if not hud.visible: select("hide")
				elif get_window().mode == Window.MODE_FULLSCREEN: select("fullscreen")
			KEY_1,KEY_2,KEY_3,KEY_4: select("gait"+str(event.keycode-KEY_1))
			KEY_C: select("call")
			KEY_SPACE: select("play")
			KEY_M: select("sound")
			KEY_S: select("speed")
			KEY_R: select("reset")
			KEY_F: select("fullscreen")
			KEY_H: select("hide")
			KEY_SLASH,KEY_QUESTION: select("help")
			KEY_EQUAL,KEY_PLUS: select("plus")
			KEY_MINUS: select("minus")
			KEY_LEFT: orbit(Vector2(-36,0))
			KEY_RIGHT: orbit(Vector2(36,0))
			KEY_UP: orbit(Vector2(0,16))
			KEY_DOWN: orbit(Vector2(0,-16))
			_: return
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent):
	if event is InputEventMagnifyGesture:
		zoom(event.factor, event.position)
	elif event is InputEventPanGesture:
		if event.shift_pressed:
			move_focus(event.delta * 6)
		else:
			zoom(exp(-event.delta.y * 0.07), event.position)
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var amount := 0.14 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.14
			zoom(exp(amount * event.factor),event.position)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				travel = 0.0
				if event.double_click:
					travel = 100.0
					reset_camera()
			elif travel < 5.0:
				select("call")
	elif event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_RIGHT or event.shift_pressed and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			move_focus(event.relative)
		elif event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			orbit(event.relative)
		travel += event.relative.length()
