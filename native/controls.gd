extends Control

signal action(id: String)

const SERIF = preload("res://assets/Marcellus.ttf")
var sans := FontVariation.new()
const MARK = preload("res://assets/equus.svg")
const POSES = [preload("res://assets/idle.png"), preload("res://assets/walk.png"), preload("res://assets/trot.png"), preload("res://assets/gallop.png")]
const SWATCH = [Color("884529"), Color("211e20"), Color("c16a34"), Color("dad6ce")]
const INK = Color("28251e")
const IVORY = Color("fffdf5")
const DARK = Color("231d15ce")
const GUIDE = [
	["Drag  /  arrow keys", "Rotate the view"],
	["Pinch  /  scroll  /  + −", "Zoom toward the pointer"],
	["Shift-drag  /  right-drag", "Pan while zoomed"],
	["Double-click  /  R", "Reset the camera"],
	["Click  /  C", "Call the horse"],
	["1 – 4", "Choose a gait"],
	["Space  /  S", "Play or pause  /  change speed"],
	["M  /  F  /  H", "Sound  /  full screen  /  hide controls"]
]

var controls := {}
var app: Node3D
var help := false
var fade := GradientTexture2D.new()

func _ready():
	sans.base_font = preload("res://assets/Manrope.ttf")
	sans.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 630}
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color("1b110500"), Color("161007c0")])
	fade.fill_to = Vector2(0,1)
	for i in 4:
		add_button("coat"+str(i), app.COATS[i])
		add_button("gait"+str(i), app.GAITS[i])
	add_button("sound", "Sound  (M)")
	add_button("help", "Viewer controls  (?)")
	add_button("fullscreen", "Full screen  (F)")
	add_button("play", "Pause or play  (Space)")
	add_button("speed", "Playback speed  (S)")
	add_button("minus", "Zoom out  (−)")
	add_button("plus", "Zoom in  (+)")
	add_button("reset", "Reset view  (R)")
	resized.connect(layout)
	layout()

func add_button(id: String, hint: String):
	var b := BaseButton.new()
	b.name = id
	b.tooltip_text = hint
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.focus_mode = FOCUS_ALL
	b.pressed.connect(func(): action.emit(id))
	b.mouse_entered.connect(b.queue_redraw)
	b.mouse_exited.connect(b.queue_redraw)
	b.focus_entered.connect(b.queue_redraw)
	b.focus_exited.connect(b.queue_redraw)
	b.draw.connect(draw_button.bind(b, id))
	controls[id] = b
	add_child(b)

func place(id: String, x: float, y: float, w := 46, h := 46):
	controls[id].position = Vector2(x,y)
	controls[id].size = Vector2(w,h)

func layout():
	for i in 4:
		place("coat"+str(i), 42+49*i, size.y-99, 44,44)
		place("gait"+str(i), size.x/2-163+96*i, size.y-134, 94,66)
	for i in 3:
		place(["sound","help","fullscreen"][i], size.x-206+58*i, 36)
	place("play", size.x/2-218, size.y-124)
	place("speed", size.x-277, size.y-116, 64,48)
	place("minus", size.x-199, size.y-116, 48,48)
	place("plus", size.x-150, size.y-116, 48,48)
	place("reset", size.x-89, size.y-116, 48,48)
	refresh()

func refresh():
	for b in controls.values():
		b.visible = not help
		b.queue_redraw()
	queue_redraw()

func box(canvas: CanvasItem, rect: Rect2, radius: int, color: Color, border := Color.TRANSPARENT):
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(mini(radius, int(minf(rect.size.x, rect.size.y)*0.5)))
	style.corner_detail = 20
	style.bg_color = color
	style.border_color = border
	if border.a > 0:
		style.set_border_width_all(1)
	canvas.draw_style_box(style, rect)

func caption(item: CanvasItem, pos: Vector2, text: String, width: float, font_size := 15, color := IVORY):
	item.draw_string(sans, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)

func _draw():
	if help:
		draw_guide()
		return
	draw_texture_rect(fade, Rect2(0,size.y-210,size.x,210),false)
	draw_texture_rect(MARK, Rect2(40,31,55,55),false)
	draw_string(SERIF, Vector2(107,71), "E Q U U S", HORIZONTAL_ALIGNMENT_LEFT,-1,32,INK)
	var stroke := Color("fff3d844")
	box(self, Rect2(size.x/2-227,size.y-142,454,82),41,DARK,stroke)
	draw_line(Vector2(size.x/2-171,size.y-115),Vector2(size.x/2-171,size.y-87),stroke,1)
	caption(self, Vector2(0,size.y-27),"Drag to rotate     ·     Scroll to zoom     ·     Click to call",size.x,14)
	draw_string(sans, Vector2(46,size.y-112), "Coat    ·    " + app.COATS[app.selected_coat], HORIZONTAL_ALIGNMENT_LEFT,-1,16,IVORY)
	box(self, Rect2(size.x-199,size.y-116,97,48),24,DARK,stroke)
	draw_line(Vector2(size.x-151,size.y-102),Vector2(size.x-151,size.y-82),stroke)

