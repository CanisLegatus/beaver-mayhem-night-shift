extends Node3D
const MeshFactory=preload("res://scripts/systems/scene_mesh_factory.gd")
const Picking=preload("res://scripts/systems/tabletop_interaction.gd")
const Craft=preload("res://scripts/intellectual/logic/craft.gd")
const Instrument=preload("res://scripts/intellectual/logic/instrument_craft.gd")
const Models=preload("res://scripts/intellectual/logic/models.gd")
const Stamp=preload("res://scripts/nightshift/evocorp_print.gd")
signal action_requested(action:Dictionary)
signal commands_requested(actions:Array)
const COLORS=["#bb4138","#e8b742","#4185ab","#568447","#a86ca3","#f3e5ce","#c68140","#393b43"]
var game:=""
var variant:=""
var extent:=Vector2(.85,.60)
var camera:Camera3D
var observation:Dictionary={}
var base:Node3D
var pieces:Node3D
var ink_preview:MeshInstance3D
var targets:Array=[]
var press_at:=Vector2.ZERO
var last_at:=Vector2.ZERO
var pressed:=false
var points:Array=[]
var selected:=-1
var selected_cell:=Vector2i(-1,-1)
var clue_page:=0
var sound:AudioStreamPlayer3D
var meshes:Dictionary={}
var materials:Dictionary={}
var board_height:=.018
var held_cap:MeshInstance3D
var held_cap_y:=0.0
var held_cap_tween:Tween
# Stable scene nodes keyed by their physical role. A move rarely changes
# the whole board; materials, positions and text update in place.
var part_nodes:Dictionary={}
var socket_batches:Dictionary={}
var part_seen:Dictionary={}
var part_counts:Dictionary={}
var reconciling:=false
var light_caps:Array=[]
var light_counter:Label3D
var mastermind_pegs:Array=[]
var mastermind_feedback:Array=[]
var mastermind_secret:Array=[]
var mastermind_cover:MeshInstance3D
var mastermind_lid_pivot:Node3D
var mastermind_lid_tween:Tween
var mastermind_cover_tag:Label3D
var mastermind_turn_mark:MeshInstance3D
var robot_nodes:Array=[]
var robot_labels:Array=[]
var robot_tweens:Dictionary={}
var robot_counter:Label3D
var sprout_edges:Array=[]
var sprout_edge_specs:Array=[]
var sprout_nodes:Array=[]
var sprout_labels:Array=[]
var sprout_footer:Label3D
var ei_bg:Array=[]
var ei_tiles:Array=[]
var ei_labels:Array=[]
var ei_palette:Array=[]
var ei_icons:Array=[]
var ei_tabs:Array=[]
var ei_palette_icons:Array=[]
var ei_label_centers:Array=[]
var ei_clue_labels:Array=[]
var ei_clue_header:Label3D
var cached_audio:AudioStream
var created_parts:=0
var reused_parts:=0
func setup(id:String,mode:String,dimensions:Vector2,cam:Camera3D)->void:
	game=id;variant=mode;extent=dimensions;camera=cam
	base=Node3D.new();base.name="CraftedInstrument";add_child(base)
	pieces=Node3D.new();pieces.name="WorkingParts";add_child(pieces)
	sound=AudioStreamPlayer3D.new();sound.bus=&"SFX" if AudioServer.get_bus_index("SFX")>=0 else &"Master";sound.unit_size=.6;add_child(sound)
	_prepare_sound()
	_build_base()
func _mat(c:String,rough:=.65,metal:=0.,tex:="")->Material:
	var key="%s:%s:%s:%s"%[c,rough,metal,tex]
	if not materials.has(key):materials[key]=Craft.material(Color(c),rough,metal,tex)
	return materials[key]
func _pos(p:Vector2,y:float=0.)->Vector3:return Vector3((p.x-.5)*extent.x,y,(p.y-.5)*extent.y)
func _part_key(raw:String)->String:
	var occurrence=int(part_counts.get(raw,0));part_counts[raw]=occurrence+1
	return raw+":"+str(occurrence)
func _mesh(parent:Node3D,m:Mesh,pos:Vector3,mat:Material,semantic:="")->MeshInstance3D:
	var node:MeshInstance3D
	var key=""
	if reconciling and parent==pieces:
		key=_part_key(semantic if semantic!="" else "mesh:%s:%s"%[m.get_rid().get_id(),pos])
		node=part_nodes.get(key)
		part_seen[key]=true
	if not is_instance_valid(node):
		node=MeshFactory.mesh_instance(parent,m,pos,mat)
		created_parts+=1
		if key!="":part_nodes[key]=node
	else:
		reused_parts+=1
		if node.mesh!=m:node.mesh=m
		if node.position!=pos:node.position=pos
		if node.material_override!=mat:node.material_override=mat
		if not node.visible:node.show()
	return node
func _plate(parent:Node3D,p:Vector2,sz:Vector2,h:float,col:String,y:=0.,bevel:=.003,tex:="")->MeshInstance3D:
	var w=sz.x*extent.x;var d=sz.y*extent.y
	var key="p:%0.5f:%0.5f:%0.5f:%0.5f"%[w,d,h,bevel]
	if not meshes.has(key):meshes[key]=Craft.tray(w,d,h,bevel)
	return _mesh(parent,meshes[key],_pos(p,y),_mat(col,.78,0.,tex))
func _peg(parent:Node3D,p:Vector2,r:float,h:float,col:String,y:=0.,metal:=0.,semantic:="")->MeshInstance3D:
	var key="peg:%0.5f:%0.5f"%[r,h]
	if not meshes.has(key):meshes[key]=Craft.lathe([[0,0],[r*.78,0],[r,.12*h],[r,.36*h],[r*.68,.48*h],[r*.68,.83*h],[r*.92,.94*h],[r*.72,h],[0,h]],20)
	return _mesh(parent,meshes[key],_pos(p,y),_mat(col,.42,metal),semantic)
func _tag(parent:Node3D,text:String,p:Vector2,meters:float,col:="#302921",height:=.001,semantic:="")->Label3D:
	var pos=_pos(p,height);var l:Label3D;var key=""
	if reconciling and parent==pieces:
		key=_part_key(semantic if semantic!="" else "label:%s:%0.5f"%[pos,meters])
		l=part_nodes.get(key);part_seen[key]=true
	if not is_instance_valid(l):
		l=Label3D.new();l.font_size=64;l.pixel_size=meters/64.;l.outline_size=0;l.shaded=true
		l.rotation_degrees.x=-90.;l.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		parent.add_child(l);created_parts+=1
		if key!="":part_nodes[key]=l
	else:reused_parts+=1
	if l.text!=text:l.text=text
	if l.position!=pos:l.position=pos
	if l.modulate!=Color(col):l.modulate=Color(col)
	if not l.visible:l.show()
	return l
func _ink_mesh(p:Array,width:float,y:float)->Mesh:
	var path=[]
	for q in p:path.append(_pos(Vector2(float(q[0]),float(q[1]))))
	if path.size()<2:return null
	var key="ink:"+str(path)+":"+str(width)+":"+str(y)
	if not meshes.has(key):meshes[key]=Craft.ink(path,width,y)
	return meshes[key]
