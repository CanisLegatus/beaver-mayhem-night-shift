extends Node3D
## A real opened book. +Y up, +Z toward reader. Only four page textures exist.
signal exercise_requested(exercise:Dictionary)
signal changed
signal inspection_changed(inspecting:bool)
const Book=preload("res://scripts/cards/library/book_data.gd")
const Ink=preload("res://scripts/cards/spatial/book_binding_ink.gd")
const Page=preload("res://scripts/cards/spatial/book_page.gd")
const Fullscreen=preload("res://scripts/cards/spatial/book_fullscreen.gd")
var page_index:int=0
var book_id:String=""
var reading:Dictionary={}
var camera:Camera3D
var extent:=Vector2(.58,.42)
var font_scale:=1.0
var _book:Dictionary={}
var _index:Array=[]
var _pages:Array=[]
var _slots:Array=[]
var _surfaces:Array=[]
var _leaf:Node3D
var _ribbon:MeshInstance3D
var _moving=false
var _base_y:float=.022
var _turn:Tween
var _size_half:Vector2
var _curl_shader:Shader
var _cover_hinge:Node3D
var _left_parts:Array=[]
var _closed=false
var _orbit:Node3D
var _model:Node3D
var _inspection=false
var _yaw=.56
var _pitch=-.15
var _velocity=Vector2.ZERO
var _held=false
var _last_drag_ms=0
var _legacy=false
var _legacy_style:Dictionary={}
var _legacy_geometry=false
var _ink_view:SubViewport
var _ink_meshes:Array=[]
var _rear_cover:MeshInstance3D
var _spine_mesh:MeshInstance3D
var effects_muted=false
var _rustle:AudioStreamPlayer3D
var _landing:AudioStreamPlayer3D
var _fullscreen
var _closed_scale:=1.0
var _closed_fit_local:=PackedVector3Array()
var _world_model:Dictionary={}
const LEGACY_BINDINGS={"zamshel":["#245448","#d4a959"],"censer":["#4b2734","#c18a57"],"thimble":["#344f6b","#dfa275"],"b.navigation":["#284a5a","#d6b77d"],"b.ledger":["#304e48","#e6bb79"],"b.bell":["#553739","#b6d5aa"],"b.map":["#394963","#e3bdb9"],"b.rest":["#304e48","#e6bb79"],"b.binding":["#553739","#b6d5aa"],"b.ovenbook":["#394963","#e3bdb9"]}

func setup(id:String,progress:Dictionary,cam:Camera3D,dim:Vector2)->bool:
	var found=Book.read(id)
	if found.is_empty():return false
	_legacy=false;_legacy_style={}
	return _setup_content(id,found,progress,cam,dim)

func _setup_content(id:String,found:Dictionary,progress:Dictionary,cam:Camera3D,dim:Vector2)->bool:
	book_id=id;reading=progress;camera=cam
	# The printed pages and physical spread share their true aspect ratio.
	# Square-ish pages preserve readable text and fit landscape phones.
	var height:=maxf(.10,dim.y)
	extent=Vector2(2.*height*float(Page.W)/float(Page.H),height)
	_closed_scale=clampf(dim.x/extent.x,.4,1.)
	_book=found;_index=Book.make_index(found)
	font_scale=clampf(float(reading.get("font_px",20))/20.,.75,1.35)
	_repaginate()
	var record:Dictionary=_record()
	page_index=_locate(str(record.get("chapter","__toc")),int(record.get("page",0)),int(record.get("sub",0)))
	_build();_display(page_index);_save()
	return true
## Keep every original page verbatim; original folio IDs retain save compatibility.
func setup_legacy(id:String,title:String,manuscript:Array,legacy_mark:int,progress:Dictionary,cam:Camera3D,dim:Vector2,style:Dictionary={})->bool:
	if manuscript.is_empty():return false
	_legacy=true;_legacy_style=style.duplicate()
	var pages=[]
	for text in manuscript:
		if text is Dictionary:
			var content:Dictionary=text.duplicate(true)
			content.text=str(content.get("text",""))
			if not content.get("examples") is Array:content.examples=[]
			pages.append(content)
		else:pages.append({"text":str(text),"examples":[]})
	if id in ["zamshel","censer","thimble","b.ledger","b.bell","b.map","b.rest","b.binding","b.ovenbook"]:
		# Attach on an existing logical folio; original text/folio index is unchanged.
		var at=clampi(pages.size()/3,0,pages.size()-1)
		pages[at]["illustration"]="res://assets/books/lore_illustrations/%s.webp"%id.replace(".","_")
	var book={"id":id,"title":title,"chapters":[{"id":"legacy","title":title,"pages":pages}]}
	var records:Dictionary=progress.get("books",{})
	if not records.has(id):
		records[id]={"chapter":"legacy","page":clampi(legacy_mark,0,pages.size()-1),"sub":0}
		progress.books=records
	return _setup_content(id,book,progress,cam,dim)
