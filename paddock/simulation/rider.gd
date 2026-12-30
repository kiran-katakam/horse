extends RefCounted
## Fixed-timestep navigation. Distance drives footfall phase independently of display rate.
const Field=preload("res://scene/field.gd")
const Horse=preload("res://simulation/rowan.gd")
const JUMP_TIME:=.972
var field:Field
var horse:Horse
var point:=Vector2.ZERO
var heading:=0.
var speed:=0.
var steering:=0.
var flight:=0.
var lift:=0.
var cooldown:=0.
var jump_speed:=0.
var distance:=0.
var cleared:Dictionary={}
var target:=0.
var incline:=0.
var camber:=0.
var going:=false
var blocked:=false
signal landed(at:Vector3)
signal cleared_rail

func reset(at_start:=true):
	if at_start:
		point=field.start
		heading=field.heading
	speed=0
	target=0
	steering=0
	lift=0
	flight=0
	going=false
	blocked=false
	cooldown=0.
	incline=0
	camber=0
	horse.lean=0.
	horse.landing=0.
	horse.alert=.75
	update_ground(1.,0.)
	horse.animate(0.,0.,0.,0.,0.,0.)

func jump():
	if cooldown<=0. and flight<=0. and speed>=-.1:
		flight=.0001
		jump_speed=maxf(speed,3.7)
		speed=jump_speed
		horse.alert=.861

func tick(dt:float,urge:float,reins:float,gallop:bool,walk:bool):
	var prior_speed:=speed
	cooldown=maxf(cooldown-dt,0.)
	steering=lerpf(steering,reins,1.-exp(-dt*7.8))
	var transition:=1.-smoothstep(3.,13.,absf(speed))
	var yaw_rate:=steering*lerpf(.872,1.828,transition)*(.834 if speed<0 else 1.)
	if flight>0:
		yaw_rate*=.183
		flight+=dt/JUMP_TIME
		if flight>=1.:
			flight=0.
			cooldown=.316
			horse.landing=1.
			landed.emit(field.at(point))
		else:
			speed=jump_speed
	else:
		target=0.
		if urge>0: target=1.712 if walk else (13.16 if gallop else 5.47)
		if urge<0: target=-1.83
		var change:=4.41 if urge==0 else (8.92 if target<speed else 5.156)
		speed=move_toward(speed,target,dt*change)
	heading=wrapf(heading-yaw_rate*dt,-PI,PI)
	var facing:=Vector2.from_angle(heading)
	lift=4.*flight*(1.-flight)*(1.052+clampf(jump_speed*.017,0,.206))
	var prev:=point
	var proposed:=point+facing*dt*speed
	point=field.resolve(prev,proposed,lift)
	var actual:=prev.distance_to(point)
	blocked=absf(speed)>.04 and actual<.26*dt*absf(speed)
	if blocked:
		speed=0.
		jump_speed=0.
	if actual>.00001: going=true
	if lift>.59:
		for j in field.hurdles.size():
			if j in cleared: continue
			var h:=field.hurdles[j].affine_inverse()
			var pos:=h*field.at(point)
			if absf(pos.x)<2.14 and pos.z*(h*field.at(prev)).z<=0. and actual>0.:
				cleared[j]=true
				cleared_rail.emit()
	distance+=actual
	var slope:=1.-2.*flight if flight>0 else 0.
	update_ground(dt,lift)
	var accel:=clampf((speed-prior_speed)/dt,-7.,7.)
	horse.animate(dt,signf(speed)*minf(actual/dt,absf(speed)),steering,flight,slope,accel)

func update_ground(dt:float,height:float):
	var axis:=-Vector2.from_angle(heading)
	var lateral:=axis.orthogonal()
	var surface_pitch:=atan((field.surface(point+.78*axis)-field.surface(point-.78*axis))/1.56)
	var surface_roll:=-atan((field.surface(point+.36*lateral)-field.surface(point-.36*lateral))/.72)
	var blend:=1.-exp(-28.*dt)
	incline=lerpf(incline,surface_pitch,blend)
	camber=lerpf(camber,surface_roll,blend)
	horse.position=field.at(point,height)
	horse.rotation=Vector3(camber,PI-heading,incline)
	field.details.set_shader_parameter("center",point)
	for leg in 4:
		var foot:=Vector3(-.674 if leg<2 else .862,0,.171 if leg%2==0 else -.171)
		var probe:=horse.transform*foot
		horse.contacts[leg]=clampf(field.surface(Vector2(probe.x,probe.z))+height-probe.y,-.147,.147)