func _line(parent:Node3D,p:Array,c:String,width:=.0015,y:=.021)->MeshInstance3D:
	var ink=_ink_mesh(p,width,y)
	if ink==null:return null
	return _mesh(parent,ink,Vector3.ZERO,_mat(c,.94))
func _target(p:Vector2,sz:Vector2,a:Dictionary,part:Node3D=null)->void:targets.append({"rect":Rect2(p-sz*.5,sz),"action":a,"part":part})
func _button(p:Vector2,sz:Vector2,text:String,a:Dictionary)->void:
	_plate(pieces,p,sz,.007,"#675741",board_height,.002)
	_tag(pieces,text,p,minf(extent.y*.041,.016),"#f3e2be",board_height+.0075)
	_target(p,sz,a)
# Factory print on the actual UV of a machined faceplate. Reuse the owner's
# original ink/wordmark rather than retyping them or attaching billboard text.
# One compact local texture/material per device, never rebuilt on a move.
func _brand_plate(p:Vector2,sz:Vector2,col:String,y:float,h:float)->MeshInstance3D:
	var panel:=_plate(pieces,p,sz,h,col,y,.002)
	var key:="brand:"+str(sz)+":"+col
	if not materials.has(key):
		var width:=512
		var aspect:=sz.x*extent.x/(sz.y*extent.y)
		var height:=maxi(32,roundi(width/aspect))
		var face:=Image.create(width,height,false,Image.FORMAT_RGBA8)
		face.fill(Color(col))
		var symbol:=Stamp.FOIL.get_image()
		if symbol.is_compressed():symbol.decompress()
		symbol.convert(Image.FORMAT_RGBA8)
		var word:=Stamp.WORD_FOIL.get_image()
		if word.is_compressed():word.decompress()
		word.convert(Image.FORMAT_RGBA8)
		var sw:=roundi(height*.62*symbol.get_width()/float(symbol.get_height()))
		var sh:=roundi(height*.62)
		var ww:=roundi(sw*1.55)
		var wh:=roundi(ww*word.get_height()/float(word.get_width()))
		symbol.resize(sw,sh,Image.INTERPOLATE_LANCZOS)
		word.resize(ww,wh,Image.INTERPOLATE_LANCZOS)
		var start_x:=width-12-sw-ww-8
		face.blend_rect(symbol,Rect2i(Vector2i.ZERO,symbol.get_size()),Vector2i(start_x,(height-sh)/2))
		face.blend_rect(word,Rect2i(Vector2i.ZERO,word.get_size()),Vector2i(start_x+sw+8,(height-wh)/2))
		face.generate_mipmaps()
		var material:=StandardMaterial3D.new()
		material.albedo_texture=ImageTexture.create_from_image(face)
		material.roughness=.84;material.cull_mode=BaseMaterial3D.CULL_DISABLED
		materials[key]=material
	panel.material_override=materials[key]
	panel.name="EvoCorpFactoryPrintedFace"
	panel.set_meta("factory_ink",true)
	return panel
func _surface_tag(text:String,p:Vector2,meters:float,col:String,top:float,semantic:="")->Label3D:
	# Physical print exactly on the host's top face; 0.08 mm separation
	# avoids z-fighting. No billboard, outline, emission or raised letters.
	var label:=_tag(pieces,text,p,meters,col,top+.00008,semantic)
	label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return label
func _frame(parent:Node3D,p:Vector2,outer:Vector2,inner:Vector2,y:float,h:float,bevel:float,col:String,rough:=.6,metal:=0.,texture:="")->MeshInstance3D:
	var w:=outer.x*extent.x;var d:=outer.y*extent.y;var iw:=inner.x*extent.x;var id:=inner.y*extent.y
	var key:="frame:%0.5f:%0.5f:%0.5f:%0.5f:%0.5f:%0.5f"%[w,d,iw,id,h,bevel]
	if not meshes.has(key):meshes[key]=Instrument.rounded_frame(w,d,iw,id,h,bevel,minf(.011,minf(w,d)*.12))
	return _mesh(parent,meshes[key],_pos(p,y),_mat(col,rough,metal,texture))
func _bore(p:Vector2,cell_size:Vector2,r:float,top:float,depth:float,face:String,edge:String,well:String)->void:
	# Actual surface geometry has a tapered hole cut out and a lower bottom.
	# An identical three-material tile is instanced across the whole field.
	var w:=cell_size.x*extent.x;var d:=cell_size.y*extent.y
	var key:="bore:%0.5f:%0.5f:%0.5f:%0.5f:%s:%s:%s"%[w,d,r,depth,face,edge,well]
	if not meshes.has(key):
		meshes[key]=Instrument.bore_tile(w,d,r,depth,_mat(face,.69),_mat(edge,.40,.36),_mat(well,.88))
	_socket_instance(key,meshes[key],null,_pos(p,top))
func _colored_pin(p:Vector2,r:float,h:float,col:String,y:float)->MeshInstance3D:
	# The narrow stem sits in the real recess while the barrel and polished,
	# convex mushroom head stand proud of the deck. Not a flat color puck.
	var key:="turned_pin:%0.5f:%0.5f"%[r,h]
	if not meshes.has(key):
		meshes[key]=Craft.lathe([[0,0],[r*.25,0],[r*.32,h*.09],[r*.32,h*.36],[r*.39,h*.44],[r*.68,h*.49],[r*.94,h*.62],[r,h*.73],[r*.94,h*.84],[r*.73,h*.94],[r*.38,h],[0,h]],18)
	return _mesh(pieces,meshes[key],_pos(p,y),_mat(col,.42))
func _hardware_pin(parent:Node3D,p:Vector2,r:float,h:float,col:String,y:float,along_x:=false)->MeshInstance3D:
	var key:="hardware:%0.5f:%0.5f"%[r,h]
	if not meshes.has(key):meshes[key]=Craft.lathe([[0,0],[r*.84,0],[r,h*.12],[r,h*.88],[r*.84,h],[0,h]],14)
	var node:=_mesh(parent,meshes[key],_pos(p,y),_mat(col,.40,.55))
	if along_x:node.rotation.z=PI*.5
	return node
func _wood_trim(parent:Node3D,p:Vector2,sz:Vector2,y:float,h:float,col:String)->MeshInstance3D:
	return _plate(parent,p,sz,h,col,y,.002,"res://assets/intellectual/logic/wood.webp")
func _socket_instance(key:String,m:Mesh,material:Material,at:Vector3)->void:
	if not socket_batches.has(key):socket_batches[key]={"mesh":m,"material":material,"positions":[]}
	socket_batches[key].positions.append(at)