func legacy_page()->int:
	if _pages.is_empty():return 0
	if _legacy:return int(_pages[page_index].local) if _pages[page_index].chapter=="legacy" else 0
	return page_index

func _font_px()->int:return roundi(38.*font_scale)
func page_count()->int:return _pages.size()
func _record()->Dictionary:
	return reading.get("books",{}).get(book_id,{})
func _locate(chapter:String,local:int,sub:int)->int:
	var closest=0
	for i in _pages.size():
		var p=_pages[i]
		if p.chapter==chapter and int(p.local)==local:
			closest=i
			if int(p.sub)==sub:return i
	return closest
func _repaginate():_pages=Page.paginate(_book,_index,_font_px())
func _mark_key(i:int)->String:
	var p=_pages[i]
	return "%s:%d"%[p.chapter,p.local]
func _save():
	if _pages.is_empty():return
	var p=_pages[page_index]
	var records:Dictionary=reading.get("books",{})
	var rec:Dictionary=_record()
	rec.chapter=p.chapter;rec.page=p.local;rec.sub=p.sub
	records[book_id]=rec;reading.books=records;reading.font_px=roundi(font_scale*20.)
	changed.emit()
func _mat(c:Color)->StandardMaterial3D:
	var m=StandardMaterial3D.new();m.albedo_color=c;m.roughness=.91
	return m
## Real rounded rectangles with beveled top/bottom edges; no BoxMesh shells.
func _rounded(dim:Vector3)->ArrayMesh:
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var radius=minf(dim.x,dim.z)*.034
	var bevel=minf(dim.y*.30,radius*.45)
	var rings=[]
	for level in [Vector2(-dim.y*.5,bevel),Vector2(-dim.y*.5+bevel,0),Vector2(dim.y*.5-bevel,0),Vector2(dim.y*.5,bevel)]:
		var list=[]
		for c in 4:
			var angle=float(c)*PI*.5
			var center=Vector2(signf(cos(angle+PI*.25))*(dim.x*.5-radius),signf(sin(angle+PI*.25))*(dim.z*.5-radius))
			for j in 6:
				var t=angle+float(j)*PI/10.
				var q=center+Vector2(cos(t),sin(t))*(radius-level.y)
				list.append(Vector3(q.x,level.x,q.y))
		rings.append(list)
	for y in range(3):
		for i in 24:
			var j=(i+1)%24
			for v in [rings[y][i],rings[y+1][j],rings[y+1][i],rings[y][i],rings[y][j],rings[y+1][j]]:st.add_vertex(v)
	for i in 24:
		var j=(i+1)%24
		for v in [Vector3(0,dim.y*.5,0),rings[3][i],rings[3][j],Vector3(0,-dim.y*.5,0),rings[0][j],rings[0][i]]:st.add_vertex(v)
	st.generate_normals();return st.commit()
func _block(parent:Node3D,dim:Vector3,pos:Vector3,c:Color)->MeshInstance3D:
	var mesh=MeshInstance3D.new();mesh.mesh=_rounded(dim);mesh.material_override=_mat(c);parent.add_child(mesh);mesh.position=pos;return mesh
# Newsprint is a thin, flexible sheet with slightly irregular fore-edge.
# UVs stay on the actual leaf. No hardcover, corner rounding or spine.
func _paper_block(parent:Node3D,dim:Vector3,pos:Vector3,c:Color)->MeshInstance3D:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in [-1,1]:
		var y:=dim.y*.5*float(face)
		for ix in 10:
			for iz in 12:
				var order:Array= [Vector2(0,0),Vector2(1,1),Vector2(1,0),Vector2(0,0),Vector2(0,1),Vector2(1,1)] if face>0 else [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]
				for corner:Vector2 in order:
					var uv:=Vector2((float(ix)+corner.x)/10.,(float(iz)+corner.y)/12.)
					var edge:=.0010*sin(uv.y*13.)*pow(absf(uv.x-.5)*2.,9.)
					var wave:=.00010*sin(uv.x*9.+uv.y*11.)+.00008*pow(absf(uv.y-.5)*2.,7.)
					st.set_uv(Vector2(uv.x if face>0 else 1.-uv.x,uv.y))
					st.add_vertex(Vector3((uv.x-.5)*dim.x+edge,y+wave,(uv.y-.5)*dim.z))
	st.generate_normals()
	var mesh:=MeshInstance3D.new();mesh.mesh=st.commit()
	var material:=_mat(c);material.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh.material_override=material;parent.add_child(mesh);mesh.position=pos;return mesh
