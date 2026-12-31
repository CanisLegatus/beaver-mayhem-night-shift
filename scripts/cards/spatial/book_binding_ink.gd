extends Control
## One atlas per owned volume, drawn once. Lettering occupies UVs of the actual
## leather mesh surface; there are no Label3D nodes, billboard or raised title planes.
const Brand=preload("res://scripts/nightshift/evocorp_print.gd")
const W=1024
const H=1024
const FRONT=Rect2(4,4,504,752)
const BACK=Rect2(516,4,504,752)
const SPINE=Rect2(4,772,1016,226)
var title:String=""
var leather:=Color("#633c32")
var foil:=Color("#e0bc79")
var cover:Texture2D
var imprint:String="BEAVER MAYHEM"
func _lines(s:String,px:int,width:int)->Array:
	var out=[];var line=""
	var font=ThemeDB.fallback_font
	for word in s.split(" ",false):
		var next=line+" "+word if not line.is_empty() else word
		if font.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width and not line.is_empty():
			out.append(line);line=word
		else:line=next
	if not line.is_empty():out.append(line)
	return out
func _centered(box:Rect2,s:String,px:int,y:float):
	var f=ThemeDB.fallback_font
	for line in _lines(s,px,int(box.size.x*.85)):
		while f.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>box.size.x*.90 and px>16:px-=1
		var width=f.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		draw_string(f,Vector2(box.position.x+(box.size.x-width)*.5,y),line,HORIZONTAL_ALIGNMENT_LEFT,-1,px,foil)
		y+=px*1.22