func _mount_socket_batches()->void:
	# These are permanent moulded or machined seats, not moving pieces:
	# one MultiMesh draw per identical radius/material, not 180 extra draw
	# calls. Interactive color pegs and feedback counters stay individual.
	for key in socket_batches:
		var spec:Dictionary=socket_batches[key]
		var id:="socket_batch:"+String(key)
		var instance:MultiMeshInstance3D=part_nodes.get(id)
		part_seen[id]=true
		if not is_instance_valid(instance):
			instance=MultiMeshInstance3D.new();instance.name="MachinedSocketBatch"
			pieces.add_child(instance);part_nodes[id]=instance;created_parts+=1
		else:reused_parts+=1
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=spec.mesh
		mm.instance_count=spec.positions.size()
		for i in spec.positions.size():mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,spec.positions[i]))
		instance.multimesh=mm;instance.material_override=spec.material;instance.show()
func _build_base()->void:
	var wood="res://assets/intellectual/logic/wood.webp"
	if game=="mastermind":
		# A substantial two-stage hardwood object, feet, lower chamfer, dark
		# inlaid seam, and an independently raised rounded frame. The central
		# perforated insert is 10 mm below the frame (never a top-face decal).
		for x in [.16,.84]:
			for z in [.12,.88]:
				_plate(base,Vector2(x,z),Vector2(.12,.075),.007,"#392821",0.,.004)
		_plate(base,Vector2(.5,.5),Vector2(.974,.974),.008,"#66402e",.006,.005,wood)
		_plate(base,Vector2(.5,.5),Vector2(.99,.99),.031,"#9a6745",.014,.008,wood)
		_plate(base,Vector2(.5,.5),Vector2(.988,.988),.003,"#4d3325",.045,.001)
		_frame(base,Vector2(.5,.5),Vector2(.988,.988),Vector2(.948,.95),.048,.019,.003,"#ac744d",.56,0.,wood)
		# Fine brass keyline in the upper rim, solid mesh with an open middle.
		_frame(base,Vector2(.5,.5),Vector2(.96,.962),Vector2(.948,.950),.066,.0016,.00055,"#b48951",.38,.52)
		board_height=.057
	elif game=="lights_out":
		# Cast industrial enclosure with independent upper and lower shells,
		# a visibly machined gasket line, raised fascia and four rubber feet.
		for x in [.13,.87]:
			for z in [.13,.87]:
				_plate(base,Vector2(x,z),Vector2(.14,.12),.009,"#22292b",0.,.004)
		_plate(base,Vector2(.5,.5),Vector2(.94,.95),.009,"#313a3d",.008,.004)
		var lower:=_plate(base,Vector2(.5,.5),Vector2(.99,.99),.033,"#414e52",.017,.011)
		lower.material_override=_mat("#414e52",.52,.25)
		_plate(base,Vector2(.5,.5),Vector2(.985,.985),.0035,"#141e23",.050,.001)
		var upper:=_plate(base,Vector2(.5,.5),Vector2(.976,.976),.0145,"#3b5f64",.0535,.0055)
		upper.material_override=_mat("#3b5f64",.52,.15)
		_frame(base,Vector2(.5,.5),Vector2(.966,.966),Vector2(.914,.914),.0678,.006,.0015,"#263c43",.48,.22)
		board_height=.068
		# Shoulder screws sit in bevelled seats, with real radial slot details.
		for x in [.042,.958]:
			for z in [.043,.957]:
				_peg(base,Vector2(x,z),.006,.0027,"#1f2a2d",board_height)
				_peg(base,Vector2(x,z),.0046,.0032,"#b9a27a",board_height+.0015,.72)
				_line(base,[[x-.006,z],[x+.006,z]],"#382e23",.0011,board_height+.0048)
		# Low-profile side panels with shadowed ventilation slots: visible
		# in an actual free-look angle, not painted black lines on the face.
		for x_sign in [-1.,1.]:
			var panel_pos:=Vector3(x_sign*extent.x*.492,.031,0.)
			var key:="vent_back"
			if not meshes.has(key):meshes[key]=Craft.tray(.125,.018,.0025,.002)
			var back:=_mesh(base,meshes[key],panel_pos,_mat("#1c282d",.75))
			var side_basis:=Basis(Vector3(0,0,x_sign),Vector3(x_sign,0,0),Vector3.UP)
			back.basis=side_basis
			for j in 5:
				var bar_key:="vent_slot"
				if not meshes.has(bar_key):meshes[bar_key]=Craft.tray(.0024,.014,.002,.0007)
				var rib:=_mesh(base,meshes[bar_key],Vector3(panel_pos.x+x_sign*.001,.031,-.043+j*.0215),_mat("#75817d",.49,.35))
				rib.basis=side_basis
	elif game=="sprouts" or game=="einstein":
		_plate(base,Vector2(.5,.5),Vector2(.985,.985),.012,"#e8d2ac",0.,.004,wood)
		_plate(base,Vector2(.5,.5),Vector2(.954,.937),.003,"#e2d6b3",.012,.003)
		board_height=.0153
	else:
		_plate(base,Vector2(.5,.5),Vector2(.99,.99),.02,"#665742",0.,.005,wood)
		_plate(base,Vector2(.5,.5),Vector2(.96,.95),.003,"#b8a685",.020,.003)
		board_height=.0233
		for x in [.034,.966]:
			for z in [.036,.964]:
				_peg(base,Vector2(x,z),.004,.003,"#b7a074",board_height,.75)
				_line(base,[[x-.005,z],[x+.005,z]],"#574b36",.00065,board_height+.0031)
func _begin_parts()->void:
	if is_instance_valid(ink_preview):ink_preview.queue_free()
	ink_preview=null
	targets.clear();part_seen.clear();part_counts.clear();socket_batches.clear();reconciling=true
	if is_instance_valid(mastermind_lid_tween) and mastermind_lid_tween.is_valid():mastermind_lid_tween.kill()
	for t in robot_tweens.values():
		if is_instance_valid(t) and t.is_valid():t.kill()
	robot_tweens.clear()
func _end_parts()->void:
	reconciling=false
	for key in part_nodes.keys():
		var node:Node3D=part_nodes[key]
		if not part_seen.has(key) and is_instance_valid(node):
			node.hide()
			# Sessions normally have a fixed-size board. When geometry is
			# replaced repeatedly, cap the dormant pool rather than retain
			# arbitrary histories of old papers and paths.
			if part_nodes.size()>1024:
				part_nodes.erase(key);node.queue_free()
func _light_material(lit:bool)->Material:
	var key:="light:diffuser:"+str(lit)
	if not materials.has(key):
		# A single tiny immutable texture per state simulates the translucent
		# amber plastic's natural centre/edge variation. Actual bevel/dome
		# normals supply room-light highlights; emission is deliberately low.
		var img:=Image.create(96,96,false,Image.FORMAT_RGBA8)
		var emission:=Image.create(96,96,false,Image.FORMAT_RGBA8)
		var edge:=Color("#b26724") if lit else Color("#17272d")
		var centre:=Color("#f4cf7a") if lit else Color("#40565d")
		for y in 96:
			for x in 96:
				var u:=Vector2((x+.5)/48.-1.,(y+.5)/48.-1.)
				var radial:=pow(pow(absf(u.x),4.)+pow(absf(u.y),4.),.25)
				var fade:=smoothstep(.0,.80,1.18-radial)
				var shading:=lerpf(.95,1.035,(1.-u.y)*.5)
				img.set_pixel(x,y,edge.lerp(centre,fade).lightened(maxf(0.,shading-1.)))
				emission.set_pixel(x,y,Color(lerpf(.28,1.,fade),lerpf(.15,.90,fade),lerpf(.03,.55,fade),1.))
		img.generate_mipmaps();emission.generate_mipmaps()
		var mat:=StandardMaterial3D.new()
		mat.albedo_texture=ImageTexture.create_from_image(img);mat.roughness=.29 if lit else .42
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		if lit:
			mat.emission_enabled=true;mat.emission=Color("#ffbd55");mat.emission_texture=ImageTexture.create_from_image(emission)
			mat.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY;mat.emission_energy_multiplier=.88
		materials[key]=mat
	return materials[key]
