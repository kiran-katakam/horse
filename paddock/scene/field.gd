extends Node3D
## The render mesh, vegetation and riding simulation use the same sampled surface.
const Flora=preload("res://scene/flora.gd")
const BOUNDS:=240
const WIDTH:=481
const MARGIN:=46
const JUMPS:=10
const SUN:=Vector3(-.744,.78,.514)
var flora:=Flora.new()
var random:=RandomNumberGenerator.new()
var topo:=FastNoiseLite.new()
var terrain:=PackedFloat32Array()
var details:=ShaderMaterial.new()
var plants: MultiMeshInstance3D
var weather: Texture2D
var marker:int
var trail_phase:float
var radius:float
var start:Vector2
var heading:float
var obstructions:=PackedVector3Array()
var hurdles:Array[Transform3D]=[]
var trees:Array[Mesh]=[]
var palette:float
var field_name:String

func f(a:float,b:float)->float:
	return random.randf_range(a,b)

func surface(p:Vector2)->float:
	var v:=p+Vector2(BOUNDS,BOUNDS)
	var i:=floori(v.x)+floori(v.y)*WIDTH
	if i<0 or i>=terrain.size()-WIDTH-1: return 0.
	var t:=v.x-floorf(v.x)
	return lerpf(lerpf(terrain[i],terrain[i+1],t),lerpf(terrain[i+WIDTH],terrain[i+1+WIDTH],t),v.y-floorf(v.y))

func at(p:Vector2,h:=0.)->Vector3:
	return Vector3(p.x,surface(p)+h,p.y)

func boundary(angle:float)->float:
	return radius+8.*sin(4.*angle+trail_phase)+5.*sin(7.*angle-trail_phase)

func track(angle:float)->float:
	return .695*radius+12.*sin(3.*angle+trail_phase)+6.*cos(5.*angle-trail_phase)

func route(angle:float)->Vector2:
	return Vector2.from_angle(angle)*track(angle)

func route_tangent(angle:float)->Vector2:
	return route(angle-.002).direction_to(route(angle+.002))

func trail(p:Vector2)->float:
	var oval:=p.length()-track(p.angle())
	var diagonal:=p.y-32.*sin(p.x*.03+trail_phase)-.37*p.x
	return oval if absf(oval)<absf(diagonal) else diagonal

func instance(mesh:Mesh,material:Material,placement:Array[Transform3D])->MultiMeshInstance3D:
	var data:=MultiMesh.new()
	data.transform_format=MultiMesh.TRANSFORM_3D
	data.mesh=mesh
	data.instance_count=placement.size()
	for i in placement.size():
		data.set_instance_transform(i,placement[i])
	var node:=MultiMeshInstance3D.new()
	node.multimesh=data
	node.material_override=material
	add_child(node)
	return node

func daylight():
	var cloud:=FastNoiseLite.new()
	cloud.seed=marker
	cloud.frequency=.013
	cloud.fractal_octaves=6
	weather=ImageTexture.create_from_image(cloud.get_seamless_image(512,512,false,false,.14))
	var sky_mat:=ShaderMaterial.new()
	sky_mat.shader=preload("res://materials/dawn.gdshader")
	sky_mat.set_shader_parameter("weather",weather)
	sky_mat.set_shader_parameter("sun_direction",SUN.normalized())
	var sky:=Sky.new()
	sky.sky_material=sky_mat
	sky.radiance_size=Sky.RADIANCE_SIZE_128
	var env:=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy=.51
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=.931
	env.tonemap_white=5.
	env.ssao_enabled=true
	env.ssao_radius=.624
	env.ssao_intensity=2.19
	env.ssao_detail=.764
	env.fog_enabled=true
	env.fog_light_color=Color(.737,.813,.892)
	env.fog_density=.00129
	env.fog_sky_affect=.122
	env.fog_sun_scatter=.196
	var world:=WorldEnvironment.new()
	world.environment=env
	add_child(world)
	var sun:=DirectionalLight3D.new()
	sun.light_energy=2.672
	sun.light_color=Color(1,.894,.744)
	sun.light_angular_distance=1.09
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=87.
	sun.directional_shadow_blend_splits=true
	sun.directional_shadow_split_1=.093
	sun.directional_shadow_split_2=.255
	sun.directional_shadow_split_3=.521
	sun.shadow_normal_bias=.86
	sun.shadow_bias=.037
	add_child(sun)
	sun.look_at(-SUN)

