extends RefCounted
var random := RandomNumberGenerator.new()
var draw := SurfaceTool.new()
var far_tree := false

func f(low:float,high:float) -> float:
	return random.randf_range(low,high)

func point(p:Vector3,n:Vector3,col:Color):
	draw.set_color(col)
	draw.set_normal(n)
	draw.add_vertex(p)

func branch(start:Vector3,tip:Vector3,width:float,end:float,sides:int):
	var axis:Vector3=(tip-start).normalized()
	var p:Vector3=axis.cross(Vector3.FORWARD).normalized()
	var q:Vector3=axis.cross(p)
	for i in sides:
		var t:=TAU*i/sides
		var u:=TAU*(i+1)/sides
		var a:=p*cos(t)+q*sin(t)
		var b:=p*cos(u)+q*sin(u)
		var bark:=Color(.148,.096,.059)*f(.67,1.14)
		point(start+a*width,a,bark)
		point(start+b*width,b,bark)
		point(tip+a*end,a,bark)
		point(tip+a*end,a,bark)
		point(start+b*width,b,bark)
		point(tip+b*end,b,bark)

func leaves(origin:Vector3,r:float,slim:bool):
	var radii:=Vector3(r,r*(1.37 if slim else .77),r)
	for j in (38 if far_tree else 208):
		var direction:=Vector3(f(-1,1),f(-1,1),f(-1,1)).normalized()
		var p:=origin+direction*radii*pow(f(.03,1.0),.38)
		var size:=f(.115,.298)*r*(2.29 if far_tree else 1.)
		var a:=Vector3(f(-1,1),f(-.9,.6),f(-1,1)).normalized()*size
		var b:=a.cross(Vector3(f(-1,1),1,f(-1,1))).normalized()*size*f(.53,.953)
		var n:=(direction+Vector3.UP*1.46+a*1.61).normalized()
		var col:=Color(.13,.226,.041).lerp(Color(.387,.392,.096),f(.0,.646))*f(.63,1.422)
		draw.set_uv(Vector2(0,0))
		point(p-a-b,n,col)
		draw.set_uv(Vector2(0,1))
		point(p-a+b,n,col)
		draw.set_uv(Vector2(1,1))
		point(p+a+b,n,col)
		point(p+a+b,n,col)
		draw.set_uv(Vector2(1,0))
		point(p+a-b,n,col)
		draw.set_uv(Vector2(0,0))
		point(p-a-b,n,col)

func tree(slim:bool,distant:=false) -> ArrayMesh:
	far_tree=distant
	random.seed=513 if slim else 981
	draw.begin(Mesh.PRIMITIVE_TRIANGLES)
	draw.set_uv(Vector2.ZERO)
	var top:=Vector3(0,9.24 if slim else 6.83,0)
	branch(Vector3.DOWN*.45,top,.292 if slim else .416,.069,11)
	for i in 24:
		var theta:=i*2.399
		var radial:=Vector3(cos(theta),0,sin(theta))
		var h:=lerpf(1.551,top.y-.3,i/24.)
		var fork:=Vector3.UP*h
		var length:=f(.788,1.348) if slim else f(2.104,4.491)
		length*=1.-.672*pow(i/24.,3.)
		var elbow:=fork+radial*length*.535+Vector3.UP*f(.236,.873)
		var end:=fork+radial*length+Vector3.UP*f(1.176,2.173)
		branch(fork,elbow,.124,.091,5)
		branch(elbow,end,.097,.037,5)
		var hold:=random.state
		leaves(end,f(.919,1.215) if slim else f(1.597,2.153),slim)
		random.state=hold
	draw.index()
	return draw.commit()

func leaf_spray()->Texture2D:
	# A cutout for the outer twigs. The red channel carries variations in leaf tone.
	random.seed=476
	var mask:=Image.create(192,192,false,Image.FORMAT_RGBA8)
	for i in 202:
		var dir:=Vector2.from_angle(f(0,TAU))
		var center:=Vector2(96,96)+dir*sqrt(f(.0,1.))*f(57.,80.)
		dir=dir.rotated(f(-1.24,1.24))
		var length:=f(7.,15.)
		var width:=f(3.7,9.6)
		var tone:=f(.34,.96)
		for y in range(-15,16):
			for x in range(-15,16):
				var offset:=Vector2(x,y)
				var along:=offset.dot(dir)/length
				var across:=offset.cross(dir)/width
				if along*along+across*across>1.+.09*cos(20.*along):continue
				var vein:=.116 if absf(across)<.087 else 0.
				mask.set_pixelv(Vector2i(center+offset),Color(tone+.12*across+vein,0,0,1))
	mask.generate_mipmaps()
	return ImageTexture.create_from_image(mask)

func tuft() -> ArrayMesh:
	random.seed=5124
	draw.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		var r:=f(.021,.229)
		var angle:=f(0.,TAU)
		var right:=Vector3(cos(angle),0,sin(angle))
		var p:=right*r
		var q:=Vector3(-right.z,0,right.x)*f(.004,.013)
		var h:=f(.094,.291)
		var tip:=p+Vector3.UP*h+right*(r*.45+.029)
		var mid:=p.lerp(tip,.585)-right*.023
		var dry:=f(.0,1.)
		point(p-q,Vector3.UP,Color(0,dry,0))
		point(p+q,Vector3.UP,Color(0,dry,0))
		point(mid-q*.683,Vector3.UP,Color(.5,dry,0))
		point(mid-q*.683,Vector3.UP,Color(.5,dry,0))
		point(p+q,Vector3.UP,Color(0,dry,0))
		point(mid+q*.683,Vector3.UP,Color(.5,dry,0))
		point(mid-q*.683,Vector3.UP,Color(.5,dry,0))
		point(mid+q*.683,Vector3.UP,Color(.5,dry,0))
		point(tip,Vector3.UP,Color(1,dry,0))
	draw.index()
	return draw.commit()