func _light_score(v:Dictionary)->String:return "ХОДЫ %03d   ·   ЛАМПЫ %02d"%[int(v.moves),v.lit.count(true)]
func _mm_value(v:Dictionary,row:int,col:int)->int:
	var hist:Array=v.history
	if row<hist.size():return int(hist[row].code[col])
	if row==hist.size() and col<v.draft.size():return int(v.draft[col])
	return -1
func _mm_indicator(v:Dictionary,row:int,j:int)->String:
	if row>=v.history.size():return ""
	if j<int(v.history[row].exact):return "#161a1c"
	if j<int(v.history[row].exact)+int(v.history[row].color):return "#f3e6cf"
	return ""
func _rr_pos(v:Dictionary,i:int)->Vector2:
	var n=int(v.n);var step=minf(extent.x*.91/n,extent.y*.85/n)
	return Vector2(.5+((i%n)-(n-1)*.5)*step/extent.x,.51+(floori(i/float(n))-(n-1)*.5)*step/extent.y)
func _rr_score(v:Dictionary)->String:return "РИКОШЕТ   •   "+str(v.moves)+" / "+str(v.optimal)
func _refresh_dynamic(old:Dictionary,v:Dictionary,animate:bool)->bool:
	if old.is_empty() or old.get("n")!=v.get("n"):return false
	match game:
		"lights_out":
			if light_caps.size()!=v.lit.size() or not is_instance_valid(light_counter):return false
			# Only switched indicators and the physical counter update.
			var changed=int(old.board)^int(v.board)
			for i in light_caps.size():
				if ((changed>>i)&1)!=0:light_caps[i].material_override=_light_material(bool(v.lit[i]))
			if light_counter.text!=_light_score(v):light_counter.text=_light_score(v)
			return true
		"mastermind":
			if old.colors!=v.colors or old.limit!=v.limit or mastermind_pegs.size()!=int(v.limit)*int(v.n):return false
			var n=int(v.n)
			for row in int(v.limit):
				for j in n:
					var i=row*n+j;var before=_mm_value(old,row,j);var now=_mm_value(v,row,j)
					if before!=now:
						var node:MeshInstance3D=mastermind_pegs[i]
						if now<0:node.hide()
						else:node.material_override=_mat(COLORS[now],.42);node.show()
					var was=_mm_indicator(old,row,j);var is_now=_mm_indicator(v,row,j)
					if was!=is_now:
						mastermind_feedback[i].visible=not is_now.is_empty()
						if not is_now.is_empty():mastermind_feedback[i].material_override=_mat(is_now,.42)
			mastermind_turn_mark.visible=v.status=="playing" and v.history.size()<int(v.limit)
			mastermind_turn_mark.position.z=_pos(Vector2(.047,.12+.68*(v.history.size()+.5)/float(v.limit))).z
			if old.secret!=v.secret:
				_sync_secret_lid(v.secret.is_empty(),animate)
				for j in n:
					var peg:MeshInstance3D=mastermind_secret[j]
					peg.visible=j<v.secret.size()
					if peg.visible:peg.material_override=_mat(COLORS[int(v.secret[j])],.42)
			return true
		"ricochet":
			if old.walls!=v.walls or old.target!=v.target or old.target_robot!=v.target_robot or robot_nodes.size()!=4:return false
			if robot_counter.text!=_rr_score(v):robot_counter.text=_rr_score(v)
			for j in 4:
				if int(old.robots[j])==int(v.robots[j]):continue
				var tween:Tween=robot_tweens.get(j)
				if is_instance_valid(tween) and tween.is_valid():tween.kill()
				robot_tweens.erase(j)
				var node:Node3D=robot_nodes[j];var label:Node3D=robot_labels[j]
				var p=_rr_pos(v,int(v.robots[j]))
				var dest=_pos(p,node.position.y);var text_dest=_pos(p,label.position.y)
				if animate and node.position.distance_to(dest)>.0005:
					var time=clampf(node.position.distance_to(dest)/1.8,.12,.43)
					tween=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
					tween.tween_property(node,"position",dest,time)
					tween.parallel().tween_property(label,"position",text_dest,time)
					robot_tweens[j]=tween
				else:node.position=dest;label.position=text_dest
			return true
		"sprouts":
			if not is_instance_valid(sprout_footer):return false
			_sprout_update(v);return true
		"einstein":
			if old.categories!=v.categories or ei_bg.size()!=int(v.n)*int(v.categories) or not is_instance_valid(ei_clue_header):return false
			_einstein_update(v);return true
	return false
func show_view(v:Dictionary,animate:=false,force:=false)->void:
	if not force and observation==v:return
	var old=observation
	observation=v.duplicate(true)
	if not _refresh_dynamic(old,observation,animate):
		_begin_parts()
		match game:
			"mastermind":_mastermind()
			"lights_out":_lights()
			"sprouts":_sprouts()
			"ricochet":_ricochet()
			"einstein":_einstein()
		_end_parts()
	commands_requested.emit(v.get("actions",[]).filter(func(a):return a.get("type","") in ["submit"]))
	if animate and not old.is_empty() and int(v.get("moves",0))!=int(old.get("moves",0)):_play_sound()
func _prepare_sound()->void:
	if cached_audio==null:
		var file="res://assets/audio/jobs/guard/card_slap_1.ogg"
		if game=="lights_out":file="res://assets/audio/jobs/guard/foley/button_1.ogg"
		elif game in ["mastermind","ricochet"]:file="res://assets/audio/jobs/guard/foley/drawer_contact.ogg"
		if ResourceLoader.exists(file):cached_audio=load(file)
func _play_sound()->void:
	if cached_audio!=null:
		if sound.stream!=cached_audio:sound.stream=cached_audio
		sound.volume_db=-15.;sound.play()
func _label(text:String,p:Vector2,scale:=.034,col:="#392f24")->Label3D:return _tag(pieces,text,p,minf(extent.y*scale,.024),col,board_height+.001)
func _sync_secret_lid(closed:bool,animate:bool)->void:
	if not is_instance_valid(mastermind_lid_pivot):return
	if is_instance_valid(mastermind_lid_tween) and mastermind_lid_tween.is_valid():mastermind_lid_tween.kill()
	var angle:=0. if closed else -deg_to_rad(84.)
	if animate and absf(mastermind_lid_pivot.rotation.x-angle)>.001:
		mastermind_lid_tween=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		mastermind_lid_tween.tween_property(mastermind_lid_pivot,"rotation:x",angle,.25)
	else:mastermind_lid_pivot.rotation.x=angle
