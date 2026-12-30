extends Node3D
## Absolute transforms in the bind space, shared by one Skeleton3D and all three skins.
signal strike(local_point: Vector3, intensity: float)
const ASSETS = [preload("res://art/bay.res"),preload("res://art/bridle.res"),preload("res://art/groom.res")]
const NAMES = ["Root","Withers","Crest","Poll","Ear L","Ear R","Jaw","Dock","Tail 1","Tail 2","Tail 3"]
const LINES = [
	[Vector3(-.688,1.208,.166),Vector3(-.535,.923,.166),Vector3(-.619,.519,.166),Vector3(-.607,.188,.166),Vector3(-.674,0,.166)],
	[Vector3(.734,1.312,.174),Vector3(.553,.886,.174),Vector3(.925,.56,.174),Vector3(.929,.188,.174),Vector3(.862,0,.174)]]
const STEP = [Vector4(.0,.5,.75,.25), Vector4(0,.5,.5,0), Vector4(.59,.43,.16,0)]
const STAND = Vector4(.076,-.087,.052,-.129)
var skeleton := Skeleton3D.new()
var coat := ShaderMaterial.new()
var pose: Array[Transform3D] = []
var contacts := Vector4.ZERO
var grounded := [true,true,true,true]
var cycle := 0.0
var clock := 0.0
var motion := 0.0
var alert := 0.0
var landing := 0.0
var lean := 0.0
var sway := 0.0
var neck := 0.0
var follow := 0.0
var ear_position := Vector3.ZERO
var saddle := Vector3.ZERO
var hover := 0.0
var gait := "Stand"

func _ready():
	coat.shader = preload("res://materials/horse.gdshader")
	pose.resize(29)
	add_child(skeleton)
	var binding := Skin.new()
	for b in 29:
		skeleton.add_bone(NAMES[b] if b<NAMES.size() else "Joint %d"%b)
		binding.add_bind(b,Transform3D.IDENTITY)
		pose[b] = Transform3D.IDENTITY
	for part in ASSETS:
		var skin := MeshInstance3D.new()
		skin.mesh = part
		skin.skin = binding
		skin.skeleton = NodePath("..")
		skin.material_override = coat
		skin.extra_cull_margin = 1.75
		skeleton.add_child(skin)
	animate(0,0,0,0,0,0)

func rotate_about(p:Vector3,angles:Vector3) -> Transform3D:
	var r := Basis.from_euler(angles)
	return Transform3D(r,p-r*p)

func link(a:Vector3,b:Vector3,c:Vector3,d:Vector3) -> Transform3D:
	var r := Basis(Quaternion(a.direction_to(b),c.direction_to(d)))
	return Transform3D(r,c-r*a)

# Phase couples the length of the grounded part of each stride to actual travel.
func step(i:int, mode:int, rate:float, velocity:float) -> Vector3:
	var t := fposmod(cycle+STEP[mode][i],1.)
	var contact:float = [.643,.41,.235][mode]
	var reach := clampf(velocity*contact/(2*rate),-.39,.68)
	if t<=contact:
		return Vector3(lerpf(-reach,reach,t/contact),0,0)
	var u := (t-contact)/(1.-contact)
	var fold := sin(PI*u)
	var swing := sin(TAU*u)
	var stride := reach*cos(PI*u)+swing*reach*(.56 if mode==2 else .228)
	var lift:float = [.138,.234,.364][mode]*fold*(1.+swing*.32)
	var curl := fold*(.739+.62*swing)*(.62 if mode==0 else 1.)
	return Vector3(stride,lift*(.825 if i>1 else 1.),curl)

func limb(i:int,offset:Vector3,bend:float,air:float):
	var hind := i>=2
	var side := 1. if i%2==0 else -1.
	var mirror := Vector3(1,1,side)
	var leg:Array = LINES[int(hind)]
	var pivot:Vector3 = leg[0]*mirror
	var elbow:Vector3 = leg[1]*mirror
	var knee:Vector3 = leg[2]*mirror
	var fetlock:Vector3 = leg[3]*mirror
	var toe:Vector3 = leg[4]*mirror
	var shoe := rotate_about(toe,Vector3(0,bend*.094,offset.z+.36*offset.x))
	var plant := toe+Vector3(offset.x,offset.y+contacts[i]*(1-air),-bend*offset.x*.106)
	shoe.origin += plant-toe
	var ankle := shoe*fetlock
	var top := pose[0]*pivot
	var shoulder := pose[0]*elbow
	shoulder.x+=offset.x*(.43 if hind else .52)-offset.y*(.79 if hind else .42)
	shoulder.y+=.275*offset.y
	if not hind:
		shoulder+=Vector3(.25,.07,0)*smoothstep(.419,.833,-offset.x)
	# The hock and knee bend on opposite sides of the two-link chain.
	var a := elbow.distance_to(knee)
	var b := fetlock.distance_to(knee)
	var delta := shoulder.direction_to(ankle)
	var length := clampf(shoulder.distance_to(ankle),absf(a-b)+.01,a+b-.00025)
	shoulder = ankle-delta*length
	var axial := (length*length+a*a-b*b)/(2*length)
	var transverse := sqrt(maxf(0.,a*a-axial*axial))*(1. if hind else -1.)
	var mid := shoulder+delta*axial+Vector3(-delta.y,delta.x,0).normalized()*transverse
	var j := 11+4*i
	pose[j]=link(pivot,elbow,top,shoulder)
	pose[j+1]=link(elbow,knee,shoulder,mid)
	pose[j+2]=link(knee,fetlock,mid,ankle)
	pose[j+3]=shoe
	var on_floor := offset.y<.012 and air<.018
	if on_floor and not grounded[i] and absf(motion)>.1:
		strike.emit(plant,.33+.62*motion)
	grounded[i]=on_floor