func _periodical()->bool:return bool(_legacy_style.get("paper",false)) or bool(_legacy_style.get("notebook",false))
func _paper_print(mesh:MeshInstance3D)->void:
	var material:=_mat(Color.WHITE)
	material.albedo_texture=_ink_view.get_texture()
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	mesh.material_override=material
func _build():
	_leave_fullscreen()
	_curl_shader=Shader.new()
	_curl_shader.code="""shader_type spatial;
		uniform sampler2D ink : source_color, filter_linear_mipmap;
		uniform float curl=0.0;
		uniform float direction=1.0;
		void vertex(){
			float u=direction>0.0?UV.x:1.0-UV.x;
			float a=sin(u*3.14159265);
			VERTEX.y+=curl*a*direction;
		}
		void fragment(){ALBEDO=texture(ink,UV).rgb;ROUGHNESS=0.94;}
	"""
	if is_instance_valid(_turn):_turn.kill()
	for c in get_children():remove_child(c);c.queue_free()
	_slots.clear();_surfaces.clear();_ink_meshes.clear();_left_parts.clear();_moving=false;_closed=false;_inspection=false;_velocity=Vector2.ZERO
	_orbit=Node3D.new();add_child(_orbit)
	_model=Node3D.new();_orbit.add_child(_model)
	var colors:Array=LEGACY_BINDINGS.get(book_id,["#315D65","#E8CA8D"])
	var leather=Color(str(_legacy_style.get("leather",colors[0])))
	var gold=Color(str(_legacy_style.get("accent",colors[1])))
	var x:float=extent.x*.5;var z:float=extent.y
	var is_paper:=bool(_legacy_style.get("paper",false))
	var is_notebook:=bool(_legacy_style.get("notebook",false))
	var thin:=is_paper or is_notebook
	var cover_thickness:=.00024 if is_paper else .0012 if is_notebook else .007
	var thickness:float=z*(.005 if is_paper else .022 if is_notebook else .064)
	_base_y=thickness
	_size_half=Vector2(x*.995,z*.988) if is_paper else Vector2(x*.94,z*.94)
	for side in [-1,1]:
		var base_count=_model.get_child_count()
		var cover_base:=_paper_block(_model,Vector3(x,cover_thickness,z),Vector3(x*.5*side,cover_thickness*.5,0),leather) if thin else _block(_model,Vector3(x,cover_thickness,z),Vector3(x*.5*side,cover_thickness*.5,0),leather)
		if side>0:_rear_cover=cover_base
		if thin:
			# Actual individual leaves, not a solid rounded block of paper.
			for j in (3 if is_paper else 6):
				var height:float=cover_thickness+(thickness-cover_thickness)*float(j+1)/(4. if is_paper else 7.)
				_paper_block(_model,Vector3(x*.989,.00018,z*.983),Vector3(side*x*.50,height,0),Color("#d3ccb5") if j%2==0 else Color("#ece6d0"))
		else:
			_block(_model,Vector3(x*.96,thickness-cover_thickness,z*.965),Vector3(side*x*.49,(thickness+cover_thickness)*.5,0),Color("#d4c39f"))
			for j in 9:
				var height=cover_thickness+.0005+(thickness-cover_thickness-.001)*float(j)/9.
				_block(_model,Vector3(x*.96,.00035,z*.967),Vector3(side*x*.49,height,0),Color("#a99b80"))
		if side<0:
			for k in range(base_count,_model.get_child_count()):_left_parts.append(_model.get_child(k))
	var spine=CylinderMesh.new();spine.top_radius=thickness*.43;spine.bottom_radius=spine.top_radius;spine.height=z;spine.radial_segments=24
	var binding=MeshInstance3D.new();_spine_mesh=binding;binding.mesh=spine;binding.material_override=_mat(leather.darkened(.16));_model.add_child(binding);binding.rotation.x=PI*.5;binding.position.y=thickness*.42
	for i in 4:
		var vp=SubViewport.new();vp.size=Vector2i(Page.W,Page.H);vp.disable_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_DISABLED;add_child(vp)
		var painter=Page.new();vp.add_child(painter);painter.size=Vector2(Page.W,Page.H)
		_slots.append({"viewport":vp,"page":painter})
	# Each leaf is physically a separate surface from the page block.
	_surfaces.append(_plane(_model,Vector3(-x*(.50 if is_paper else .49),thickness+.0007,0),0))
	_surfaces.append(_plane(_model,Vector3(x*(.50 if is_paper else .49),thickness+.0007,0),0))
	_leaf=Node3D.new();_model.add_child(_leaf);_leaf.position.y=thickness+.002
	_surfaces.append(_plane(_leaf,Vector3(x*(.50 if is_paper else .49),0,0),0))
	_surfaces.append(_plane(_leaf,Vector3(x*(.50 if is_paper else .49),-.0006,0),PI))
	_leaf.hide()
	_left_parts.append(_surfaces[0])
	_cover_hinge=Node3D.new();_model.add_child(_cover_hinge);_cover_hinge.position.y=thickness+.004
	# One UV atlas shared by front, rear and spine, separate from the four paper textures.
	_ink_view=SubViewport.new();_ink_view.disable_3d=true;_ink_view.render_target_update_mode=SubViewport.UPDATE_ONCE;add_child(_ink_view)
	if thin:
		_ink_view.size=Vector2i(Page.W,Page.H)
		var paper=Page.new();paper.cover_only=true;_ink_view.add_child(paper);paper.size=Vector2(Page.W,Page.H)
		var front_page:Dictionary={}
		for pg:Dictionary in _pages:
			if pg.chapter!="__toc":front_page=pg;break
		paper.paint(front_page,0,_pages.size(),str(_book.title),_font_px(),false)
	else:
		_ink_view.size=Vector2i(Ink.W,Ink.H)
		var ink=Ink.new();ink.title=str(_book.title);ink.leather=leather;ink.foil=gold
		if _legacy:ink.imprint=str(_legacy_style.get("mark","BEAVER MAYHEM"))
		else:
			var cover_path="res://assets/cards/book_covers/%s.svg"%book_id
			if not ResourceLoader.exists(cover_path):cover_path="res://assets/books/intellectual/covers/%s.svg"%book_id
			if ResourceLoader.exists(cover_path):ink.cover=load(cover_path)
		_ink_view.add_child(ink);ink.size=Vector2(Ink.W,Ink.H)
	var front:=_paper_block(_cover_hinge,Vector3(x,cover_thickness,z),Vector3(x*.5,cover_thickness*.5,0),leather) if thin else _block(_cover_hinge,Vector3(x,cover_thickness,z),Vector3(x*.5,cover_thickness*.5,0),leather)
	var legacy_shell=_legacy and not thin and _copy_legacy_binding(x,z)
	_legacy_geometry=legacy_shell
	if thin:
		_paper_print(front)
		if is_paper:_paper_print(_rear_cover)
		_spine_mesh.hide()
	elif not legacy_shell:
		_print_binding(front,"fy");_print_binding(_rear_cover,"ry");_print_binding(_spine_mesh,"cy")
		for at in ([] if is_paper else [-.39,-.27,.27,.39]):
			var rib=CylinderMesh.new();rib.top_radius=thickness*.445;rib.bottom_radius=rib.top_radius;rib.height=.003;rib.radial_segments=24
			var m=MeshInstance3D.new();m.mesh=rib;m.material_override=_mat(gold.darkened(.15));_model.add_child(m);m.rotation.x=PI*.5;m.position=Vector3(0,thickness*.42,z*at)
	_cover_hinge.hide()
	if thin:
		_ribbon=MeshInstance3D.new();_model.add_child(_ribbon);_ribbon.hide()
	else:_ribbon=_block(_model,Vector3(.013,.0015,z*.13),Vector3(x*.86,thickness+.003,-z*.43),Color("#b85b3c"))
	var audio_path="res://assets/audio/sfx/page.ogg"
	if ResourceLoader.exists(audio_path):
		var stream=load(audio_path)
		for j in 2:
			var player=AudioStreamPlayer3D.new();player.stream=stream;player.unit_size=.45;player.max_distance=2.2
			player.bus="SFX" if AudioServer.get_bus_index("SFX")>=0 else "Master"
			add_child(player)
			if j==0:_rustle=player
			else:_landing=player