func _secret_lid(n:int,r:float)->void:
	var p:=Vector2(.5,.829);var outer:=Vector2(.604,.058);var inner:=Vector2(.55,.043)
	_frame(pieces,p,outer,inner,board_height-.003,.022,.002,"#72503a",.49,0.,"res://assets/intellectual/logic/wood.webp")
	for j in n:
		var pos:=Vector2(.225+.55*(j+.5)/n,p.y)
		_bore(pos,Vector2(.55/n,inner.y),r*.63,board_height,.007,"#a78a65","#bc9255","#2b221b")
		var color=int(observation.secret[j]) if j<observation.secret.size() else 0
		var peg:=_colored_pin(pos,r*.63,.023,COLORS[color],board_height-.007)
		peg.visible=j<observation.secret.size();mastermind_secret.append(peg)
	var w:=outer.x*extent.x;var d:=outer.y*extent.y
	var pivot_id:="secret_pivot"
	mastermind_lid_pivot=part_nodes.get(pivot_id)
	part_seen[pivot_id]=true
	if not is_instance_valid(mastermind_lid_pivot):
		mastermind_lid_pivot=Node3D.new();mastermind_lid_pivot.name="SecretCompartmentHinge"
		pieces.add_child(mastermind_lid_pivot);part_nodes[pivot_id]=mastermind_lid_pivot;created_parts+=1
		mastermind_cover=MeshFactory.mesh_instance(mastermind_lid_pivot,Craft.tray(w,d,.008,.0026),Vector3(0,0,d*.5),_mat("#95613e",.50,0.,"res://assets/intellectual/logic/wood.webp"))
		mastermind_cover.name="SolidSecretLid"
		# Engraved inset on the lid and a small brass pull lug.
		var escutcheon:=MeshFactory.mesh_instance(mastermind_lid_pivot,Craft.tray(w*.50,d*.40,.0014,.001),Vector3(0,.008,d*.42),_mat("#344e51",.65))
		mastermind_cover_tag=Label3D.new();mastermind_cover_tag.name="SecretLidInk";mastermind_cover_tag.text="КОД"
		mastermind_cover_tag.font_size=64;mastermind_cover_tag.pixel_size=.013/64.;mastermind_cover_tag.outline_size=0;mastermind_cover_tag.shaded=true
		mastermind_cover_tag.modulate=Color("#edd5a3");mastermind_cover_tag.rotation_degrees.x=-90.
		mastermind_cover_tag.position=Vector3(0,.00948,d*.42);mastermind_cover_tag.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mastermind_lid_pivot.add_child(mastermind_cover_tag)
		for x in [-.014,.014]:
			MeshFactory.mesh_instance(mastermind_lid_pivot,Craft.tray(.009,.006,.004,.0015),Vector3(x,.008,d*.82),_mat("#b7955a",.40,.5))
		MeshFactory.mesh_instance(mastermind_lid_pivot,Craft.tray(.038,.005,.004,.002),Vector3(0,.012,d*.82),_mat("#d1a96b",.38,.48))
		for x in [-w*.36,w*.36]:
			MeshFactory.mesh_instance(mastermind_lid_pivot,Craft.tray(.023,.009,.002,.0008),Vector3(x,.008,.005),_mat("#b28c57",.44,.48))
	else:
		mastermind_cover=mastermind_lid_pivot.get_node("SolidSecretLid")
		mastermind_cover_tag=mastermind_lid_pivot.get_node("SecretLidInk")
	mastermind_lid_pivot.position=_pos(Vector2(p.x,p.y-outer.y*.5),board_height+.019)
	mastermind_lid_pivot.show()
	for x in [.5-outer.x*.36+.012/extent.x,.5+outer.x*.36+.012/extent.x]:
		var hinge:=_hardware_pin(pieces,Vector2(x,p.y-outer.y*.5),.0035,.024,"#bb955b",board_height+.0185,true)
		hinge.name="BrassHingeBarrel"
	_sync_secret_lid(observation.secret.is_empty(),false)
func _mastermind()->void:
	var n=int(observation.n);var limit=int(observation.limit);var k=int(observation.colors)
	mastermind_pegs.clear();mastermind_feedback.clear();mastermind_secret.clear()
	var top=.12;var step=.68/float(limit)
	var r:=minf(extent.x*.036,extent.y*step*.33)
	# Recessed instrument header, actual brass bezel around the exact factory
	# print. The row ledgers and perforated board are a separate drop-in insert.
	_frame(pieces,Vector2(.50,.061),Vector2(.908,.086),Vector2(.886,.071),board_height,.006,.001,"#b58c51",.39,.46)
	_brand_plate(Vector2(.50,.061),Vector2(.886,.071),"#294a50",board_height,.006)
	_surface_tag("MASTERMIND  %d × %d"%[n,k],Vector2(.34,.061),minf(extent.y*.035,.022),"#efdfbd",board_height+.006)
	_wood_trim(pieces,Vector2(.109,.46),Vector2(.112,.68),board_height-.009,.009,"#cba678")
	_wood_trim(pieces,Vector2(.7515,.46),Vector2(.013,.68),board_height-.008,.012,"#916040")
	_wood_trim(pieces,Vector2(.937,.46),Vector2(.018,.68),board_height-.008,.012,"#916040")
	mastermind_turn_mark=_plate(pieces,Vector2(.047,top+step*(observation.history.size()+.5)),Vector2(.014,step*.58),.004,"#bd753b",board_height,.0015)
	mastermind_turn_mark.visible=observation.status=="playing" and observation.history.size()<limit
	var dx:=.575/float(n);var cols:=ceili(n/2.0);var fx:=.17/float(cols)
	var pin_height:=minf(.033,extent.y*step*.83)
	var pin_r:=r*.88
	var feedback_r:=minf(r*.46,extent.y*step*.225)
	for row in limit:
		var y=top+step*(row+.5)
		_surface_tag(str(row+1),Vector2(.10,y),minf(.017,extent.y*.030),"#f2dfb5",board_height)
		for j in n:
			var pos=Vector2(.17+(j+.5)*dx,y)
			_bore(pos,Vector2(dx,step),r*.82,board_height,.009,"#c0a17a","#9c7a51","#32241b")
			var color=_mm_value(observation,row,j)
			var peg:=_colored_pin(pos,pin_r,pin_height,COLORS[maxi(color,0)],board_height-.009)
			peg.visible=color>=0;mastermind_pegs.append(peg)
		for j in cols*2:
			var pos=Vector2(.758+(j%cols+.5)*fx,top+row*step+(floori(j/float(cols))+.5)*step*.5)
			if j>=n:
				_plate(pieces,pos,Vector2(fx,step*.5),.002,"#e1c79a",board_height-.002,.0005)
				continue
			var c=_mm_indicator(observation,row,j)
			_bore(pos,Vector2(fx,step*.5),feedback_r*.80,board_height,.0045,"#e1c79a","#b59971","#8b6d46")
			var marker:=_colored_pin(pos,feedback_r*.84,.012,c if not c.is_empty() else "#161a1c",board_height-.0045)
			marker.visible=not c.is_empty()
			mastermind_feedback.append(marker)
		if row<limit-1:
			_line(pieces,[[.17,y+step*.5],[.745,y+step*.5]],"#846747",.00068,board_height+.00008)
			_line(pieces,[[.758,y+step*.5],[.928,y+step*.5]],"#b1976d",.0006,board_height+.00008)
	_secret_lid(n,r)
	# Separate turned-pin storage trough. It has a low machined rim and real
	# holes beneath the six/eight tall palette pins; exact original touch
	# centres survive all campaign and free-play variants.
	var spacing:=.59/float(maxi(1,k-1));var tray_w:float=k*spacing
	_frame(pieces,Vector2(.415,.915),Vector2(tray_w+.015,.108),Vector2(tray_w,.092),board_height-.004,.013,.0013,"#82573b",.54,0.,"res://assets/intellectual/logic/wood.webp")
	for j in k:
		var pos=Vector2(.12+.59*j/float(maxi(1,k-1)),.915)
		_bore(pos,Vector2(spacing,.092),r*.86,board_height,.008,"#b08d64","#bc955d","#36251b")
		_colored_pin(pos,r*.99,.032,COLORS[j],board_height-.008)
		_target(pos,Vector2(.075,.115),{"type":"peg","color":j})
	var back:=_plate(pieces,Vector2(.82,.91),Vector2(.081,.090),.012,"#3a4b4e",board_height,.003)
	_surface_tag("←",Vector2(.82,.91),.021,"#f3e2be",board_height+.012)
	_target(Vector2(.82,.91),Vector2(.09,.10),{"type":"back"},back)
	var confirm:=_plate(pieces,Vector2(.925,.91),Vector2(.086,.090),.012,"#86553b",board_height,.003)
	_surface_tag("OK",Vector2(.925,.91),.018,"#f3e2be",board_height+.012)
	_target(Vector2(.925,.91),Vector2(.10,.10),{"type":"submit"},confirm)
	_mount_socket_batches()