func animate(dt:float,speed:float,steering:float,flight:float,rise:float,acceleration:float):
	clock+=dt
	var v := absf(speed)
	var trot := smoothstep(1.81,3.25,v)
	var canter := smoothstep(4.68,6.77,v)
	var rate := lerpf(lerpf(.74+v*.099,1.19+v*.086,trot),1.52+v*.047,canter)
	gait = "Back" if speed<-.13 else ("Stand" if v<.13 else ("Walk" if v<2.63 else ("Trot" if v<5.71 else ("Canter" if v<9.21 else "Gallop"))))
	if flight>0: gait="Jump"
	var air := sin(PI*flight)
	var walk := smoothstep(.04,.92,v)
	motion=walk*(.32+.68*minf(1,v/12.))
	cycle=fposmod(cycle+dt*rate*walk,1.)
	var beat := TAU*cycle
	alert=maxf(0,alert-dt)
	landing=move_toward(landing,0,dt*3.85)
	lean=lerpf(lean,steering*(.038+v*.012),1.-exp(-6.*dt))
	sway=lerpf(sway,steering*.181,1.-exp(-5.*dt))
	var oscillation := lerpf(sin(2.*beat-1.21),sin(beat+.46),canter)
	var suspension := walk*oscillation*(.022+.026*trot+.039*canter)*(1.-air)
	hover=suspension-.085*sin(landing*PI)+.005*sin(clock*2.)
	var tilt := .056*canter*sin(beat-1.07)-.38*rise-.006*acceleration
	pose[0]=rotate_about(Vector3(0,.96,0),Vector3(lean,0,tilt))
	pose[0].origin.y+=hover
	var nod := walk*(.053+.045*(1.-trot)*sin(2.*beat)-.024*oscillation+.053*canter)
	neck=lerpf(neck,nod+.061*sin(clock*1.17)*(1.-walk)-.121*minf(1,alert)+.093*air,1-exp(-6.*dt))
	follow=lerpf(follow,sway+.12*(1-walk)*sin(.765*clock),1-exp(-4.*dt))
	pose[1]=pose[0]*rotate_about(Vector3(-.552,1.403,0),Vector3(0,.38*follow,.65*neck))
	pose[2]=pose[1]*rotate_about(Vector3(-.791,1.719,0),Vector3(0,.36*follow,.49*neck))
	pose[3]=pose[2]*rotate_about(Vector3(-1.011,1.898,0),Vector3(.064*follow,follow,.046-.33*neck-.18*air))
	ear_position=pose[3]*Vector3(-1.07,2.136,0)
	saddle=pose[0]*Vector3(-.064,1.603,0)
	var blink := 1.-smoothstep(0.,.124,absf(fposmod(clock+.5*sin(clock*.67),4.4)-2.75))
	for i in 2:
		var s := 1.-2*i
		var flick := pow(maxf(0,cos(1.37*clock+s*1.97)),28)
		pose[4+i]=pose[3]*rotate_about(Vector3(-1.029,1.998,s*.071),Vector3(s*(.057+.31*flick),.47*flick,-.64*flick+.09*minf(alert,1.)))
		var center := Vector3(-1.232,1.85,s*.119)
		var lids := Basis.from_scale(Vector3(1,1.-blink*.925,1))
		pose[27+i]=pose[3]*Transform3D(lids,center-lids*center)
	var previous := pose[0]
	for i in 4:
		var lash := sin(clock*3.2-i*.918)*pow(maxf(0.,sin(clock*.983)),6)
		var swish := .041*sin(clock*2.7-i*.92)+.159*lash+.078*motion*sin(beat-.73*i)
		previous=previous*rotate_about(Vector3(1.087,1.416-i*.346,0),Vector3(swish+sway*.383,0,.136*motion+.111*air+.032*sin(clock*2.-i)))
		pose[7+i]=previous
	for i in 4:
		var offset := step(i,0,rate,speed).lerp(step(i,1,rate,speed),trot).lerp(step(i,2,rate,speed),canter)
		offset=Vector3(STAND[i],0,0).lerp(offset,walk)
		var tuck := Vector3(.054-.59*smoothstep(.42,.91,flight),.438,1.07) if i<2 else Vector3(.53-.68*smoothstep(.28,.77,flight),.322,.669)
		limb(i,offset.lerp(tuck,smoothstep(0.,.66,air)),steering,air)
	for i in pose.size():
		skeleton.set_bone_pose(i,pose[i])
	coat.set_shader_parameter("respiration",sin(clock*(1.88+motion)))
	coat.set_shader_parameter("stream",motion)
	coat.set_shader_parameter("seconds",clock)
	coat.set_shader_parameter("crosswind",steering*motion)
