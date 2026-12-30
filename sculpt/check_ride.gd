extends SceneTree
## Deterministic checks. Uses isolated game data when run with XDG_DATA_HOME on Linux.
var failures:=0
var ride
var impacts:=0
func _initialize():
	run.call_deferred()
func check(ok:bool,msg:String):
	if not ok:
		failures+=1
		push_error(msg)
func key(code:Key):
	var input:=InputEventKey.new()
	input.keycode=code
	input.pressed=true
	root.push_input(input)
	input.pressed=false
	root.push_input(input)
func check_run():
	var sim=ride.rider
	var field=ride.field
	check(sim.point==field.start,"start location")
	for i in 118:
		sim.tick(1./90,1.,0.,false,true)
	check(sim.speed>1.5 and sim.speed<2.,"walk")
	for i in 185:
		sim.tick(1./90,1.,0.,true,false)
	check(sim.speed>11.5 and sim.going,"gallop")
	var angle:float=sim.heading
	for i in 35: sim.tick(1./90,1.,1.,false,false)
	check(wrapf(sim.heading-angle,-PI,PI)<-.17,"left turn")
	for i in 77: sim.tick(1./90,1.,-1.,false,false)
	check(wrapf(sim.heading-angle,-PI,PI)>.17,"right turn")
	for i in 250: sim.tick(1./90,-1.,0.,false,false)
	check(sim.speed<0,"brake and reverse")
	for i in 77: sim.tick(1./90,0.,0.,false,false)
	check(is_zero_approx(sim.speed),"stop")
	for b in ride.horse.pose: check(b.is_finite(),"joint coordinates")
	check(impacts>0,"hoof strikes")
	key(KEY_C)
	check(ride.lens.mode==1 and ride.lens.transform.is_finite(),"saddle view")
	key(KEY_C)
	check(ride.lens.mode==2 and ride.lens.transform.is_finite(),"trackside view")
	key(KEY_R)
	check(ride.lens.mode==0 and sim.point==field.start,"restart")
	key(KEY_ESCAPE)
	check(ride.hud.show_guide,"open the pause menu")
	key(KEY_ESCAPE)
	check(not ride.hud.show_guide,"unpause")
	key(KEY_H)
	check(ride.hud.concealed,"hide overlay")
	key(KEY_H)
	for jump in field.hurdles.size():
		var gate:Transform3D=field.hurdles[jump]
		var normal:=Vector2(gate.basis.z.x,gate.basis.z.z)
		var post:=Vector2(gate.origin.x,gate.origin.z)
		sim.point=post-normal*3.95
		sim.heading=normal.angle()
		sim.speed=8.
		sim.steering=0.
		sim.cooldown=0.
		key(KEY_SPACE)
		var peak:=0.
		for j in 99:
			sim.tick(1./90,1,0,true,false)
			peak=maxf(peak,sim.lift)
		check(peak>=1. and sim.flight==0,"take-off and landing")
		check(jump in sim.cleared,"clear jump %d"%jump)
		sim.point=post-normal*3.95
		sim.speed=8.
		for j in 89: sim.tick(1./90,1.,0.,false,false)
		check((sim.point-post).dot(normal)<-.99,"stop at closed rail")
	check(sim.cleared.size()==10,"clear every jump once")
	sim.point=Vector2(field.boundary(0)-1.25,0.)
	sim.heading=0.
	for j in 90:sim.tick(1./90,1.,0.,true,false)
	check(sim.point.length()<=field.boundary(0.)-1.2,"perimeter")
	print("Map ",field.marker," · ",field.field_name," · ",sim.cleared.size()," cleared · ",impacts," hoof strikes")
func run():
	seed(67)
	ride=load("res://ride.tscn").instantiate()
	root.add_child(ride)
	ride.horse.strike.connect(func(_where,_force):impacts+=1)
	while ride.loading: await process_frame
	ride.set_process(false)
	ride.audio.muted=true
	var old:int=ride.field.marker
	var sample:PackedFloat32Array=ride.field.terrain.duplicate()
	var original_start:Vector2=ride.field.start
	check_run()
	key(KEY_N)
	while ride.loading: await process_frame
	check(ride.field.marker!=old and sample!=ride.field.terrain,"new terrain")
	check_run()
	await ride.load_map(old)
	check(ride.field.start==original_start and ride.field.terrain==sample,"reproducible map")
	if OS.get_environment("ROWAN_TEST_SAVE")=="1":
		# Use only a dedicated scratch user data directory for the save test.
		key(KEY_B)
		key(KEY_N)
		while ride.loading:await process_frame
		key(KEY_L)
		while ride.loading:await process_frame
		check(ride.field.marker==old and ride.field.terrain==sample,"favorite map file")
	print("Finished with ",failures," failures.")
	ride.audio.stop()
	await create_timer(.228).timeout
	quit(mini(1,failures))
