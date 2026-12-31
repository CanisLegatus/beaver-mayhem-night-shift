extends Node3D
## A folded real sheet-stack on the furniture, with its own immutable
## first-page print generated from the SAME newsroom layout as Book3D.
## No floating text or card/menu stand-in.
const Brand=preload("res://scripts/nightshift/evocorp_print.gd")
const Layout=preload("res://scripts/nightshift/newspaper_page_layout.gd")
const HAND_FONT=preload("res://assets/ui/fonts/Caveat-Bold.ttf")
const WIDTH:=.294
const LENGTH:=.405
const TOP_Y:=.010
const PRINT_W:=960
const PRINT_H:=1024
var issue:Dictionary={}
var print_viewport:SubViewport
var canvas:Control
var front_data:Dictionary={}
var _built:=false

func setup(value:Dictionary)->void:
 issue=value.duplicate(true)
 if not _built:
  _built=true
  _build()
 if issue.get("pages",[]).is_empty():return
 var first:Dictionary=issue.pages[0]
 var record={"title":str(first.get("headline","")),"chapter":"legacy","page":0,"content":first}
 if bool(issue.get("style",{}).get("notebook",false)):
  front_data={}
 else:
  var pages:Array=Layout.paginate(record,36,PRINT_W,PRINT_H,38,930)
  front_data=pages.front() if not pages.is_empty() else {}
 canvas.queue_redraw()
 print_viewport.render_target_update_mode=SubViewport.UPDATE_ONCE

func _paper_material(color:Color)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.albedo_color=color
 m.roughness=.94
 m.cull_mode=BaseMaterial3D.CULL_DISABLED
 return m

func _build()->void:
 print_viewport=SubViewport.new()
 print_viewport.name="PrintedNewspaperFront"
 print_viewport.size=Vector2i(PRINT_W/2,PRINT_H/2)
 print_viewport.size_2d_override=Vector2i(PRINT_W,PRINT_H)
 print_viewport.size_2d_override_stretch=true
 print_viewport.disable_3d=true
 print_viewport.gui_disable_input=true
 print_viewport.transparent_bg=false
 print_viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
 add_child(print_viewport)
 canvas=Control.new()
 canvas.mouse_filter=Control.MOUSE_FILTER_IGNORE
 canvas.size=Vector2(PRINT_W,PRINT_H)
 print_viewport.add_child(canvas)
 canvas.draw.connect(_draw_front)
 # Four offset paper leaves form one folded newspaper; the curved page
 # creases and fore-edge remain physical geometry in the apartment.
 var notebook:=bool(issue.get("style",{}).get("notebook",false))
 var edge_colors=[Color("#435147"),Color("#d7cdb5"),Color("#e7e0ca"),Color("#d4cbb4")] if notebook else [Color("#b9af91"),Color("#e2dbc4"),Color("#c8bfa5"),Color("#e0d7bc")]
 for i in 4:
  var offset=Vector2((float(i)-1.5)*.0015,float(i%2)*.002)
  _sheet(.0015*float(i),offset,_paper_material(edge_colors[i]),false)
 var ink:=_paper_material(Color.WHITE)
 ink.albedo_texture=print_viewport.get_texture()
 ink.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
 _sheet(TOP_Y,Vector2.ZERO,ink,true)
 # A subtle fold crease across the lower third gives the folded sheet a
 # tangible silhouette; no hard leather spine, rigid cover or cardboard.
 _edge_lip(-LENGTH*.5+.002)
 _edge_lip(LENGTH*.5-.002)

func _height(u:float,v:float,top:bool)->float:
 var ridge:=.0026*exp(-pow((v-.52)*13.,2.))
 var wrinkle:=.00075*sin(u*TAU*1.6+v*1.8)+.00075*cos(v*TAU*1.2+u*.8)
 var curl:=.005*pow(absf(u-.5)*2.,5.)*pow(absf(v-.5)*2.,4.)
 return (ridge+wrinkle+curl)*(1. if top else .45)

