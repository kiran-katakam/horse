extends Node3D
const MAP_FILE:="user://saved_paddock.cfg"
const SIM:=1./90.
const HORSE=preload("res://simulation/rowan.gd")
const FIELD=preload("res://scene/field.gd")
const SOUNDS=preload("res://simulation/sound.gd")
const RIDER=preload("res://simulation/rider.gd")
const LENS=preload("res://scene/lens.gd")
const HUD=preload("res://scene/hud.gd")
var field:=FIELD.new()
var horse:=HORSE.new()
var rider:=RIDER.new()
var lens:=LENS.new()
var audio:=SOUNDS.new()
var hud:=HUD.new()
var loading:=true
var closing:=false
var elapsed:=0.
var rolling:=0.
var quality:=1.
var monitoring:=0.
var dust:GPUParticles3D

func _ready():
	var window:=get_window()
	window.min_size=Vector2i(880,550)
	get_tree().auto_accept_quit=false
	window.close_requested.connect(exit_ride)
	window.focus_exited.connect(func():
		if not loading and not closing and rider.going: pause(true))
	var bounds:=DisplayServer.screen_get_usable_rect()
	if bounds.has_area() and DisplayServer.screen_get_scale()>1:
		var factor:=clampf(minf(bounds.size.x/1440.,bounds.size.y/900.)*.943,1.,2.)
		window.size=Vector2i(Vector2(1440,900)*factor)
		window.position=bounds.position+(bounds.size-window.size)/2
	var canvas:=CanvasLayer.new()
	add_child(canvas)
	hud.ride=self
	canvas.add_child(hud)
	add_child(field)
	add_child(horse)
	add_child(audio)
	add_child(lens)
	rider.field=field
	rider.horse=horse
	rider.cleared_rail.connect(func(): hud.message("Rail cleared    ·    %d of %d"%[rider.cleared.size(),field.JUMPS]))
	rider.landed.connect(func(where): impact(where,1.23))
	horse.strike.connect(func(point,strength): impact(horse.transform*point,strength))
	build_dust()
	setup_scaling()
	load_map(randi_range(10000,99999))

func build_dust():
	dust=GPUParticles3D.new()
	dust.amount=92
	dust.lifetime=.693
	dust.local_coords=false
	dust.visibility_aabb=AABB(Vector3(-250,-20,-250),Vector3(500,50,500))
	dust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var grain:=QuadMesh.new()
	grain.size=Vector2(.266,.251)
	var mat:=StandardMaterial3D.new()
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo=true
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var soft:=GradientTexture2D.new()
	soft.fill=GradientTexture2D.FILL_RADIAL
	soft.fill_from=Vector2(.5,.5)
	soft.fill_to=Vector2(1.,.5)
	soft.gradient=Gradient.new()
	soft.gradient.colors=PackedColorArray([Color(.862,.694,.476,.179),Color(.826,.681,.466,0.)])
	mat.albedo_texture=soft
	grain.material=mat
	dust.draw_pass_1=grain
	var behavior:=ParticleProcessMaterial.new()
	behavior.gravity=Vector3(.24,.21,0.)
	behavior.initial_velocity_min=.0
	behavior.initial_velocity_max=.0
	var fade:=GradientTexture1D.new()
	fade.gradient=Gradient.new()
	fade.gradient.colors=PackedColorArray([Color.WHITE,Color(1.,1.,1.,0)])
	behavior.color_ramp=fade
	dust.process_material=behavior
	dust.emitting=false
	add_child(dust)

func impact(where:Vector3,weight:float):
	audio.step(weight)
	if weight<.482 or absf(field.trail(Vector2(where.x,where.z)))>2.3: return
	for j in int(4+9.*weight):
		var velocity:=Vector3(randf_range(-.51,.51),randf_range(.06,.782),randf_range(-.55,.55))
		dust.emit_particle(Transform3D(Basis.IDENTITY,where+Vector3.UP*.08),velocity,Color.WHITE,Color.WHITE,GPUParticles3D.EMIT_FLAG_POSITION|GPUParticles3D.EMIT_FLAG_VELOCITY)