func _paper_sound(landing:bool=false):
	if effects_muted:return
	var p=_landing if landing else _rustle
	if is_instance_valid(p):
		p.volume_db=-23. if landing else -13.
		p.play(.322 if landing else .065)
func _copy_legacy_binding(x:float,z:float)->bool:
	var script:Script=load("res://scripts/books/cover.gd") if ResourceLoader.exists("res://scripts/books/cover.gd") else null
	if script==null:return false
	# Original Cover's _ready builds geometry off-tree; no temporary camera,
	# environment or lights are ever mounted in gameplay.
	var original=script.new()
	original.binding_id=book_id
	original._ready()
	original.set_binding(str(_book.title),book_id)
	if not is_instance_valid(original.front_cover) or not is_instance_valid(original.rear_cover) or not is_instance_valid(original.spine):
		original.free();return false
	for c in _cover_hinge.get_children():_cover_hinge.remove_child(c);c.free()
	_rear_cover.hide();_spine_mesh.hide()
	var scale_factor=Vector3(x/1.88,z/2.46,.11)
	var pos=[Vector3(x*.5,.0035,0),Vector3(x*.5,.0035,0),Vector3(0,_base_y*.5,0)]
	var pieces=[original.front_cover,original.rear_cover,original.spine]
	for i in 3:
		var part=pieces[i].duplicate(0) as Node3D
		var pivot=Node3D.new()
		var parent=_cover_hinge if i==0 else _model
		parent.add_child(pivot);pivot.position=pos[i];pivot.rotation.x=-PI*.5;pivot.scale=scale_factor
		pivot.add_child(part);part.position=Vector3.ZERO
		Ink.strip_labels(part);_print_binding(part,["fz","rz","sx"][i])
	original.free()
	return true