func generate(id:int):
	for node in get_children():
		remove_child(node)
		node.queue_free()
	hurdles.clear()
	obstructions.clear()
	marker=id
	random.seed=marker
	trail_phase=f(-PI,PI)
	radius=f(161.,195.)
	var places:=["Alder","Golden","Fern","Briar","Hawthorn","Willow","Clover","Silver","Copper","Birch"]
	var features:=["Vale","Meadows","Hollow","Ridge","Fields","Downs","Hill","Pastures"]
	field_name=places[id%places.size()]+" "+features[(id/places.size())%features.size()]
	topo.seed=id
	topo.frequency=f(.0072,.0103)
	topo.fractal_octaves=4
	palette=f(3.7,6.2)
	start=route(-PI*.5)
	heading=(-route_tangent(-PI*.5)).angle()
	daylight()
	build_ground()
	fencing()
	woodland()
	grassland()

func coordinate(i:int)->float:
	var extra:=absi(i)-BOUNDS
	return i if extra<=0 else signi(i)*(BOUNDS+extra+.368*extra*extra)

func build_ground():
	var side:=WIDTH+2*MARGIN
	var count:=side*side
	var positions:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var uv:=PackedVector2Array()
	positions.resize(count)
	normals.resize(count)
	uv.resize(count)
	var samples:=PackedFloat32Array()
	samples.resize(WIDTH*WIDTH*2)
	terrain.resize(WIDTH*WIDTH)
	for y in side:
		var z:=coordinate(y-BOUNDS-MARGIN)
		for x in side:
			var a:=coordinate(x-BOUNDS-MARGIN)
			var p:=Vector2(a,z)
			var i:=y*side+x
			var r:=p.length()
			var h:=topo.get_noise_2d(a,z)*palette
			if r>211.:
				var ridge:=.56+topo.get_noise_2d(.261*a,.261*z)*.524+.134*sin(7.*p.angle()+trail_phase)
				h+=smoothstep(211.,475.,r)*ridge*38.+smoothstep(461.,1040.,r)*ridge*122.
			var t:=trail(p) if r<332 else 20.
			positions[i]=Vector3(a,h,z)
			uv[i]=Vector2(absf(t),0)
			if x>=MARGIN and x<MARGIN+WIDTH and y>=MARGIN and y<MARGIN+WIDTH:
				var j:=(y-MARGIN)*WIDTH+x-MARGIN
				terrain[j]=h
				samples[2*j]=h
				samples[2*j+1]=absf(t)
	for i in count:
		if i<side or i>=count-side or i%side==0 or i%side==side-1:
			normals[i]=Vector3.UP
		else:
			normals[i]=(positions[i+side]-positions[i-side]).cross(positions[i+1]-positions[i-1]).normalized()
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://materials/meadow.gdshader")
	mat.set_shader_parameter("noise_map",weather)
	mat.set_shader_parameter("hay",preload("res://art/pasture.png"))
	# Shared grid topology. Each tile can be culled separately without seams.
	const TILE:=52
	var indices:=PackedInt32Array()
	for row in TILE:
		for col in TILE:
			var j:=row*(TILE+1)+col
			indices.append_array(PackedInt32Array([j,j+1,j+TILE+1,j+1,j+TILE+2,j+TILE+1]))
	for ty in range(0,side-1,TILE):
		for tx in range(0,side-1,TILE):
			var points:=PackedVector3Array()
			var directions:=PackedVector3Array()
			var trail_data:=PackedVector2Array()
			for line in range(ty,ty+TILE+1):
				var first:=line*side+tx
				points.append_array(positions.slice(first,first+TILE+1))
				directions.append_array(normals.slice(first,first+TILE+1))
				trail_data.append_array(uv.slice(first,first+TILE+1))
			var arrays:=[]
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX]=points
			arrays[Mesh.ARRAY_NORMAL]=directions
			arrays[Mesh.ARRAY_TEX_UV2]=trail_data
			arrays[Mesh.ARRAY_INDEX]=indices
			var land:=ArrayMesh.new()
			land.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			var pitch:=MeshInstance3D.new()
			pitch.mesh=land
			pitch.material_override=mat
			pitch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(pitch)
	details.shader=preload("res://materials/grass.gdshader")
	details.set_shader_parameter("height_field",ImageTexture.create_from_image(Image.create_from_data(WIDTH,WIDTH,false,Image.FORMAT_RGF,samples.to_byte_array())))

func grassland():
	var patches:Array[Transform3D]=[]
	var spread:=52.
	for i in 11034:
		var p:=Vector3(f(-.5,.5)*spread,0,f(-.5,.5)*spread)
		patches.append(Transform3D(Basis(Vector3.UP,f(-PI,PI)),p))
	details.set_shader_parameter("spread",spread)
	details.set_shader_parameter("center",start)
	plants=instance(flora.tuft(),details,patches)
	plants.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plants.custom_aabb=AABB(Vector3(-242,-22,-242),Vector3(484,44,484))