func setup_scaling():
	var pixels:=get_window().size.x*get_window().size.y
	var cap:=clampf(sqrt(2560000./maxi(pixels,1)),.55,1.)
	get_viewport().scaling_3d_scale=clampf(minf(quality,cap),.51,1.)

func adapt(dt:float):
	# Keep the HUD at the panel's native resolution. Scale only the 3D render target.
	monitoring+=dt
	rolling=lerpf(rolling,minf(dt,.15),.048)
	if monitoring<2.67: return
	monitoring=0.
	var previous:=quality
	if rolling>.0235: quality=maxf(.62,quality-.083)
	if rolling<.0178: quality=minf(1.,quality+.042)
	if previous!=quality: setup_scaling()

func load_map(value:int):
	loading=true
	hud.show_guide=false
	hud.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	if closing:return
	field.generate(value)
	rider.distance=0.
	rider.cleared.clear()
	restart()
	loading=false
	hud.notice_time=0.
	hud.queue_redraw()
	rolling=.0167
	monitoring=-3.

func restart():
	rider.reset()
	lens.mode=0
	lens.reset()
	lens.track(rider,.016,true)
	elapsed=0.

func remember():
	var config:=ConfigFile.new()
	config.set_value("ride","seed",field.marker)
	if config.save(MAP_FILE)==OK:
		hud.message("Saved   ·   "+field.field_name+"   "+str(field.marker))
	else: hud.message("Could not save this map")

func recall():
	var config:=ConfigFile.new()
	if config.load(MAP_FILE)==OK:
		load_map(int(config.get_value("ride","seed")))
	else: hud.message("Press B to save this map first")

func pause(value:bool):
	hud.show_guide=value
	lens.hold=false
	dust.speed_scale=0. if value else 1.
	hud.queue_redraw()

func exit_ride():
	if closing:return
	closing=true
	audio.stop()
	# Start the grace period on a fresh frame, even during a slow first load.
	await get_tree().process_frame
	await get_tree().create_timer(.225).timeout
	get_tree().quit()

func _unhandled_input(event):
	if loading or closing:return
	if event is InputEventKey and event.pressed and not event.echo and not event.meta_pressed:
		if event.keycode in [KEY_ESCAPE,KEY_P,KEY_SLASH,KEY_QUESTION]:
			pause(not hud.show_guide)
			return
		if hud.show_guide:return
		match event.keycode:
			KEY_N:load_map(randi_range(10000,99999))
			KEY_R:restart()
			KEY_B:remember()
			KEY_L:recall()
			KEY_C:
				lens.next_camera()
				lens.track(rider,0,true)
				hud.message(lens.VIEWS[lens.mode]+" view")
			KEY_SPACE:rider.jump()
			KEY_H:
				hud.concealed=not hud.concealed
				hud.queue_redraw()
			KEY_M:
				audio.muted=not audio.muted
				hud.message("Sound off" if audio.muted else "Sound on")
			KEY_F:
				var window:=get_window()
				window.mode=Window.MODE_WINDOWED if window.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
				setup_scaling.call_deferred()
	if hud.show_guide:return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			lens.hold=event.pressed
			if event.double_click:lens.reset()
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			lens.zoom(exp((.093 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -.093)*event.factor))
	elif event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		lens.drag(event.relative)
	elif event is InputEventMagnifyGesture:
		lens.zoom(1./event.factor)
	elif event is InputEventPanGesture:
		lens.zoom(exp(event.delta.y*.038))

func down(key:Key,alt:Key)->float:
	return float(Input.is_physical_key_pressed(key) or Input.is_key_pressed(alt))

func _process(dt:float):
	if loading or closing:return
	if hud.show_guide:
		audio.mix_air(0.,dt)
		return
	adapt(dt)
	var urge:=down(KEY_W,KEY_UP)-down(KEY_S,KEY_DOWN)
	var steering:=down(KEY_A,KEY_LEFT)-down(KEY_D,KEY_RIGHT)
	elapsed+=minf(.16,dt)
	while elapsed>=SIM:
		rider.tick(SIM,urge,steering,Input.is_key_pressed(KEY_SHIFT),Input.is_key_pressed(KEY_CTRL))
		elapsed-=SIM
	lens.track(rider,dt)
	audio.mix_air(absf(rider.speed),dt)