func _print_binding(mesh:MeshInstance3D,mode:String):
	Ink.ink_mesh(mesh,_ink_view.get_texture(),mode)
	_ink_meshes.append(mesh)

func _plane(parent:Node3D,pos:Vector3,angle:float)->MeshInstance3D:
	var p=PlaneMesh.new();p.size=_size_half;p.subdivide_width=32;p.subdivide_depth=2
	var arrays=p.get_mesh_arrays()
	var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var sign_side=1. if pos.x>0 else -1.
	if bool(_legacy_style.get("paper",false)):
		for i in verts.size():
			var outer:=clampf(verts[i].x*sign_side/_size_half.x+.5,0.,1.)
			verts[i].x+=.0012*sin(verts[i].z*31.)*pow(outer,8.)
			verts[i].y+=.00065*pow(1.-outer,4.)+.00030*(1.+sin(verts[i].z*24.))*pow(outer,6.)
	else:
		for i in verts.size():
			var u=(verts[i].x*_size_half.x/-_size_half.x if sign_side>0 else verts[i].x)/_size_half.x+.5
			verts[i].y+= pow(clampf(u,0.,1.),5.)*.0028
	arrays[Mesh.ARRAY_VERTEX]=verts
	var paper=ArrayMesh.new();paper.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mesh=MeshInstance3D.new();mesh.mesh=paper;parent.add_child(mesh);mesh.position=pos
	# Rotate the back of the turning leaf around its long axis so printing isn't mirrored.
	mesh.rotation.z=angle
	return mesh
func _bind(surface:int,slot:int):
	if surface>=2:
		var sh=ShaderMaterial.new();sh.shader=_curl_shader
		sh.set_shader_parameter("ink",_slots[slot].viewport.get_texture());sh.set_shader_parameter("direction",1. if surface==2 else -1.)
		_surfaces[surface].material_override=sh;return
	var m=StandardMaterial3D.new()
	m.albedo_texture=_slots[slot].viewport.get_texture()
	m.roughness=.96;m.metallic=0.;m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_surfaces[surface].material_override=m
func _paint(slot:int,i:int):
	var pg:Dictionary=_pages[i] if i>=0 and i<_pages.size() else {}
	if pg.is_empty() and bool(_legacy_style.get("notebook",false)):pg={"notebook":true,"blank":true,"title":"","rows":[]}
	_slots[slot].page.paint(pg,i,_pages.size(),str(_book.title),_font_px(),i>=0 and i<_pages.size() and _mark_key(i) in _record().get("marks",[]))
	_slots[slot].viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
func _display(i:int):
	var left=i-i%2
	_paint(0,left);_paint(1,left+1);_bind(0,0);_bind(1,1)
	_ribbon.visible=not _periodical() and _mark_key(i) in _record().get("marks",[])
	_ribbon.position.x=extent.x*(.43 if i%2 else -.43)
func goto_page(n:int):
	if _inspection or _moving or n<0 or n>=page_count() or n==page_index:return
	var old=page_index-page_index%2
	var target=n-n%2
	if old==target:
		page_index=n;_display(n);_save();return
	var forward=n>page_index
	page_index=n;_moving=true
	_paint(2,target);_paint(3,target+1)
	_leaf.rotation.z=0. if forward else PI
	if forward:
		_bind(2,1);_bind(3,2);_bind(1,3)
	else:
		_bind(2,3);_bind(3,0);_bind(0,2)
	_leaf.show();_ribbon.hide();_paper_sound()
	# Wait until the two pending SubViewports have rendered before moving the physical leaf.
	_turn=create_tween()
	_turn.tween_interval(.055)
	_turn.tween_method(func(p:float):
		_leaf.rotation.z=lerpf(0.,PI,p if forward else 1.-p)
		for j in [2,3]:
			_surfaces[j].material_override.set_shader_parameter("curl",sin(p*PI)*extent.x*.075)
	,0.,1.,.54).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_turn.finished.connect(func():
		_leaf.hide();_moving=false;_display(page_index);_save();_paper_sound(true))
func next_page():goto_page(mini(page_count()-1,page_index-page_index%2+2))
func prev_page():goto_page(maxi(0,page_index-page_index%2-2))
func goto_chapter(chapter:String)->bool:
	for i in _pages.size():
		if _pages[i].chapter==chapter:goto_page(i);return true
	return false