func _lights()->void:
	light_caps.clear()
	var n=int(observation.n)
	var step=minf(extent.x*.83/n,extent.y*.75/n)
	var sx=step/extent.x;var sy=step/extent.y
	_frame(pieces,Vector2(.50,.064),Vector2(.897,.084),Vector2(.873,.069),board_height,.007,.0011,"#b19b73",.38,.51)
	_brand_plate(Vector2(.50,.064),Vector2(.873,.069),"#263f47",board_height,.007)
	_surface_tag("LIGHTS OUT  %d × %d"%[n,n],Vector2(.33,.064),minf(extent.y*.042,.021),"#efdfbd",board_height+.007)
	# Independent raised control cluster. Each metallic bezel is actually
	# open in its middle; the lower dark gasket/seat remains visible around
	# a three-dimensional pressure lens, not a colored square sticker.
	var field:=Vector2(n*sx,n*sy)
	_frame(pieces,Vector2(.5,.48),field+Vector2(.025,.025),field,board_height,.005,.0015,"#1e3037",.46,.35)
	var outer:=Vector2(sx*.955,sy*.955);var hole:=Vector2(sx*.815,sy*.815)
	var bezel_key:="light_bezel:%0.5f"%step
	if not meshes.has(bezel_key):
		meshes[bezel_key]=Instrument.rounded_frame(outer.x*extent.x,outer.y*extent.y,hole.x*extent.x,hole.y*extent.y,.008,.0021,minf(.005,step*.09))
	var floor_key:="light_seat:%0.5f"%step
	if not meshes.has(floor_key):
		var plane:=PlaneMesh.new();plane.size=Vector2(hole.x*extent.x,hole.y*extent.y);meshes[floor_key]=plane
	var cap_key:="light_lens:%0.5f"%step
	if not meshes.has(cap_key):meshes[cap_key]=Instrument.diffuser(step*.757,step*.757,minf(.016,step*.28))
	for i in n*n:
		var pos=Vector2(.5+((i%n)-(n-1)*.5)*sx,.48+(floori(i/float(n))-(n-1)*.5)*sy)
		_socket_instance(bezel_key,meshes[bezel_key],_mat("#a6a69b",.32,.57),_pos(pos,board_height))
		_socket_instance(floor_key,meshes[floor_key],_mat("#152329",.88),_pos(pos,board_height+.00012))
		var lit=bool(observation.lit[i])
		var cap:=_mesh(pieces,meshes[cap_key],_pos(pos,board_height+.0035),_light_material(lit),"light_cap:"+str(i))
		cap.name="PressureLens%d"%i;light_caps.append(cap)
		_target(pos,Vector2(sx,sy),{"type":"press","cell":i},cap)
	_mount_socket_batches()
	# Separately machined counter escutcheon, printed indicator on it rather
	# than the player's screen, with restrained fastening studs.
	_frame(pieces,Vector2(.5,.927),Vector2(.778,.077),Vector2(.743,.061),board_height,.005,.001,"#918467",.41,.48)
	_plate(pieces,Vector2(.5,.927),Vector2(.742,.060),.005,"#263f47",board_height,.0014)
	light_counter=_surface_tag(_light_score(observation),Vector2(.5,.927),minf(extent.y*.031,.017),"#e8ddc1",board_height+.005)
func _sprout_update(v:Dictionary)->void:
	var caption="Ход "+str(v.get("moves",0))
	if sprout_footer.text!=caption:sprout_footer.text=caption
	for i in v.edges.size():
		var e:Dictionary=v.edges[i]
		if i>=sprout_edges.size():
			sprout_edges.append(_line(pieces,e.points,"#343c39",.0022,board_height+.001))
			sprout_edge_specs.append(e.points.duplicate(true))
		elif sprout_edge_specs[i]!=e.points:
			sprout_edges[i].mesh=_ink_mesh(e.points,.0022,board_height+.001)
			sprout_edge_specs[i]=e.points.duplicate(true)
		if not sprout_edges[i].visible:sprout_edges[i].show()
	for i in range(v.edges.size(),sprout_edges.size()):sprout_edges[i].hide()
	for i in v.spots.size():
		var p=Vector2(float(v.spots[i][0]),float(v.spots[i][1]))
		var life=str(3-int(v.degree[i]))
		if i>=sprout_nodes.size():
			sprout_nodes.append(_peg(pieces,p,.0042,.0025,"#26352e",board_height))
			sprout_labels.append(_label(life,p+Vector2(.015,-.020),.025,"#48634e"))
		else:
			var node:Node3D=sprout_nodes[i];var label:Label3D=sprout_labels[i]
			var loc=_pos(p,board_height);var label_loc=_pos(p+Vector2(.015,-.020),board_height+.001)
			if node.position!=loc:node.position=loc
			if label.position!=label_loc:label.position=label_loc
			if label.text!=life:label.text=life
			if not node.visible:node.show()
			if not label.visible:label.show()
	for i in range(v.spots.size(),sprout_nodes.size()):sprout_nodes[i].hide();sprout_labels[i].hide()
