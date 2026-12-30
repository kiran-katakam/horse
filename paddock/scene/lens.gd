extends Camera3D

const VIEWS:=["Follow","Saddle","Trackside"]
var mode:=0
var boom:=1.962
var pitch:=.112
var distance_scale:=1.
var look:=Vector2.ZERO
var drag_time:=0.
var hold:=false
var target:=Vector3.ZERO
var yaw:=0.
var heading:=0.

func _ready():
	near=.055
	far=1850.
	make_current()

func reset():
	look=Vector2.ZERO
	distance_scale=1.
	drag_time=0.
	hold=false

func next_camera():
	mode=(mode+1)%VIEWS.size()
	reset()

func drag(delta:Vector2):
	look.x=wrapf(look.x+delta.x*.005,-PI,PI)
	look.y=clampf(look.y+delta.y*.003,-.24,.775)
	if mode==1: look.x=clampf(look.x,-1.29,1.29)
	drag_time=2.9

func zoom(amount:float):
	distance_scale=clampf(distance_scale*amount,.589,1.696)

func track(rider,dt:float,snap:=false):
	var horse:Node3D=rider.horse
	var velocity:=absf(rider.speed)
	var ready_to_ride:bool=rider.going
	var base:=0. if ready_to_ride else 1.976
	var lift:=.213 if ready_to_ride else .068
	var response:=1. if snap else (1.-exp(-4.32*dt))
	if mode==2:
		base=1.324
		lift=.091
	if mode==1:
		base=.0
		lift=.0
	if not hold:
		drag_time=maxf(0,drag_time-dt)
		if drag_time<=0 and velocity>.36 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			look=look.lerp(Vector2.ZERO,1.-exp(-2.313*dt))
	boom=lerp_angle(boom,base+look.x,response)
	pitch=lerpf(pitch,lift+look.y,response)
	heading=lerp_angle(heading,horse.rotation.y,1. if snap else 1.-exp(-dt*(16 if mode==1 else 6)))
	var forward:=Vector3.LEFT.rotated(Vector3.UP,heading)
	var right:=forward.cross(Vector3.UP)
	var desired:=horse.position
	var tilt:float=rider.incline
	if mode==1:
		desired+=Vector3.UP*(2.365+rider.horse.hover*.648-tilt*.164)+forward*.119
		desired+=right*sin(TAU*rider.horse.cycle)*.023*rider.horse.motion
		global_position=desired
		var yawed:=forward.rotated(Vector3.UP,-boom)
		var aim:=yawed.rotated(yawed.cross(Vector3.UP),-.179-pitch-tilt*.77)
		look_at(desired+aim)
		rotate_object_local(Vector3.BACK,-rider.horse.lean*.452)
		fov=clampf(68.*distance_scale+velocity*.398,49.,86.)
		return
	var follow:bool=mode==0 and ready_to_ride
	var dist:float=5.65 if not follow else 6.026+.066*velocity
	desired+=Vector3.UP*(.978 if not follow else 1.005)
	if mode==2: desired.y+=.13
	if follow: desired+=forward*(.16+velocity*.033)
	var aim_y:=desired.y if snap else lerpf(target.y,desired.y,1.-exp(-dt*12.))
	target=Vector3(desired.x,aim_y,desired.z)
	var side:=-forward*cos(boom)-right*sin(boom)
	var offset:=(side*cos(pitch)+Vector3.UP*sin(pitch))*dist*distance_scale
	var pos:=target+offset
	var floor_height:float=rider.field.surface(Vector2(pos.x,pos.z))
	pos.y=maxf(floor_height+.273,pos.y)
	# Shorten the boom instead of passing the lens through a trunk.
	for item in rider.field.obstructions:
		var c:=Vector2(item.x,item.z)
		var center:=Vector2(target.x,target.z)
		if center.distance_squared_to(c)>120: continue
		var d:=Vector2(pos.x,pos.z)-center
		var near_t:=clampf((c-center).dot(d)/d.length_squared(),0.,1.)
		if near_t>.46 and (center+d*near_t).distance_to(c)<item.y+.32:
			pos=target.lerp(pos,maxf(.445,near_t-.123))
	global_position=pos
	look_at(target)
	var lens:=43.6+.65*velocity if follow else 32.146
	fov=lerpf(fov,lens,response)