func goto_bookmark(index:int=0)->bool:
	var marks:Array=_record().get("marks",[])
	if index<0 or index>=marks.size():return false
	for i in _pages.size():
		if _mark_key(i)==marks[index]:goto_page(i);return true
	return false
func toggle_bookmark():
	if _inspection or _moving or _pages.is_empty():return
	var rec=_record().duplicate(true);var marks:Array=rec.get("marks",[])
	var key=_mark_key(page_index)
	if key in marks:marks.erase(key)
	else:marks.append(key)
	rec.marks=marks
	var records:Dictionary=reading.get("books",{});records[book_id]=rec;reading.books=records
	_display(page_index);_save()
func set_font_scale(factor:float):
	if _inspection or _moving or _pages.is_empty():return
	var old=_pages[page_index];font_scale=clampf(factor,.75,1.35)
	_repaginate();page_index=_locate(old.chapter,old.local,old.sub);_display(page_index);_save()
func _physical_bounds()->AABB:
	var x=extent.x*.5
	if _inspection:return AABB(Vector3(-.005,-.006,-extent.y*.51),Vector3(x+.010,_base_y+.024,extent.y*1.02))
	return AABB(Vector3(-x-.005,-.006,-extent.y*.51),Vector3(extent.x+.010,_base_y+.024,extent.y*1.02))
func visual_fit_points()->PackedVector3Array:
	# Out-of-world reading camera is independent. Legacy framing callers still
	# receive the closed, camera-relative envelope, not the reparented meshes.
	if is_fullscreen() and not _closed_fit_local.is_empty():
		var frozen:=PackedVector3Array()
		for point in _closed_fit_local:frozen.append(to_global(point))
		return frozen
	return _actual_fit_points()
func _actual_fit_points()->PackedVector3Array:
	var pts=PackedVector3Array()
	if not is_instance_valid(_model):return pts
	var b=_physical_bounds()
	for ix in [0.,1.]:
		for iy in [0.,1.]:
			for iz in [0.,1.]:pts.append(_model.to_global(b.position+b.size*Vector3(ix,iy,iz)))
	# Cover and turning leaf sweep above the ordinary block. Camera fitting
	# includes them during animation rather than zooming into clipped edges.
	if _moving:
		for hinge in [_cover_hinge,_leaf]:
			if not is_instance_valid(hinge) or not hinge.visible:continue
			for ix in [0.,extent.x*.5]:
				for iy in [-.008,.013]:
					for iz in [-extent.y*.5,extent.y*.5]:pts.append(hinge.to_global(Vector3(ix,iy,iz)))
	return pts
func is_fullscreen()->bool:return is_instance_valid(_fullscreen)
func _clone_index(original:Node,copy:Node,index:Dictionary)->void:
	index[original.get_instance_id()]=copy
	for i in mini(original.get_child_count(),copy.get_child_count()):_clone_index(original.get_child(i),copy.get_child(i),index)
func _enter_fullscreen()->bool:
	if is_fullscreen():return true
	if not is_inside_tree():return false
	_closed_fit_local.clear()
	for point in _actual_fit_points():_closed_fit_local.append(to_local(point))
	# A live MeshInstance must never migrate between independent World3D
	# viewports (the mobile GL renderer may keep world-local instance state).
	# Duplicate only the physical mesh tree, reuse its four ink textures and
	# the very same Book3D state. All gestures and leaf transforms target
	# the clone while the original closed binder remains hidden in its world.
	var clone:=_orbit.duplicate(0) as Node3D
	if not is_instance_valid(clone):return false
	var original:=_orbit;var index:Dictionary={};_clone_index(original,clone,index)
	for node in [_model,_leaf,_cover_hinge,_ribbon]+_surfaces+_left_parts:
		if not index.has(node.get_instance_id()):clone.free();return false
	_world_model={"orbit":_orbit,"model":_model,"surfaces":_surfaces.duplicate(),"leaf":_leaf,"cover":_cover_hinge,"ribbon":_ribbon,"left":_left_parts.duplicate()}
	var copies:Array=[]
	for node:Node3D in _surfaces:copies.append(index[node.get_instance_id()])
	var left:Array=[]
	for node:Node3D in _left_parts:left.append(index[node.get_instance_id()])
	_model=index[_model.get_instance_id()]
	_leaf=index[_leaf.get_instance_id()]
	_cover_hinge=index[_cover_hinge.get_instance_id()]
	_ribbon=index[_ribbon.get_instance_id()]
	_orbit=clone;_surfaces=copies;_left_parts=left;original.hide()
	_fullscreen=Fullscreen.new();_fullscreen.setup(self,clone,extent);get_tree().root.add_child(_fullscreen)
	return true