func _sprouts()->void:
	sprout_edges.clear();sprout_edge_specs.clear();sprout_nodes.clear();sprout_labels.clear()
	_label("РОСТКИ   •   НЕ ПЕРЕСЕКАЙ ЛИНИИ",Vector2(.5,.052),.028)
	_line(pieces,[[.085,.11],[.085,.91]],"#b97c75",.00065,board_height+.0008)
	sprout_footer=_label("",Vector2(.11,.955),.024,"#53624c")
	for i in 12:_line(pieces,[[.045,.09+i*.07],[.955,.09+i*.07]],"#b8b8a0",.00048,board_height+.0001)
	_sprout_update(observation)
func _ricochet()->void:
	robot_nodes.clear();robot_labels.clear()
	var n=int(observation.n);var step=minf(extent.x*.91/n,extent.y*.85/n)
	var sx=step/extent.x;var sy=step/extent.y
	robot_counter=_label(_rr_score(observation),Vector2(.5,.045),.032)
	for i in n*n:
		var p=Vector2(.5+((i%n)-(n-1)*.5)*sx,.51+(floori(i/float(n))-(n-1)*.5)*sy)
		_plate(pieces,p,Vector2(sx*.985,sy*.985),.0025,"#d4ba91" if (i%n+floori(i/float(n)))%2==0 else "#bc9a73",board_height,.0008)
		if i==int(observation.target):
			_peg(pieces,p,step*.31,.003,COLORS[int(observation.target_robot)],board_height+.0025)
			_peg(pieces,p,step*.18,.002,"#eee2bb",board_height+.0055)
		var w=int(observation.walls[i])
		for d in 4:
			if ((w>>d)&1)==0:continue
			if d==0 and i>=n:continue
			if d==3 and i%n>0:continue
			var q=p+Vector2([0.,sx*.5,0.,-sx*.5][d],[-sy*.5,0.,sy*.5,0.][d])
			_plate(pieces,q,Vector2(sx if d%2==0 else sx*.09,sy*.09 if d%2==0 else sy),.016,"#554736",board_height+.003,.0016)
		_target(p,Vector2(sx,sy),{"type":"robot_cell","cell":i})
	for j in 4:
		var p=_rr_pos(observation,int(observation.robots[j]))
		var key="robot:%f:%d"%[step,j]
		if not meshes.has(key):meshes[key]=Models.robot(step,COLORS[j])
		var robot=_mesh(pieces,meshes[key],_pos(p,board_height+.003),null,"robot:"+str(j));robot.set_meta("robot",j);robot_nodes.append(robot)
		robot_labels.append(_tag(pieces,str(j+1),p,minf(step*.21,.014),"#372d24",board_height+.003+step*.46+.001,"robot_label:"+str(j)))
func _icon_mesh(category:int)->Mesh:
	var key="ei_icon:"+str(category)
	if not meshes.has(key):meshes[key]=Models.icon(category)
	return meshes[key]
func _ei_clue_text(v:Dictionary,i:int)->String:
	var source=String(v.clues[i].text);var line="";var lines=""
	for word in source.split(" "):
		if line.length()+word.length()>17:lines+=line+"\n";line=""
		line+=(" " if not line.is_empty() else "")+word
	return str(i+1)+". "+lines+line
func _einstein_update(v:Dictionary)->void:
	var n=int(v.n);var k=int(v.categories)
	for c in k:
		for h in n:
			var index=c*n+h;var active=selected_cell==Vector2i(c,h)
			var bg:MeshInstance3D=ei_bg[index];var tile:MeshInstance3D=ei_tiles[index];var label:Label3D=ei_labels[index]
			var mat=_mat("#ccb36f" if active else "#e2d5b3",.78)
			if bg.material_override!=mat:bg.material_override=mat
			var value=int(v.grid[c][h])
			var text="";var modulate:Color;var meters:float;var y:float
			if value>=0:
				if not tile.visible:tile.show()
				ei_icons[index].show();ei_tabs[index].show()
				mat=_mat(COLORS[value],.78)
				if ei_tabs[index].material_override!=mat:ei_tabs[index].material_override=mat
				text=String(v.values[c][value]);meters=.013
				modulate=Color("#3d2e23");y=board_height+.006
			else:
				if tile.visible:tile.hide()
				ei_icons[index].hide();ei_tabs[index].hide()
				for a in n:
					if ((int(v.notes[c][h])>>a)&1)!=0:text+=str(a+1)+" "
				text=text.strip_edges();meters=.014
				modulate=Color("#52432b");y=board_height+.0025
			if label.text!=text:label.text=text
			if label.modulate!=modulate:label.modulate=modulate
			if label.pixel_size!=meters/64.:label.pixel_size=meters/64.
			if label.position.y!=y:label.position.y=y
			var z:float=ei_label_centers[index]+(.58/k*.25*extent.y if value>=0 else 0.)
			if label.position.z!=z:label.position.z=z
	var category=selected_cell.x if selected_cell.x>=0 else 0
	for i in n:
		var text=String(v.values[category][i])
		if ei_palette[i].text!=text:ei_palette[i].text=text
		var model=_icon_mesh(category)
		if ei_palette_icons[i].mesh!=model:ei_palette_icons[i].mesh=model
	var clues:Array=v.clues;var per=3
	clue_page=clampi(clue_page,0,maxi(0,ceili(clues.size()/float(per))-1))
	var header="УЛИКИ  "+str(clue_page+1)+"/"+str(ceili(clues.size()/float(per)))
	if ei_clue_header.text!=header:ei_clue_header.text=header
	for j in per:
		var i=clue_page*per+j;var label:Label3D=ei_clue_labels[j]
		label.visible=i<clues.size()
		if label.visible:
			var text=_ei_clue_text(v,i)
			if label.text!=text:label.text=text
