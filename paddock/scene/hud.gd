extends Control
const FONT=preload("res://art/Trail.ttf")
const WHITE=Color("fff9e9")
const GOLD=Color("ffdb92")
const MOSS=Color("122820")
const HELP=[
	["W   /   S","Ride forward   /   brake and back up"],
	["A   /   D","Steer left   /   right"],
	["Shift   /   Control","Hold while riding to gallop   /   walk"],
	["Space","Jump a rail"],
	["C   /   Drag   /   Scroll","Switch view   /   look around   /   zoom"],
	["N   /   R","New map   /   return to the start"],
	["B   /   L","Save this map   /   load your saved map"],
	["F   /   H   /   M","Full screen   /   hide display   /   mute"],
	["Esc","Pause or resume"]
]
var ride
var notice:=""
var notice_time:=0.
var show_guide:=false
var concealed:=false
var fade:=GradientTexture2D.new()
var cache:=0.
var saved:=""

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.gradient=Gradient.new()
	fade.gradient.colors=PackedColorArray([Color("0a1b1600"),Color("0a170f9b")])
	fade.fill_to=Vector2(0,1)
	fade.height=128

func message(words:String):
	notice=words
	notice_time=2.55
	queue_redraw()

func _process(dt):
	notice_time-=dt
	cache-=dt
	if cache<=0:
		cache=.05
		queue_redraw()

func panel(rect:Rect2,ink:Color,radius:=12):
	var style:=StyleBoxFlat.new()
	style.bg_color=ink
	style.set_corner_radius_all(radius)
	style.corner_detail=15
	draw_style_box(style,rect)

func label(p:Vector2,words:String,pt:int,color:=WHITE,center:=false):
	if center:
		p.x-=FONT.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x*.5
	draw_string(FONT,p,words,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,color)

func _draw():
	if not ride: return
	var w:=size.x
	var h:=size.y
	var c:=size*.5
	if ride.loading:
		draw_rect(Rect2(Vector2.ZERO,size),MOSS)
		label(c+Vector2(0,-6),"R  O  W  A  N",32,WHITE,true)
		label(c+Vector2(0,42),"Preparing the paddock",17,GOLD,true)
		return
	if show_guide:
		draw_rect(Rect2(Vector2.ZERO,size),Color("101b1577"))
		panel(Rect2(c-Vector2(318,298),Vector2(636,596)),Color("10241ff7"),22)
		label(c+Vector2(-268,-235),"Ride paused",32)
		label(c+Vector2(-268,-198),ride.field.field_name+"    /    Map "+str(ride.field.marker),17,GOLD)
		for j in HELP.size():
			var p:=c+Vector2(-268,-140+42*j)
			draw_line(p-Vector2(0,26),p+Vector2(536,-26),Color("ede3bb2d"))
			label(p,HELP[j][0],16,GOLD)
			label(p+Vector2(211,0),HELP[j][1],16)
		label(c+Vector2(0,257),"Press Esc to resume",17,GOLD,true)
		return
	if concealed: return
	draw_texture_rect(fade,Rect2(0,h-158,w,158),false)
	draw_texture_rect(fade,Rect2(0,0,w,-138),false)
	label(Vector2(44,56),"R  O  W  A  N",24)
	label(Vector2(45,84),ride.field.field_name+"   /   "+str(ride.field.marker),15)
	label(Vector2(w-146,55),"Esc    Menu",16)
	var m=ride.rider
	var v:=absi(roundi(m.speed*3.6))
	label(Vector2(43,h-56),str(v),42)
	label(Vector2(47+FONT.get_string_size(str(v),HORIZONTAL_ALIGNMENT_LEFT,-1,42).x,h-59),"km/h",15)
	label(Vector2(46,h-28),ride.horse.gait.to_upper(),14,GOLD)
	var total:=("%d m"%m.distance) if m.distance<1000 else ("%.2f km"%(m.distance*.001))
	label(Vector2(w-117,h-57),total,24,WHITE,true)
	label(Vector2(w-117,h-29),"%d / %d  JUMPS"%[m.cleared.size(),ride.field.JUMPS],14,GOLD,true)
	if not m.going:
		var hints:=[["W A S D","Ride"],["Shift","Gallop"],["Space","Jump"],["C","View"],["N","New map"]]
		var pos:=w*.5-342
		for pair in hints:
			var span:=FONT.get_string_size(pair[0],HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+22.
			panel(Rect2(pos,h-75,span,33),Color("fff9e9eb"),7)
			label(Vector2(pos+span*.5,h-52),pair[0],16,MOSS,true)
			label(Vector2(pos+span+11,h-52),pair[1],17)
			pos+=span+FONT.get_string_size(pair[1],HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+45
	elif ride.lens.mode!=1:
		draw_compass(c.x,53.)
	if notice_time>0.:
		var span:=FONT.get_string_size(notice,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+52.
		panel(Rect2((w-span)/2,36,span,46),Color("10231dd7"),23)
		label(Vector2(c.x,66),notice,17,WHITE,true)

func draw_compass(x:float,y:float):
	var best:=INF
	var direction:=0.
	for j in ride.field.hurdles.size():
		if j in ride.rider.cleared: continue
		var post:Vector3=ride.field.hurdles[j].origin
		var delta:Vector2=Vector2(post.x,post.z)-ride.rider.point
		var angle:float=wrapf(delta.angle()-ride.rider.heading,-PI,PI)
		var cost:=delta.length()*(1.+.67*absf(angle))
		if cost<best:
			best=cost
			direction=angle
	if best==INF:
		label(Vector2(x,y),"All jumps cleared",16,GOLD,true)
		return
	for j in range(-9,10):
		var p:=Vector2(x+j*12,y)
		draw_line(p-Vector2(0,5 if j%3==0 else 2),p+Vector2(0,3),Color("fcf5d99c"),1.6)
	var m:=Vector2(x+clampf(direction/1.571,-1,1)*108,y-14)
	draw_colored_polygon([m+Vector2(-5,-6),m+Vector2(5,-6),m],GOLD)
	label(Vector2(x,y+26),"NEXT JUMP",12,WHITE,true)