func _exit_tree()->void:
	if is_fullscreen():
		var old=_fullscreen;_fullscreen=null;_world_model.clear();old.discard()
func _leave_fullscreen()->void:
	if not is_fullscreen():return
	var old=_fullscreen;_fullscreen=null
	if not _world_model.is_empty():
		_orbit=_world_model.orbit;_model=_world_model.model;_surfaces=_world_model.surfaces
		_leaf=_world_model.leaf;_cover_hinge=_world_model.cover;_ribbon=_world_model.ribbon;_left_parts=_world_model.left
		_world_model.clear()
		_orbit.show();_pose(_yaw,_pitch);_model.scale=Vector3(_closed_scale,1.,1.)
		_model.position=Vector3(-extent.x*.25*_closed_scale,-_base_y*.5,0)
		_cover_hinge.rotation.z=0.;_cover_hinge.show();_leaf.hide()
		for part in _left_parts:part.hide()
		_display(page_index);_ribbon.hide()
	old.discard();_closed_fit_local.clear()
func _reading_point(screen:Vector2)->Vector2:
	var size:Vector2=camera.get_viewport().get_visible_rect().size
	return screen*Vector2(_fullscreen.view.size)/Vector2(maxf(1.,size.x),maxf(1.,size.y))
func fullscreen_hit(screen:Vector2)->String:
	return _hit_with_camera(screen,_fullscreen.camera) if is_fullscreen() else "outside"
func book_hit(screen:Vector2)->String:
	return fullscreen_hit(_reading_point(screen)) if is_fullscreen() else _hit_with_camera(screen,camera)
func _hit_with_camera(screen:Vector2,cam:Camera3D)->String:
	if not is_instance_valid(cam) or not is_instance_valid(_model) or _pages.is_empty():return "outside"
	var origin=cam.project_ray_origin(screen)
	var a=_model.to_local(origin);var b=_model.to_local(origin+cam.project_ray_normal(screen)*100.)
	var bounds=_physical_bounds()
	if bounds.intersects_segment(a,b)==null:return "outside"
	var lo=INF;var hi=-INF
	for pt in _actual_fit_points():
		if cam.is_position_behind(pt):continue
		var y=cam.unproject_position(pt).y;lo=minf(lo,y);hi=maxf(hi,y)
	return "lower_edge" if screen.y>lerpf(lo,hi,.85) else "body"
func hit_book(screen:Vector2)->bool:return book_hit(screen)!="outside"
func swipe_book(delta:Vector2)->bool:
	if _moving or _inspection:return false
	if absf(delta.x)>absf(delta.y) and absf(delta.x)>12.:
		if delta.x<0:next_page()
		else:prev_page()
		return true
	if delta.y>12. and delta.y>absf(delta.x):return close_to_inspection()
	return false

func choose_fullscreen(screen:Vector2)->bool:
	return _choose_with_camera(screen,_fullscreen.camera) if is_fullscreen() else false
func choose_screen(screen:Vector2)->bool:
	if _moving:return true
	if _inspection:return open_from_inspection() if hit_book(screen) else false
	return choose_fullscreen(_reading_point(screen)) if is_fullscreen() else _choose_with_camera(screen,camera)
func _choose_with_camera(screen:Vector2,cam:Camera3D)->bool:
	if _moving:return true
	if not is_instance_valid(cam) or _pages.is_empty():return false
	var a=_model.to_local(cam.project_ray_origin(screen));var b=_model.to_local(cam.project_ray_origin(screen)+cam.project_ray_normal(screen)*100.)
	var d=b-a
	if absf(d.y)<.00001:return false
	var t=(_base_y-a.y)/d.y
	if t<0:return false
	var p=a+t*d
	if absf(p.x)>extent.x*.5 or absf(p.z)>extent.y*.5:return false
	if _moving:return true
	if _closed:return true
	var i=page_index-page_index%2+int(p.x>0)
	var center:=extent.x*.5*(.50 if bool(_legacy_style.get("paper",false)) else .49)*(1. if p.x>0 else -1.)
	var u=(p.x-center)/_size_half.x+.5
	var v=p.z/_size_half.y+.5
	var pixel=Vector2(u*Page.W,v*Page.H)
	if i<page_count():
		page_index=i
		if pixel.y>=958:
			if pixel.x>Page.W-86:toggle_bookmark()
			elif pixel.x>Page.W-200:set_font_scale(font_scale+.10)
			elif pixel.x>Page.W-320:set_font_scale(font_scale-.10)
			else:_save()
			return true
		for link in _slots[int(p.x>0)].page.links:
			if link.rect.has_point(pixel):
				if link.has("exercise"):exercise_requested.emit(link.exercise.duplicate(true))
				else:goto_chapter(link.target)
				return true
		if pixel.y<88:
			if pixel.x>Page.W*.58:
				var marks:Array=_record().get("marks",[])
				if not marks.is_empty():
					var at=marks.find(_mark_key(page_index))
					goto_bookmark(posmod(at+1,marks.size()))
			else:goto_page(0)
			return true
		
	if p.x<0:prev_page()
	else:next_page()
	return true