func _einstein()->void:
	ei_bg.clear();ei_tiles.clear();ei_labels.clear();ei_palette.clear();ei_clue_labels.clear();ei_icons.clear();ei_tabs.clear();ei_palette_icons.clear();ei_label_centers.clear()
	var n=int(observation.n);var k=int(observation.categories)
	var left=.06;var width=.60;var top=.16;var dx=width/(n+1);var dy=.58/k
	_label("ЗАГАДКА ЭЙНШТЕЙНА",Vector2(.34,.055),.043)
	for h in n:_label(str(h+1),Vector2(left+dx*(h+1.5),top-.052),.030)
	for c in k:
		_label(String(observation.category_titles[c]),Vector2(left+dx*.5,top+dy*(c+.5)),.025)
		for h in n:
			var p=Vector2(left+dx*(h+1.5),top+dy*(c+.5))
			ei_bg.append(_plate(pieces,p,Vector2(dx*.95,dy*.92),.0014,"#e2d5b3",board_height))
			ei_tiles.append(_plate(pieces,p,Vector2(dx*.87,dy*.77),.004,"#f0e2c3",board_height+.0015,.002))
			var icon=_mesh(pieces,_icon_mesh(c),_pos(p+Vector2(0,-dy*.16),board_height+.0057),null,"ei_icon:%d:%d"%[c,h])
			icon.scale=Vector3.ONE*minf(dx*extent.x,dy*extent.y)*.45;ei_icons.append(icon)
			ei_tabs.append(_plate(pieces,p+Vector2(-dx*.36,0),Vector2(dx*.08,dy*.62),.0009,COLORS[0],board_height+.0056,.0004))
			ei_labels.append(_tag(pieces,"",p,.014,"#52432b",board_height+.0025))
			ei_label_centers.append(ei_labels[-1].position.z)
			_target(p,Vector2(dx,dy),{"type":"select","category":c,"house":h})
	for i in n:
		var p=Vector2(left+width*(i+.5)/n,.83)
		_plate(pieces,p,Vector2(width*.88/n,.08),.004,"#f0e2c3",board_height,.002)
		_plate(pieces,p+Vector2(-width*.36/n,0),Vector2(width*.07/n,.068),.0009,COLORS[i],board_height+.004,.0004)
		var icon=_mesh(pieces,_icon_mesh(0),_pos(p+Vector2(0,-.018),board_height+.0045),null,"ei_palette_icon:"+str(i))
		icon.scale=Vector3.ONE*minf(width*.88/n*extent.x,.08*extent.y)*.47;ei_palette_icons.append(icon)
		ei_palette.append(_tag(pieces,"",p+Vector2(0,.019),.013,"#3d2e23",board_height+.0045))
		_target(p,Vector2(width/n,.10),{"type":"value","value":i})
	_button(Vector2(.17,.94),Vector2(.22,.075),"СТЕРЕТЬ",{"type":"erase"})
	_button(Vector2(.47,.94),Vector2(.31,.075),"ПРОВЕРИТЬ",{"type":"submit"})
	_plate(pieces,Vector2(.817,.48),Vector2(.325,.88),.003,"#f3e8cd",board_height,.002)
	ei_clue_header=_tag(pieces,"",Vector2(.817,.097),.014,"#4c3a29",board_height+.0035)
	for j in 3:ei_clue_labels.append(_tag(pieces,"",Vector2(.817,.21+j*.22),.015,"#342c20",board_height+.0035))
	_button(Vector2(.74,.91),Vector2(.11,.075),"←",{"type":"clue","delta":-1})
	_button(Vector2(.895,.91),Vector2(.11,.075),"→",{"type":"clue","delta":1})
	_einstein_update(observation)
func _point(px:Vector2)->Vector2:
	if not is_instance_valid(camera):return Vector2(-1,-1)
	var v=Picking.plane_point(camera,px,global_transform,board_height)
	return Vector2(v.x/extent.x+.5,v.z/extent.y+.5) if v!=null else Vector2(-1,-1)
func _in(p:Vector2)->bool:return Rect2(0,0,1,1).has_point(p)
func _closest(p:Vector2)->int:
	var i=-1;var dist=.044
	for j in observation.get("spots",[]).size():
		var q=observation.spots[j];var d=p.distance_to(Vector2(q[0],q[1]))
		if d<dist:i=j;dist=d
	return i
func set_focus(value:bool)->void:
	if not value:
		pressed=false;points=[];selected=-1
		if is_instance_valid(ink_preview):ink_preview.queue_free();ink_preview=null
		if is_instance_valid(held_cap_tween) and held_cap_tween.is_valid():held_cap_tween.kill()
		if is_instance_valid(held_cap):held_cap.position.y=held_cap_y
		held_cap=null
	elif not observation.is_empty():
		commands_requested.emit(observation.get("actions",[]).filter(func(a):return a.get("type","") in ["submit"]))
func pointer_press(px:Vector2)->bool:
	var p=_point(px)
	if not _in(p) or observation.get("status","")!="playing" or int(observation.get("turn",0))!=0:return false
	pressed=true;press_at=p;last_at=p;points=[]
	if game=="ricochet":selected=-1
	if game=="lights_out":
		for item in targets:
			if item.rect.has_point(p) and is_instance_valid(item.part):
				held_cap=item.part;held_cap_y=held_cap.position.y
				if is_instance_valid(held_cap_tween) and held_cap_tween.is_valid():held_cap_tween.kill()
				held_cap_tween=create_tween();held_cap_tween.tween_property(held_cap,"position:y",held_cap_y-.003,.055)
				break
	if game=="sprouts":
		selected=_closest(p)
		if selected>=0:points.append(observation.spots[selected].duplicate())
	return true
func pointer_drag(px:Vector2,_delta:Vector2)->bool:
	if not pressed:return false
	var p=_point(px)
	if not _in(p):return true
	last_at=p
	if game=="sprouts" and selected>=0 and points.size()<270:
		var q=points.back()
		if p.distance_to(Vector2(q[0],q[1]))>.012:
			points.append([p.x,p.y])
			if is_instance_valid(ink_preview):ink_preview.queue_free()
			var curve=[]
			for x in points:curve.append(_pos(Vector2(x[0],x[1])))
			ink_preview=_mesh(pieces,Craft.ink(curve,.0022,board_height+.002),Vector3.ZERO,_mat("#596a58"))
	return true
func pointer_release(px:Vector2,duration_ms:int)->bool:
	if not pressed:return false
	pressed=false
	if is_instance_valid(held_cap):
		if is_instance_valid(held_cap_tween) and held_cap_tween.is_valid():held_cap_tween.kill()
		held_cap_tween=create_tween();held_cap_tween.tween_property(held_cap,"position:y",held_cap_y,.06)
		held_cap=null
	var p=_point(px)
	if game=="sprouts" and is_instance_valid(ink_preview):ink_preview.queue_free();ink_preview=null
	if not _in(p):points=[];selected=-1;return true
	if game=="sprouts":
		var finish=_closest(p)
		if selected>=0 and finish>=0:
			points.append(observation.spots[finish].duplicate())
			if points.size()>=2:action_requested.emit({"type":"curve","a":selected,"b":finish,"points":points.duplicate(true)})
		selected=-1;points=[]
		return true
	if game=="ricochet":
		var delta=(p-press_at)*extent
		for t in targets:
			if not t.rect.has_point(press_at):continue
			var robot=observation.robots.find(int(t.action.cell))
			if robot>=0:selected=robot
		if selected>=0 and delta.length()>.015:
			var dir=1 if delta.x>0 else 3
			if absf(delta.y)>absf(delta.x):dir=2 if delta.y>0 else 0
			action_requested.emit({"type":"slide","robot":selected,"direction":dir})
		return true
	for t in targets:
		if not t.rect.has_point(p):continue
		var a:Dictionary=t.action.duplicate(true)
		if game=="einstein":
			match a.type:
				"select":selected_cell=Vector2i(a.category,a.house);show_view(observation,false,true);return true
				"clue":clue_page+=int(a.delta);show_view(observation,false,true);return true
				"value":
					if selected_cell.x<0:return true
					a={"type":"note" if duration_ms>=400 else "assign","category":selected_cell.x,"house":selected_cell.y,"value":a.value}
				"erase":
					if selected_cell.x<0:return true
					a={"type":"assign","category":selected_cell.x,"house":selected_cell.y,"value":-1}
		_play_sound();action_requested.emit(a);break
	return true