func _sheet(y:float,offset:Vector2,mat:Material,top:bool)->void:
 var st:=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var nx:=16
 var nz:=24
 for i in nx:
  for j in nz:
   for c:Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
    var u:float=(float(i)+c.x)/nx
    var v:float=(float(j)+c.y)/nz
    st.set_uv(Vector2(u,v))
    st.add_vertex(Vector3((u-.5)*WIDTH+offset.x,y+_height(u,v,top),(v-.5)*LENGTH+offset.y))
 st.generate_normals()
 var mesh:=MeshInstance3D.new()
 mesh.name="PrintedFrontLeaf" if top else "FoldedLeaf"
 mesh.mesh=st.commit()
 mesh.material_override=mat
 add_child(mesh)

func _edge_lip(z:float)->void:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in 16:
  var u0:=float(i)/16.
  var u1:=float(i+1)/16.
  var v:=0. if z<0. else 1.
  var a:=Vector3((u0-.5)*WIDTH,.001+_height(u0,v,false),z)
  var b:=Vector3((u1-.5)*WIDTH,.001+_height(u1,v,false),z)
  var c:=Vector3((u1-.5)*WIDTH,TOP_Y+_height(u1,v,true),z)
  var d:=Vector3((u0-.5)*WIDTH,TOP_Y+_height(u0,v,true),z)
  for point:Vector3 in [a,b,c,a,c,d]:
   st.set_uv(Vector2.ZERO);st.add_vertex(point)
 st.generate_normals()
 var edge:=MeshInstance3D.new();edge.mesh=st.commit()
 edge.material_override=_paper_material(Color("#b6ac8f"));add_child(edge)

func _draw_front()->void:
 if bool(issue.get("style",{}).get("notebook",false)):
  canvas.draw_rect(Rect2(0,0,PRINT_W,PRINT_H),Color("#46574b"))
  canvas.draw_rect(Rect2(80,115,PRINT_W-160,PRINT_H-230),Color("#c5b89a"),false,5.)
  canvas.draw_rect(Rect2(128,260,PRINT_W-256,280),Color("#ded1b1"))
  canvas.draw_rect(Rect2(137,269,PRINT_W-274,262),Color("#978568"),false,2.)
  var hand:Font=HAND_FONT
  var ink:=Color("#263b54")
  canvas.draw_string(hand,Vector2(182,350),"БЛОКНОТ",HORIZONTAL_ALIGNMENT_LEFT,-1,62,ink)
  canvas.draw_string(hand,Vector2(182,435),"ПЕРЕСМЕНКИ",HORIZONTAL_ALIGNMENT_LEFT,-1,53,ink)
  canvas.draw_string(hand,Vector2(182,500),"КПП • Палыч",HORIZONTAL_ALIGNMENT_LEFT,-1,34,ink)
  Brand.draw_stamp(canvas,Vector2(690,807),108.,true)
  return
 canvas.draw_rect(Rect2(0,0,PRINT_W,PRINT_H),Color("#e9e1c9"))
 canvas.draw_rect(Rect2(16,16,PRINT_W-32,PRINT_H-32),Color("#aca087"),false,1.8)
 var f:Font=preload("res://assets/ui/front_menu/menu-text.ttf")
 canvas.draw_string(f,Vector2(38,58),"РАЙОН • ЕЖЕДНЕВНАЯ ГАЗЕТА",HORIZONTAL_ALIGNMENT_LEFT,-1,22,Color("#5e5645"))
 if not front_data.is_empty():Layout.draw_page(canvas,front_data,36,PRINT_W,PRINT_H,38,930)
 canvas.draw_line(Vector2(38,958),Vector2(PRINT_W-38,958),Color("#9a907a"),1.5)
 canvas.draw_string(f,Vector2(38,988),str(issue.get("issue","")),HORIZONTAL_ALIGNMENT_LEFT,-1,22,Color("#665c4d"))
 Brand.draw_stamp(canvas,Vector2(PRINT_W-228,965),72.,false,1.,true)

func ray_hit(camera:Camera3D,screen:Vector2)->bool:
 if not is_instance_valid(camera) or not is_visible_in_tree():return false
 var inverse:=global_transform.affine_inverse()
 var origin:=inverse*camera.project_ray_origin(screen)
 var ray:=inverse.basis*camera.project_ray_normal(screen)
 if ray.y>=-.025:return false
 var t:float=(TOP_Y-origin.y)/ray.y
 if t<0. or t>2.:return false
 var hit:=origin+ray*t
 return absf(hit.x)<WIDTH*.5+.025 and absf(hit.z)<LENGTH*.5+.025