func draw_guide():
	draw_rect(Rect2(Vector2.ZERO,size),Color("0e0b086e"))
	var center := size/2
	box(self, Rect2(center-Vector2(285,235),Vector2(570,470)),27,IVORY)
	draw_string(SERIF, center+Vector2(-245,-172), "Viewer controls", HORIZONTAL_ALIGNMENT_LEFT,-1,32,INK)
	for i in GUIDE.size():
		var anchor := center + Vector2(-245,-112+39*i)
		draw_line(anchor-Vector2(0,25),anchor+Vector2(488,-25),Color("dfd9cc"))
		draw_string(sans,anchor,GUIDE[i][0],HORIZONTAL_ALIGNMENT_LEFT,-1,15,INK)
		draw_string(sans,anchor+Vector2(204,0),GUIDE[i][1],HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("5d5346"))
	caption(self,center+Vector2(-245,205),"Click anywhere or press Esc to close",490,14,Color("605744"))

func draw_button(b: BaseButton, id: String):
	var c := b.size/2
	var rect := Rect2(Vector2.ZERO,b.size)
	var hot := b.is_hovered() or b.is_pressed()
	var top := id in ["fullscreen","help","sound"]
	var color := INK if top else IVORY
	if b.has_focus(true):
		box(b,rect.grow(3),36,Color.TRANSPARENT,color)
	if id.begins_with("coat"):
		var i := id.to_int()
		var radius := 17 if hot else 16
		for k in 16:
			var f := float(k)/16
			var shade: Color = SWATCH[i].darkened(0.32).lerp(SWATCH[i].lightened(0.26), f)
			b.draw_circle(c-Vector2(4,7)*f,radius*(1.0-f),shade,true,-1,true)
		b.draw_arc(c,radius,0,TAU,72,Color("fff4de94"),1.2,true)
		if app.selected_coat == i:
			b.draw_arc(c,21,0,TAU,72,IVORY,2.3,true)
		return
	if id.begins_with("gait"):
		var i := id.to_int()
		if i == app.rig.gait:
			box(b,rect,34,IVORY)
			color = INK
		elif hot:
			box(b,rect,34,Color("ffffff22"))
		b.draw_texture_rect(POSES[i],Rect2(c.x-23,6,46,32),false,color)
		caption(b, Vector2(0,55),app.GAITS[i],b.size.x,14,color)
		return
	if top:
		box(b,rect,28,IVORY if hot else Color("fffdf5b0"),Color("ffffff66"))
	elif id in ["reset","speed"]:
		box(b,rect,25,INK if hot else DARK,Color("fff3d844"))
	elif hot:
		box(b,rect,25,Color("ffffff24"))
	match id:
		"speed":
			caption(b,Vector2(0,30),str(app.time_scale)+"×",b.size.x,16)
		"minus","plus":
			b.draw_line(c-Vector2(8,0),c+Vector2(8,0),color,2,true)
			if id == "plus":
				b.draw_line(c-Vector2(0,8),c+Vector2(0,8),color,2,true)
		"play":
			if app.playing:
				for x in [-7,2]:
					box(b,Rect2(c+Vector2(x,-9),Vector2(5,18)),2,color)
			else:
				b.draw_colored_polygon([c+Vector2(-6,-10),c+Vector2(10,0),c+Vector2(-6,10)],color)
		"reset":
			b.draw_arc(c,9,3.45,8.94,44,color,2,true)
			b.draw_polyline([c+Vector2(-9,-8),c+Vector2(-9,-2),c+Vector2(-3,-2)],color,2,true)
		"fullscreen":
			for dir in [Vector2.ONE,Vector2(-1,1),Vector2(1,-1),-Vector2.ONE]:
				b.draw_polyline([c+dir*Vector2(3,8),c+dir*8,c+dir*Vector2(8,3)],color,2,true)
		"help":
			b.draw_arc(c,10,0,TAU,40,color,1.7,true)
			b.draw_circle(c-Vector2(0,4),1.3,color,true,-1,true)
			b.draw_line(c-Vector2(0,1),c+Vector2(0,5),color,2,true)
		"sound":
			b.draw_polyline([c+Vector2(-10,-4),c+Vector2(-6,-4),c+Vector2(-1,-8),c+Vector2(-1,8),c+Vector2(-6,4),c+Vector2(-10,4),c+Vector2(-10,-4)],color,1.8,true)
			if app.sound:
				for r in [6,10]:
					b.draw_arc(c,r,-0.82,0.82,20,color,1.8,true)
			else:
				for d in [1,-1]:
					b.draw_line(c+Vector2(4,3*d),c+Vector2(10,-3*d),color,1.8,true)