const GRAIN:Texture2D=preload("res://assets/nightshift/art/materials/leather_color.png")
func _draw():
	draw_rect(Rect2(0,0,W,H),leather)
	for box in [FRONT,BACK,SPINE]:
		draw_rect(box,leather)
		# Painterly grain baked into this volume's one-shot printed UV atlas.
		draw_texture_rect(GRAIN,box,false,Color(1.,.96,.89,.24))
		for sx in [0,1]:
			for sy in [0,1]:
				var signx=1. if sx==0 else -1.;var signy=1. if sy==0 else -1.
				var at=box.position+Vector2(15 if sx==0 else box.size.x-15,15 if sy==0 else box.size.y-15)
				draw_polyline(PackedVector2Array([at+Vector2(0,20*signy),at,at+Vector2(signx*20,0)]),foil.darkened(.16),2,true)
		draw_rect(box.grow(-8),foil.darkened(.25),false,2.)
		for j in 17:
			var y=box.position.y+13+j*maxf(2.,box.size.y/20.)
			draw_line(Vector2(box.position.x+9,y),Vector2(box.end.x-9,y),Color(.15,.10,.08,.026))
	if cover!=null:
		draw_texture_rect(cover,FRONT,false)
		# Print into the cover's own UVs. Grain and engraving lines remain underneath
		# all legible glyphs, unlike the old opaque raised-looking name plaque.
		draw_texture_rect(GRAIN,FRONT,false,Color(1.,.96,.89,.075))
		var margin:=Rect2(FRONT.position+Vector2(22,22),FRONT.size-Vector2(44,44))
		draw_rect(margin,foil.darkened(.28),false,2.)
		for sx in [0,1]:
			for sy in [0,1]:
				var signx:=1. if sx==0 else -1.;var signy:=1. if sy==0 else -1.
				var at:=margin.position+Vector2(9 if sx==0 else margin.size.x-9,9 if sy==0 else margin.size.y-9)
				draw_polyline(PackedVector2Array([at+Vector2(0,57*signy),at+Vector2(0,14*signy),at+Vector2(14*signx,0),at+Vector2(57*signx,0)]),foil,2.2,true)
				draw_circle(at+Vector2(18*signx,18*signy),4.,foil.darkened(.08))
		# SVG artwork contains a few unsupported font elements on mobile. Stamp
		# the actual Cyrillic title in a flat letterpress cartouche with restrained
		# engraved fillets rather than adding geometry or raised text.
		var cartouche:=Rect2(FRONT.position+Vector2(32,FRONT.size.y*.745),Vector2(FRONT.size.x-64,FRONT.size.y*.21))
		draw_rect(cartouche,Color(.08,.14,.15,.80))
		draw_rect(cartouche,foil.darkened(.30),false,1.8)
		var inset:=cartouche.grow(-6);draw_rect(inset,foil.darkened(.43),false,1.)
		var px:=39
		while _lines(title,px,int(cartouche.size.x*.85)).size()>2 and px>24:px-=1
		_centered(cartouche,title,px,cartouche.position.y+18+px)
		var f:=ThemeDB.fallback_font
		var imprint_text:="БИБЛИОТЕКА • NIGHT SHIFT"
		var tw:=f.get_string_size(imprint_text,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
		draw_string(f,Vector2(cartouche.get_center().x-tw*.5,cartouche.end.y-14),imprint_text,HORIZONTAL_ALIGNMENT_LEFT,-1,15,foil.darkened(.10))
	else:
		_centered(FRONT,title,48,FRONT.position.y+100)
		_centered(FRONT,imprint,21,FRONT.end.y-65)
	_centered(BACK,title,34,BACK.position.y+BACK.size.y*.32)
	_centered(BACK,"BEAVER MAYHEM",24,BACK.end.y-72)
	# Restrained publisher ink in the bottom outside corner of the back cover.
	Brand.draw_stamp(self,BACK.end-Vector2(86,75),54.,true,.8)
	if cover==null:Brand.draw_stamp(self,FRONT.end-Vector2(86,75),54.,true,.8)
	else:Brand.draw_stamp(self,FRONT.position+Vector2(396,78),54.,true,.82)
	_centered(SPINE,title,55,SPINE.position.y+100)
static func strip_labels(node:Node):
	for child in node.get_children():
		if child is Label3D:node.remove_child(child);child.free()
		else:strip_labels(child)
## mode fy/fz/ry/rz: front/back in the appropriate model plane.
## sx is old cover's rectangular spine, cy cylindrical spine's negative-X arc.
static func ink_mesh(target:MeshInstance3D,atlas:Texture2D,mode:String)->void:
	var old=target.mesh
	if old==null:return
	var result=ArrayMesh.new()
	var aabb=old.get_aabb()
	for surface in old.get_surface_count():
		var a=old.surface_get_arrays(surface)
		var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
		var uv=PackedVector2Array();uv.resize(verts.size())
		for j in verts.size():
			var v=(verts[j]-aabb.position)/Vector3(maxf(.00001,aabb.size.x),maxf(.00001,aabb.size.y),maxf(.00001,aabb.size.z))
			var n=normals[j] if j<normals.size() else Vector3.ZERO
			var rect=Rect2(2,1010,2,2);var local=Vector2(.5,.5)
			match mode:
				"paper_front":
					if v.y>.999:rect=Rect2(0,0,W,H);local=Vector2(v.x,v.z)
				"paper_back":
					if v.y<.001:rect=Rect2(0,0,W,H);local=Vector2(1.-v.x,v.z)
				"fy":
					if v.y>.999:rect=FRONT;local=Vector2(v.x,v.z)
				"ry":
					if v.y<.001:rect=BACK;local=Vector2(1.-v.x,v.z)
				"fz":
					if n.z>.55:rect=FRONT;local=Vector2(v.x,1.-v.y)
				"rz":
					if n.z<-.55:rect=BACK;local=Vector2(1.-v.x,1.-v.y)
				"sx":
					if n.x<-.55:rect=SPINE;local=Vector2(v.y,v.z)
				"cy":
					# Keep UV continuous around the cylindrical spine; the lettering
					# is on the outer left arc and blank leather on its inner arc.
					var angle=atan2(n.z,-n.x)
					if absf(n.y)<.55:
						rect=SPINE;local=Vector2(v.y,angle/TAU+.5)
			uv[j]=(rect.position+local*rect.size)/Vector2(W,H)
		a[Mesh.ARRAY_TEX_UV]=uv
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	target.mesh=result
	var mat=StandardMaterial3D.new();mat.albedo_texture=atlas;mat.roughness=.84
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	target.material_override=mat

