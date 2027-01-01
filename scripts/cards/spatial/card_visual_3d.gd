extends Node3D
## Physical poker-sized card, measured in local widths; y=0 rests on the table.
## Mesh reused by displayed face, materials and one compressed print atlas reused by every card.
const ATLAS = preload("res://assets/cards/spatial/playing_cards.jpg")
const BACK := 52
const CORNERS := 4
static var _cache: Dictionary = {}
static var _print: StandardMaterial3D
static var _edge: StandardMaterial3D
static var _selected: StandardMaterial3D
static var _selection_mesh: ArrayMesh
var card_id: int = -1
var display_id: int = -1
var down: bool = true
var _face: MeshInstance3D
var is_highlighted := false

static func make(id: int, display: int, face_down: bool) -> Node3D:
	var result := new()
	result.bind(id,display,face_down)
	return result

static func warm() -> void:
	# Call in the host preloading phase; no first-use mesh building during the shift.
	_init_materials()
	_selection_ring()
	for i in range(53):
		_mesh(i)

func bind(id: int, display: int, face_down: bool) -> void:
	card_id=id
	display_id=display
	down=face_down or display<0 or id<0
	if not is_instance_valid(_face):
		_face=MeshInstance3D.new()
		_face.name="Printed card"
		_face.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(_face)
	_face.mesh = _mesh(BACK if down else posmod(display,52))
	highlight(is_highlighted)

func highlight(value:bool) -> void:
	is_highlighted=value
	if is_instance_valid(_face):
		set_selected(_face,value)

## A warm gold printed-edge ribbon lies flush on the face, rather than only
## coloring the sub-pixel bevel. It never covers the corner rank or suit.
## Pooled and prewarmed; the ring has no shadow and is visible in darkness.
static func set_selected(face:MeshInstance3D,value:bool)->void:
	face.set_surface_override_material(1,_selected if value else null)
	var ribbon:=face.get_node_or_null("SelectionRibbon") as MeshInstance3D
	if not is_instance_valid(ribbon):
		if not value:return
		ribbon=MeshInstance3D.new()
		ribbon.name="SelectionRibbon"
		ribbon.mesh=_selection_ring()
		ribbon.layers=face.layers
		ribbon.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		face.add_child(ribbon)
	ribbon.visible=value

static func _selection_ring()->ArrayMesh:
	if _selection_mesh!=null:return _selection_mesh
	_init_materials()
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color("#ffce64")
	var outer:=_ring(.001,.006)
	var inner:=_ring(.027,.006)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in outer.size():
		var j:=(i+1)%outer.size()
		_triangle(st,outer[i],outer[j],inner[j],Vector3.UP)
		_triangle(st,outer[i],inner[j],inner[i],Vector3.UP)
	st.index()
	_selection_mesh=st.commit()
	_selection_mesh.surface_set_material(0,mat)
	return _selection_mesh

static func _init_materials() -> void:
	if _print != null: return
	_print=StandardMaterial3D.new()
	_print.albedo_texture=ATLAS
	_print.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_print.roughness=.76
	_print.metallic=0
	_edge=StandardMaterial3D.new()
	_edge.albedo_color=Color("#dac8a6")
	_edge.roughness=.93
	_selected=StandardMaterial3D.new()
	_selected.albedo_color=Color("#dca545")
	_selected.roughness=.62
	_selected.emission_enabled=true
	_selected.emission=Color("#b37827")
	_selected.emission_energy_multiplier=.45

static func _ring(inset:float,y:float) -> PackedVector3Array:
	var points:=PackedVector3Array()
	var r:=.057-inset
	var hubs:=[Vector2(.443,-.643),Vector2(.443,.643),Vector2(-.443,.643),Vector2(-.443,-.643)]
	for k in range(4):
		for step in range(CORNERS+1):
			var a:float=(-90.0+k*90.0+step*90.0/CORNERS)*PI/180.
			points.append(Vector3(hubs[k].x+cos(a)*r,y,hubs[k].y+sin(a)*r))
	return points

static func _uv(p:Vector3,face:int,reverse:bool) -> Vector2:
	# Texture top corresponds to far edge (-Z); bottom is near player (+Z).
	var uv:=Vector2(p.x+.5,(p.z+.7)/1.4)
	if reverse:uv.x=1.-uv.x
	return (Vector2((face%8)*192,(face/8)*256)+Vector2(6,6)+uv*Vector2(180,244))/2048.

static func _triangle(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,normal:Vector3,face:int=-1,reverse:bool=false) -> void:
	for p in [a,b,c]:
		st.set_normal(normal)
		st.set_uv(_uv(p,face,reverse) if face>=0 else Vector2.ZERO)
		st.add_vertex(p)

static func _mesh(face:int) -> ArrayMesh:
	_init_materials()
	if _cache.has(face):return _cache[face]
	var mesh:=ArrayMesh.new()
	var upper:=_ring(.001,.005)
	var outer_u:=_ring(0,.004)
	var outer_l:=_ring(0,.001)
	var lower:=_ring(.001,0.)
	var n:=upper.size()
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(n):
		var j:=(i+1)%n
		_triangle(st,Vector3(0,.005,0),upper[i],upper[j],Vector3.UP,face)
		_triangle(st,Vector3.ZERO,lower[j],lower[i],Vector3.DOWN,BACK,true)
	st.index()
	st.commit(mesh)
	mesh.surface_set_material(0,_print)
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings:=[upper,outer_u,outer_l,lower]
	for k in range(3):
		for i in range(n):
			var j:=(i+1)%n
			var a:Vector3=rings[k][i]
			var b:Vector3=rings[k][j]
			var c:Vector3=rings[k+1][j]
			var d:Vector3=rings[k+1][i]
			var normal:Vector3=(c-a).cross(b-a).normalized()
			_triangle(st,a,b,c,normal)
			_triangle(st,a,c,d,normal)
	st.index()
	st.commit(mesh)
	mesh.surface_set_material(1,_edge)
	_cache[face]=mesh
	return mesh