# Same tactile orbit tuning as scripts/books/cover.gd (yaw .56, pitch -.15,
# 0.009 rad/pixel, +/-0.85 pitch, 7.3/sec inertial damping).
# The old cover's separate WorldEnvironment and Camera must not be parented
# into gameplay; here these controls operate on the visible in-world binder.
func _pose(yaw:float,pitch:float):
	_yaw=wrapf(yaw,-PI,PI);_pitch=clampf(pitch,-.85,.85)
	_orbit.rotation=Vector3(_pitch,0.,-_yaw)
func is_inspecting()->bool:return _inspection
func is_transitioning()->bool:return _moving
func begin_inspection()->bool:
	if _moving or _pages.is_empty():return false
	_inspection=true;_closed=true;_held=false;_velocity=Vector2.ZERO
	_cover_hinge.show();_cover_hinge.rotation.z=0.
	for c in _left_parts:c.hide()
	_ribbon.hide();_model.scale=Vector3(_closed_scale,1.,1.);_model.position=Vector3(-extent.x*.25*_closed_scale,-_base_y*.5,0)
	_pose(.56,-.15);inspection_changed.emit(true);return true
func inspect_drag(delta:Vector2)->bool:
	if not _inspection or _moving:return false
	_held=true
	var t=Time.get_ticks_msec()
	var elapsed=clampf(float(t-_last_drag_ms)*.001,.012,.25)
	if _last_drag_ms==0:elapsed=.016
	_last_drag_ms=t
	var shift=delta*.009
	_pose(_yaw+shift.x,_pitch+shift.y)
	_velocity=(shift/elapsed).limit_length(6.)
	return true
func inspect_release():
	_held=false
	if Time.get_ticks_msec()-_last_drag_ms>130:_velocity=Vector2.ZERO
	_last_drag_ms=0
func _process(delta:float):
	if _inspection and not _moving and not _held and _velocity.length_squared()>.0005:
		_pose(_yaw+_velocity.x*delta,_pitch+_velocity.y*delta)
		_velocity*=exp(-7.3*delta)
func open_from_inspection()->bool:
	if not _inspection or _moving:return false
	_moving=true;_velocity=Vector2.ZERO;_held=false
	if not _enter_fullscreen():_moving=false;return false
	_cover_hinge.show();_paper_sound()
	var y=_yaw;var p=_pitch
	_turn=create_tween()
	_turn.tween_method(func(t:float):
		var align=smoothstep(0.,.54,t)
		_pose(lerp_angle(y,0.,align),lerpf(p,0.,align))
		var opening=smoothstep(.15,.98,t)
		_model.scale=Vector3(lerpf(_closed_scale,1.,opening),1.,1.)
		_model.position=Vector3(-extent.x*.25*_closed_scale,-_base_y*.5,0)*(1.-opening)
		_cover_hinge.rotation.z=PI*smoothstep(.14,.98,t)
	,0.,1.,.55)
	_turn.finished.connect(func():
		for c in _left_parts:c.show()
		_cover_hinge.hide();_model.position=Vector3.ZERO;_model.scale=Vector3.ONE;_pose(0.,0.)
		_moving=false;_inspection=false;_closed=false;_display(page_index);_save();inspection_changed.emit(false))
	return true
func close_to_inspection()->bool:
	if _moving or _inspection:return false
	_moving=true;_ribbon.hide();_cover_hinge.rotation.z=PI;_cover_hinge.show();_paper_sound()
	_turn=create_tween()
	_turn.tween_method(func(t:float):
		var bend=smoothstep(0.,.88,t)
		_cover_hinge.rotation.z=PI*(1.-bend)
		_model.position=Vector3(-extent.x*.25*_closed_scale,-_base_y*.5,0)*bend
		_model.scale=Vector3(lerpf(1.,_closed_scale,bend),1.,1.)
		_pose(.56*smoothstep(.5,1.,t),-.15*smoothstep(.5,1.,t))
		if bend>.35:
			for c in _left_parts:c.hide()
	,0.,1.,.55)
	_turn.finished.connect(func():
		_moving=false;_inspection=true;_closed=true;_leave_fullscreen();_save();inspection_changed.emit(true))
	return true
# Backward-compatible explicit calls; no incidental tap opens a closed book.
func begin_open():
	if not _inspection:begin_inspection()
	open_from_inspection()
func close_book():close_to_inspection()