func woodland():
	if trees.is_empty():
		trees=[flora.tree(false),flora.tree(true),flora.tree(false,true),flora.tree(true,true)]
	var leaves:=ShaderMaterial.new()
	leaves.shader=preload("res://materials/canopy.gdshader")
	leaves.set_shader_parameter("spray",flora.leaf_spray())
	for k in 2:
		var clusters:Dictionary={}
		for j in 34:
			var angle:=f(-PI,PI)
			var site:=Vector2.from_angle(angle)*f(34.,260.)
			if j<21: site=Vector2.from_angle(angle)*(boundary(angle)+f(6,53))
			for i in random.randi_range(2,5):
				var p:=site+Vector2(f(-11,11),f(-12,12))
				if absf(trail(p))<7.8 or p.distance_to(start)<19. or p.length()>236.: continue
				var scale_factor:=f(.651,1.458)
				var basis:=Basis(Vector3.UP,f(-PI,PI)).scaled(Vector3.ONE*scale_factor)
				var cell:=Vector2i((p/49.).floor())
				if not clusters.has(cell):
					var batch:Array[Transform3D]=[]
					clusters[cell]=batch
				clusters[cell].append(Transform3D(basis,at(p)))
				obstructions.append(Vector3(p.x,.393*scale_factor,p.y))
		for group in clusters.values():
			var close:=instance(trees[k],leaves,group)
			var remote:=instance(trees[k+2],leaves,group)
			close.visibility_range_end=79.
			remote.visibility_range_begin=79.
			remote.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func beam(a:Vector3,b:Vector3,width:float,height:float)->Transform3D:
	var direction:=a.direction_to(b)
	var up:=Vector3.UP if absf(direction.y)<.99 else Vector3.LEFT
	var front:=direction.cross(up).normalized()
	var frame:=Basis(b-a,front.cross(direction)*height,front*width)
	return Transform3D(frame,(a+b)*.5)

func fencing():
	var timber:Array[Transform3D]=[]
	var paint:Array[Transform3D]=[]
	var red:Array[Transform3D]=[]
	var n:=ceili(radius*TAU/3.4)
	for i in n:
		var a:=TAU*i/n
		var b:=TAU*(i+1)/n
		var p:=at(Vector2.from_angle(a)*boundary(a))
		var q:=at(Vector2.from_angle(b)*boundary(b))
		timber.append(beam(p-Vector3.UP*.17,p+Vector3.UP*1.43,.168,.168))
		for level in [.371,.784,1.216]:
			timber.append(beam(p+Vector3.UP*level,q+Vector3.UP*level,.072,.123))
	for j in JUMPS:
		var angle:=-PI*.5-.375-j*TAU/JUMPS+f(-.09,.09)
		var p:=route(angle)
		var tangent:=route_tangent(angle)
		var right:=Vector3(-tangent.y,0,tangent.x)
		var pos:=at(p)
		var basis:=Basis(right,Vector3.UP,right.cross(Vector3.UP))
		hurdles.append(Transform3D(basis,pos))
		for s in [-1.,1.]:
			var a:Vector3=pos+right*s*2.51
			paint.append(beam(a-Vector3.UP*.45,a+Vector3.UP*1.248,.127,.134))
			red.append(beam(a+Vector3.UP*1.164,a+Vector3.UP*1.274,.174,.163))
		for level in [.282,.635]:
			for k in range(-4,5):
				var mid:Vector3=pos+Vector3.UP*level+right*k*.557
				var rail:=beam(mid-right*.28,mid+right*.28,.104,.112)
				if k%2==0: paint.append(rail)
				else: red.append(rail)
	boxes(timber,Color(.34,.228,.146))
	boxes(paint,Color(.94,.893,.754))
	boxes(red,Color(.619,.155,.073))

func boxes(transforms:Array[Transform3D],color:Color):
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=color
	mat.roughness=.837
	var mesh:=BoxMesh.new()
	mesh.size=Vector3.ONE
	instance(mesh,mat,transforms)

# Constrain a proposed stride to the rail, then slide around local obstacles.
func resolve(old:Vector2,next:Vector2,lift:float)->Vector2:
	var p:=next.limit_length(boundary(next.angle())-1.23)
	for item in obstructions:
		var center:=Vector2(item.x,item.z)
		if p.distance_squared_to(center)<pow(item.y+.81,2):
			p=center+center.direction_to(old)*(item.y+.81)
	for h in hurdles:
		var relative:=h.affine_inverse()*at(p,lift)
		if absf(relative.x)>2.87 or absf(relative.z)>1.09: continue
		var limit:=1.38 if absf(relative.x)>2.17 else .59
		if relative.y<limit:
			var prior:=h.affine_inverse()*at(old,lift)
			if absf(relative.z)<absf(prior.z) or signf(prior.z)!=signf(relative.z):
				var diff:=h.basis.z*(signf(prior.z)*1.09-relative.z)
				p+=Vector2(diff.x,diff.z)
	return p
