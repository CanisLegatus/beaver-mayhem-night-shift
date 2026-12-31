extends Node3D
## Authored modular bedroom set. True 3D shell, bevelled joinery, woven forms,
## batched static surfaces and separate collision proxies/interactive door.
const BASE="res://assets/nightshift/art/materials/"
const LAYER=1<<25
const ApartmentTime=preload("res://scripts/nightshift/apartment_time.gd")
const Entry=preload("res://scripts/nightshift/apartment_entry.gd")
const DOOR_CENTER=Entry.DOOR_CENTER
const EXIT_OPEN_ANGLE:=-.29670597 # 17 degrees, a glimpse of the staircase only
var entry_lights:Array[OmniLight3D]=[]
var landing_materials:Array[Material]=[]
var interior_doors:Dictionary={}
var switches:Dictionary={}
var light_states={"bedroom":true,"entry":true,"kitchen":true}
var current_phase:="evening"
var current_hour:=18.0
var current_palette:Array=[]
var kitchen:Script
var door_stream=preload("res://assets/audio/jobs/guard/foley/front_open.ogg")
var close_stream=preload("res://assets/audio/jobs/guard/foley/front_close_move.ogg")
var latch_stream=preload("res://assets/audio/jobs/guard/foley/front_latch.ogg")
var switch_on=preload("res://assets/audio/jobs/guard/foley/button_1.ogg")
var switch_off=preload("res://assets/audio/jobs/guard/foley/button_2.ogg")
var door_pivot:Node3D
var minute_hand:Node3D
var hour_hand:Node3D
var second_hand:Node3D
var window_light:OmniLight3D
var sun:DirectionalLight3D
var environment:Environment
var sky:ProceduralSkyMaterial
var lamp:OmniLight3D
var desk_lamp:SpotLight3D
var printed_atlas:SubViewport
var print_material:StandardMaterial3D
const BOOK_TITLES=["ШАХМАТЫ","ПАСЬЯНСЫ","ПРЕФЕРАНС","ТЕХНИКА","СТРАТЕГИЯ","РАССКАЗЫ","ФИЗИКА","ЗАДАЧНИК"]
var street_lights:Array[OmniLight3D]=[]
var mats={}
var batches={}
var mesh_cache={}
var rng=RandomNumberGenerator.new()
var low_quality=false

func setup(low:bool, phase:String)->void:
 low_quality=low
 rng.seed=71134
 _materials()
 _setup_printed_atlas()
 _shell()
 _exterior_storey_returns()
 _bed()
 _desk()
 _shelf()
 _wardrobe()
 _rug()
 _window()
 _clock()
 _detail()
 _dressing()
 _finish_batches()
 var entry_start=get_child_count()
 var entry_quality=low_quality
 low_quality=true # Bevelled but efficient apartment trim/linoleum and distant entry meshes.
 Entry.build(self)
 low_quality=entry_quality
 _finish_batches()
 _mesh_layers_since(entry_start,4)
 # Kitchen geometry uses the same batch API, but a separate local-light layer.
 var kitchen_start=get_child_count()
 if ResourceLoader.exists("res://scripts/nightshift/apartment_kitchen.gd"):
  kitchen=load("res://scripts/nightshift/apartment_kitchen.gd")
  kitchen.build(self)
  _build_kitchen_door()
  _finish_batches()
  _mesh_layers_since(kitchen_start,8)
 for id in interior_doors:
  var layers:int=5 if id=="bedroom" else 12
  for mi in interior_doors[id].pivot.find_children("*","MeshInstance3D",true,false):mi.layers=layers
 var exterior_start=get_child_count()
 var room_quality=low_quality
 low_quality=true # Distant set deliberately uses mobile-friendly geometric bevels.
 _yard()
 low_quality=room_quality
 _finish_batches()
 # Separate exterior light and geometry layers from the interior.
 for i in range(exterior_start,get_child_count()):
  var mi=get_child(i) as MeshInstance3D
  if mi!=null:mi.layers=2
 # The structural masonry and small staircase landing have independent
 # light layers; wallpaper batches stay inside their actual room.
 for n in get_children():
  if n is MeshInstance3D:
   if n.material_override in [mats.apartment_facade,mats.apartment_band]:n.layers=2
   elif n.material_override in landing_materials:n.layers=16
 _contact_shadows()
 _lighting()
 set_phase(phase)

func _mat(c:String, rough:float=.75, metal:float=0.)->StandardMaterial3D:
 var m=StandardMaterial3D.new()
 m.albedo_color=Color(c)
 m.roughness=rough
 m.metallic=metal
 return m

func _textured(name:String,c:String,repeat:Vector2,rough:float=.75,metal:float=0.)->StandardMaterial3D:
 var m=_mat(c,rough,metal)
 var tex=BASE+name+"_color.png"
 var norm=BASE+name+"_normal.png"
 if ResourceLoader.exists(tex):m.albedo_texture=load(tex)
 if ResourceLoader.exists(norm):
  m.normal_texture=load(norm)
  m.normal_enabled=true
  m.normal_scale=.095
 m.uv1_scale=Vector3(repeat.x,repeat.y,1.)
 m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 return m

func _cloth(c:String,repeat:Vector2,rough:float=.93)->StandardMaterial3D:
 # Preserve the fabric's authored color; existing fabric albedo is blue
 # and is not appropriate for beige curtains, brick-red rug or white linen.
 var m=_mat(c,rough)
 var norm=BASE+"fabric_normal.png"
 if ResourceLoader.exists(norm):
  m.normal_texture=load(norm)
  m.normal_enabled=true
  m.normal_scale=.11
 m.uv1_scale=Vector3(repeat.x,repeat.y,1.)
 m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 return m

var facade_shader:Shader

func _facade_paint(c:String)->ShaderMaterial:
 if facade_shader==null:
  facade_shader=Shader.new()
  facade_shader.code="""shader_type spatial;
 uniform vec4 paint : source_color;
 varying vec3 local_pos;
 void vertex(){local_pos=VERTEX;}
 void fragment(){
 vec2 p=vec2(local_pos.x+local_pos.z,local_pos.y);
 float field=sin(p.x*.8+sin(p.y*.35))*cos(p.y*.7+sin(p.x*.4));
 float brush=sin(p.x*11.+sin(p.y*8.))*cos(p.y*10.+sin(p.x*4.));
 float grain=sin(p.x*90.+sin(p.y*71.))*sin(p.y*85.);
 ALBEDO=paint.rgb*(.96+.061*field+.017*brush+.006*grain);
 ROUGHNESS=.89;
 }"""
 var m=ShaderMaterial.new();m.shader=facade_shader
 m.set_shader_parameter("paint",Color(c))
 return m

func _woven_blanket()->ShaderMaterial:
 var sh=Shader.new()
 sh.code="""shader_type spatial;
 void fragment(){
 float stripe=smoothstep(.03,.07,abs(fract(UV.x*5.)-.5));
 float strip=(1.-stripe)*.78;
 float fibers=.009*sin(UV.y*540.)+.006*sin(UV.x*640.);
 ALBEDO=mix(vec3(.30,.46,.39),vec3(.59,.60,.43),strip)+fibers;
 ROUGHNESS=.94;
 }"""
 var m=ShaderMaterial.new();m.shader=sh;return m

func _quilt_fabric()->ShaderMaterial:
 var sh=Shader.new()
 sh.code="""shader_type spatial;
 render_mode cull_disabled;
 void fragment(){
 vec2 cells=UV*vec2(5.,6.);
 vec2 q=fract(cells);
 float edge=min(min(q.x,1.-q.x),min(q.y,1.-q.y));
 float stitch=(1.-smoothstep(.007,.032,edge))*(.45+.55*sin(UV.x*380.+UV.y*340.)*sin(UV.x*380.+UV.y*340.));
 float pad=sin(q.x*3.14159)*sin(q.y*3.14159);
 float fiber=.009*sin(UV.y*540.)+.006*sin(UV.x*640.);
 vec3 c=mix(vec3(.48,.265,.19),vec3(.62,.365,.26),.34+.42*pad+.07*cos(floor(cells.x)*2.1+floor(cells.y)*1.4));
 ALBEDO=mix(c,vec3(.32,.19,.15),stitch*.52)+fiber;
 ROUGHNESS=.96;
 }"""
 var m=ShaderMaterial.new();m.shader=sh;return m

func _materials()->void:
 mats.wood=_textured("desk_chestnut","e3d6c1",Vector2(1.8,1.2),.67)
 mats.wood_dark=_textured("desk_chestnut","ae9682",Vector2(1.6,1.2),.78)
 mats.wood_light=_textured("cabin_wall","ded0ad",Vector2(1.45,1.3),.67)
 mats.floor=[]
 for c in ["e5d7bf","d7bda0","e2caaf","c7a983","dac7a9"]:
  mats.floor.append(_textured("cabin_floor",c,Vector2(.95,.65),.86))
 # Warm old printed paper with muted sage sprigs and subtle pinstripes.
 var shader=Shader.new()
 shader.code="""shader_type spatial;
 render_mode cull_disabled;
 varying vec3 local_pos;
 void vertex(){local_pos=VERTEX;}
 float ell(vec2 p,vec2 c,vec2 r,float a){
  p-=c;float ca=cos(a),sa=sin(a);
  p=mat2(vec2(ca,sa),vec2(-sa,ca))*p;
  return 1.-smoothstep(.85,1.05,length(p/r));
 }
 void fragment(){
 vec2 uv=vec2(local_pos.x+local_pos.z,local_pos.y);
 vec2 p=uv*vec2(4.3,3.8);
 p.x+=.5*mod(floor(p.y),2.);
 p=fract(p)-.5;
 float leaf=max(ell(p,vec2(-.105,-.015),vec2(.047,.132),-.69),ell(p,vec2(.105,.075),vec2(.049,.13),.72));
 float stalk=(1.-smoothstep(.011,.026,abs(p.x-.09*sin(p.y*4.))))*(1.-smoothstep(.20,.29,abs(p.y)));
 float bud=ell(p,vec2(0.,-.19),vec2(.057,.062),0.);
 float strip=.5+.5*cos(uv.x*3.14159*25.);
 float fiber=.5+.5*sin(uv.y*450.+.6*sin(uv.x*130.));
 vec3 base=mix(vec3(.69,.61,.45),vec3(.86,.78,.62),.65+.08*strip+.014*fiber);
 vec3 green=vec3(.37,.45,.32);
 ALBEDO=mix(mix(base,green,clamp((leaf+stalk)*.54,0.,.54)),vec3(.64,.36,.25),bud*.34)*mix(.87,1.,smoothstep(.0,.72,local_pos.y));
 ROUGHNESS=.93;
 }"""
 mats.wall=ShaderMaterial.new()
 mats.wall.shader=shader
 mats.ceiling=_mat("e2d9c6",.94)
 mats.trim=_mat("e4ddcb",.81)
 mats.plaster=_facade_paint("c8c0af")
 mats.apartment_facade=_facade_paint("c6bda8")
 mats.apartment_band=_facade_paint("a99e8a")
 mats.brick=_textured("brick","d8afa0",Vector2(3,3),.85)
 mats.fabric=_cloth("c4b59c",Vector2(2.,2.))
 mats.blanket=_woven_blanket()
 mats.quilt=_quilt_fabric()
 mats.curtain=_cloth("e0d0b1",Vector2(7.,6.))
 mats.curtain.cull_mode=BaseMaterial3D.CULL_DISABLED
 mats.linen=_cloth("d5d0bb",Vector2.ONE,.96)
 mats.linen_edge=_cloth("b9b29b",Vector2.ONE,.96)
 mats.quilt_edge=_cloth("87614b",Vector2.ONE,.96)
 mats.green=_mat("66774c",.91)
 mats.gold=_mat("ba904d",.52,.38)
 mats.bronze=_mat("806045",.58,.42)
 mats.iron=_textured("steel","8f8c7d",Vector2.ONE,.61,.45)
 mats.dark=_mat("282b29",.72)
 mats.plastic=_mat("bfb49a",.68)
 mats.key=_mat("c9c0a3",.75)
 mats.rubber=_mat("373633",.81)
 mats.red=_cloth("9e5e46",Vector2.ONE,.91)
 mats.petal_red=_mat("b77b64",.91);mats.petal_red.cull_mode=BaseMaterial3D.CULL_DISABLED
 mats.petal_salmon=_mat("c69278",.91);mats.petal_salmon.cull_mode=BaseMaterial3D.CULL_DISABLED
 mats.paper=_textured("paper","e7dbb2",Vector2.ONE,.86)
 mats.book=[]
 for c in ["925343","9b8054","66806a","426c73","695449","b3a68a","754b5c","786d58"]:
  mats.book.append(_cloth(c,Vector2.ONE,.84))
 mats.foliage=_textured("foliage","92aa68",Vector2.ONE,.96)
 mats.foliage.cull_mode=BaseMaterial3D.CULL_DISABLED
 mats.leaf2=_mat("47794c",.94)
 mats.earth=_mat("6c5034",1.)
 mats.terracotta=_mat("b87550",.85)
 mats.ceramic=_textured("ceramic","c1b6a4",Vector2.ONE,.38)
 mats.glass=_mat("54756b",.25,.1)
 mats.screen=_mat("17332e",.42,.12)
 mats.screen.emission_enabled=true
 mats.screen.emission=Color("39786b")
 mats.screen.emission_energy_multiplier=.45
 mats.shade=_mat("d8c9ae",.85)
 mats.diffuser=_mat("e5d7b4",.74)
 mats.diffuser.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 mats.diffuser.emission_enabled=true
 mats.diffuser.emission=Color("ffe1ad")
 mats.diffuser.emission_energy_multiplier=.09
 mats.rug=_cloth("813e36",Vector2(1.5,2.),.97)
 mats.rug_dark=_mat("5e392f",.98)
 mats.rug_cream=_mat("d0b17a",.98)
 mats.rug_green=_mat("5d7768",.98)
 mats.blue_enamel=_mat("6c8580",.53,.1)
 mats.cream_enamel=_mat("e1d5bc",.37,.08)
 mats.mahogany=_mat("754d32",.5,.04)
 mats.pottery=_mat("b47454",.71)
 mats.street_asphalt=_textured("asphalt","bfc4be",Vector2(3.,1.),.99)
 mats.sidewalk=_textured("concrete","c9c1b0",Vector2(2.,2.),.88)
 mats.base_plaster=_facade_paint("9fa59e")
 mats.face_ochre=_facade_paint("d6b38d")
 mats.face_cream=_facade_paint("d5d0b6")
 mats.face_sage=_facade_paint("a6b8aa")
 mats.street_rail=_mat("394643",.76,.3)
 mats.street_glass=_mat("5d8491",.49,.12)
 mats.street_shadow=_mat("404b4d",.86)
 mats.house_lit=_mat("d3bf96",.67)
 mats.house_lit.emission_enabled=true
 mats.house_lit.emission=Color("f8c27d")
 mats.street_lit=_mat("e9cf9c",.42)
 mats.street_lit.emission_enabled=true
 mats.street_lit.emission=Color("ffc67a")
 mats.street_bark=_mat("73543b",.95)
 mats.street_leaf=[]
 for c in ["637b40","7a9049","4f723a","547e4c","8b9b57"]:
  var leaf=_textured("foliage",c,Vector2.ONE,.96)
  leaf.cull_mode=BaseMaterial3D.CULL_DISABLED
  mats.street_leaf.append(leaf)
 mats.car_paint=_mat("5e8587",.38,.22)
 mats.car_windows=_mat("435e69",.27,.20)
 mats.car_trim=_mat("c0bdb0",.46,.63)
 mats.car_tire=_mat("30302e",.92)
 mats.car_tail=_mat("9e422d",.45)
 mats.car_glass=_mat("e8d5b9",.33,.12)

# Rounded cuboid constructed from six smoothly bevelled patches. Dimensions
# remain the authored collision dimensions; no flat BoxMesh placeholders.
func _rounded(dim:Vector3,radius:float)->ArrayMesh:
 var r=minf(radius,minf(dim.x,minf(dim.y,dim.z))*.46)
 var key=Vector4(dim.x,dim.y,dim.z,r)
 if mesh_cache.has(key):return mesh_cache[key]
 var h=dim*.5
 var inner=h-Vector3.ONE*r
 var st=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var axes=[Vector3.RIGHT,Vector3.UP,Vector3.BACK]
 for a in range(3):
  var u=(a+1)%3
  var v=(a+2)%3
  var uu=[-h[u],-h[u]+r*.30,-inner[u],inner[u],h[u]-r*.30,h[u]]
  var vv=[-h[v],-h[v]+r*.30,-inner[v],inner[v],h[v]-r*.30,h[v]]
  if low_quality:
   uu=[-h[u],-inner[u],inner[u],h[u]]
   vv=[-h[v],-inner[v],inner[v],h[v]]
  for direction in [-1.,1.]:
   for i in range(uu.size()-1):
    for j in range(vv.size()-1):
     var coords=[Vector2(uu[i],vv[j]),Vector2(uu[i+1],vv[j]),Vector2(uu[i+1],vv[j+1]),Vector2(uu[i],vv[j+1])]
     var order=[0,2,1,0,3,2] if direction>0. else [0,1,2,0,2,3]
     for idx in order:
      var p=axes[a]*h[a]*direction+axes[u]*coords[idx].x+axes[v]*coords[idx].y
      var q=p.clamp(-inner,inner)
      var n=(p-q).normalized()
      st.set_normal(n)
      st.set_uv(Vector2(coords[idx].x/dim[u]+.5,coords[idx].y/dim[v]+.5))
      st.add_vertex(q+n*r)
 st.generate_tangents()
 var mesh=st.commit()
 mesh_cache[key]=mesh
 return mesh

func _piece(mesh:Mesh,mat:Material,pos:Vector3,rotation_:Vector3=Vector3.ZERO,scale_:Vector3=Vector3.ONE,parent:Node3D=null)->void:
 var trans=Transform3D(Basis.from_euler(rotation_).scaled(scale_),pos)
 if parent!=null:
  var mi=MeshInstance3D.new()
  mi.mesh=mesh
  mi.material_override=mat
  mi.transform=trans
  parent.add_child(mi)
  return
 if not batches.has(mat):
  var st=SurfaceTool.new()
  st.begin(Mesh.PRIMITIVE_TRIANGLES)
  batches[mat]=st
 # SurfaceTool appending mixed indexed primitives and unindexed authored
 # rounded patches otherwise drops some parts when the index list becomes
 # non-empty. Normalize each source before appending, preserving all faces.
 var source=mesh
 var idx=source.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
 if idx is PackedInt32Array and not idx.is_empty():
  var unindexed=SurfaceTool.new()
  unindexed.create_from(source,0)
  unindexed.deindex()
  source=unindexed.commit()
 batches[mat].append_from(source,0,trans)

func _box(pos:Vector3,dim:Vector3,mat:Material,r:float=.018,rot:Vector3=Vector3.ZERO,parent:Node3D=null)->void:
 _piece(_rounded(dim,r),mat,pos,rot,Vector3.ONE,parent)

func _cyl(pos:Vector3,rad:float,height:float,mat:Material,rot:Vector3=Vector3.ZERO,top:float=-1.,parent:Node3D=null)->void:
 var m=CylinderMesh.new()
 m.bottom_radius=rad
 m.top_radius=rad if top<0. else top
 m.height=height
 m.radial_segments=24 if not low_quality else 14
 m.rings=1
 _piece(m,mat,pos,rot,Vector3.ONE,parent)

func _pipe(a:Vector3,b:Vector3,rad:float,mat:Material,parent:Node3D=null)->void:
 var d=b-a
 if d.length()<.001:return
 var rot=Quaternion(Vector3.UP,d.normalized()).get_euler()
 _cyl((a+b)*.5,rad,d.length(),mat,rot,-1.,parent)

func _ellipsoid(pos:Vector3,dim:Vector3,mat:Material,rot:Vector3=Vector3.ZERO)->void:
 var m=SphereMesh.new()
 m.radius=.5
 m.height=1.
 m.radial_segments=24 if not low_quality else 14
 m.rings=12 if not low_quality else 7
 _piece(m,mat,pos,rot,dim)

func _torus(pos:Vector3,radius:float,tube:float,mat:Material,rot:Vector3=Vector3.ZERO)->void:
 var m=TorusMesh.new()
 m.inner_radius=radius-tube
 m.outer_radius=radius+tube
 m.rings=24
 m.ring_segments=12
 _piece(m,mat,pos,rot)

func _contact_shadows()->void:
 # Small, soft static decals are drawn together (one material, one surface).
 # Broad grounding beneath furniture plus local contact at feet: no shadowmaps.
 var sh=Shader.new()
 sh.code="""shader_type spatial;
 render_mode unshaded,cull_disabled,depth_draw_never,blend_mix;
 void fragment(){
 vec2 d=(UV-vec2(.5))*2.;
 float e=1.-smoothstep(.06,1.,mix(length(d),max(abs(d.x),abs(d.y)),.34));
 ALBEDO=vec3(.11,.085,.064);
 ALPHA=e*.25+pow(e,3.)*.085;
 }"""
 var m=ShaderMaterial.new();m.shader=sh
 var before=get_child_count()
 for bounds in [
  Vector4(-1.65,-.21,1.58,2.52),
  Vector4(.02,-1.42,1.78,1.03),
  Vector4(.18,-.64,.77,.81),
  Vector4(1.94,-.84,.85,1.37),
  Vector4(1.75,1.22,1.36,1.09),
  Vector4(-1.75,1.25,1.02,.92)]:
  var pl=PlaneMesh.new();pl.size=Vector2(bounds.z,bounds.w)
  _piece(pl,m,Vector3(bounds.x,.047 if absf(bounds.x-.18)<.01 else .028,bounds.y))
 var contacts=[]
 for x in [-2.13,-1.17]:
  for z in [-1.15,.73]:contacts.append(Vector3(x,.0305,z))
 for x in [-.62,.66]:
  for z in [-1.69,-1.14]:contacts.append(Vector3(x,.0305,z))
 for x in [-.03,.39]:
  for z in [-.84,-.43]:contacts.append(Vector3(x,.049,z))
 for x in [-2.02,-1.48]:
  for z in [1.01,1.49]:contacts.append(Vector3(x,.0305,z))
 var pad=PlaneMesh.new();pad.size=Vector2(.23,.23)
 for pos in contacts:_piece(pad,m,pos)
 _finish_batches()
 for i in range(before,get_child_count()):
  var mi=get_child(i) as MeshInstance3D
  if mi!=null:mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _floor_proxy(pos:Vector3,dim:Vector3)->void:
 var b=StaticBody3D.new()
 b.collision_layer=LAYER
 b.collision_mask=0
 b.position=pos
 var s=CollisionShape3D.new()
 var shape=BoxShape3D.new()
 shape.size=dim
 s.shape=shape
 b.add_child(s)
 add_child(b)

func _finish_batches()->void:
 for mat in batches:
  var mi=MeshInstance3D.new()
  var mesh=batches[mat].commit()
  mi.mesh=mesh
  mi.material_override=mat
  add_child(mi)
 batches.clear()
 mesh_cache.clear()

func _shell()->void:
 # 4.65 × 3.80 m; the window opening is real, not a texture backdrop.
 _box(Vector3(0,-.075,0),Vector3(4.7,.15,3.88),mats.wood_dark,.008)
 for row in range(18):
  var z=-1.795+row*.211
  var offset=0. if row%2==0 else .38
  var x=-2.3-offset
  while x<2.31:
   var left=maxf(-2.31,x)
   var right=minf(2.31,x+.76)
   if right-left>.01:
    _box(Vector3((left+right)*.5,.008,z),Vector3(right-left-.005,.022,.205),mats.floor[(row+int(round(x*7.))+100)%mats.floor.size()],.005)
   x+=.76
 _box(Vector3(0,2.645,0),Vector3(4.7,.12,3.9),mats.ceiling,.01)
 # wallpaper shell: four sides with physical window cutout in north façade
 _wall(Vector3(-2.35,1.32,0),Vector3(.12,2.64,3.92),Vector3.RIGHT)
 _wall(Vector3(2.35,1.32,0),Vector3(.12,2.64,3.92),Vector3.LEFT)
 _wall(Vector3(-1.60,1.32,-1.96),Vector3(1.52,2.64,.18),Vector3.BACK)
 _wall(Vector3(1.60,1.32,-1.96),Vector3(1.52,2.64,.18),Vector3.BACK)
 _wall(Vector3(0,.435,-1.96),Vector3(1.70,.87,.18),Vector3.BACK)
 _wall(Vector3(0,2.40,-1.96),Vector3(1.70,.48,.18),Vector3.BACK)
 # uninterrupted south wall and a separate frame/hinged door
 _wall(Vector3(-1.13,1.32,1.95),Vector3(2.44,2.64,.16),Vector3.FORWARD)
 _wall(Vector3(1.72,1.32,1.95),Vector3(1.28,2.64,.16),Vector3.FORWARD)
 _wall(Vector3(.56,2.42,1.95),Vector3(.94,.44,.16),Vector3.FORWARD)
 # Continuous wallpaper fascia above jambs hides bevel seams; no change to wall collision.
 _box(Vector3(0,2.405,1.844),Vector3(4.62,.31,.035),mats.wall,.003)
 for x in [-2.26,2.26]:
  _box(Vector3(x,.065,0),Vector3(.085,.12,3.82),mats.wood_dark,.009)
  _box(Vector3(x,2.575,0),Vector3(.10,.09,3.83),mats.trim,.012)
 for z in [-1.85,1.85]:
  _box(Vector3(0,2.575,z),Vector3(4.59,.09,.10),mats.trim,.012)
  for span in ([-1.60,1.60] if z<0. else [-1.13,1.72]):
   _box(Vector3(span,.065,z),Vector3(1.45 if z<0. else (2.35 if span<0. else 1.17),.12,.075),mats.wood_dark,.008)
 for x in [.08,1.04]:
  _box(Vector3(x,1.10,1.83),Vector3(.96*.095,2.15,.095),mats.wood_dark,.011)
 _box(Vector3(.56,2.17,1.83),Vector3(1.05,.15,.13),mats.wood_dark,.011)
 # Full depth door casing and a real recessed hallway behind the opening.
 for x in [.085,1.035]:
  _box(Vector3(x,1.085,1.925),Vector3(.12,2.17,.27),mats.wood_dark,.013)
  _box(Vector3(x,1.085,1.805),Vector3(.14,2.17,.055),mats.wood_light,.012)
 _box(Vector3(.56,2.15,1.91),Vector3(1.06,.12,.27),mats.wood_dark,.014)
 _box(Vector3(.56,.017,1.97),Vector3(1.02,.04,.22),mats.wood_dark,.006)
 # Original bedroom leaf opens into the corridor rather than ending the shift.
 _build_inner_door("bedroom",Vector3(.13,0,1.91),.86,0.,-PI*.5)

func _wall(pos:Vector3,dim:Vector3,inside:Vector3)->void:
 _partition_wall(pos,dim,inside,mats.wall)

## Structural plaster body, single interior wallpaper surface, one unchanged
## collision proxy. Opening reveals and exterior returns can never be paper.
func _partition_wall(pos:Vector3,dim:Vector3,inside:Vector3,wallpaper:Material)->void:
 _box(pos,dim,mats.apartment_facade,.008)
 _inner_skin(pos,dim,inside,wallpaper)
 _floor_proxy(pos,dim)

func _inner_skin(pos:Vector3,dim:Vector3,inside:Vector3,wallpaper:Material)->void:
 var axis:int=0 if absf(inside.x)>.5 else 2
 var skin:=dim
 skin[axis]=.009
 skin.y=maxf(.002,skin.y-.003)
 var other:int=2 if axis==0 else 0
 skin[other]=maxf(.002,skin[other]-.003)
 _box(pos+inside*(dim[axis]*.5+.0015),skin,wallpaper,.002)

func _exterior_storey_returns()->void:
 # Outside the playable apartment, real lower/upper facade continuations
 # keep the neighboring wing from looking like a wallpapered dollhouse.
 # No interior collision changes; these are non-traversable exterior art.
 for y in [-1.0,3.95]:
  var ht:=2.0 if y<0. else 2.62
  for x in [-2.35,2.35]:
   _box(Vector3(x,y,0),Vector3(.12,ht,4.0),mats.apartment_facade,.008)
  _box(Vector3(0,y,-1.96),Vector3(4.70,ht,.18),mats.apartment_facade,.008)
  _box(Vector3(5.16,y,3.84),Vector3(.12,ht,3.74),mats.apartment_facade,.008)
  _box(Vector3(3.78,y,1.96),Vector3(2.86,ht,.14),mats.apartment_facade,.008)
 for y in [-.055,2.65,5.25]:
  for side in [-1.,1.]:
   _box(Vector3(side*2.424,y,0),Vector3(.055,.105,4.0),mats.apartment_band,.008)
  _box(Vector3(0,y,-2.066),Vector3(4.75,.105,.055),mats.apartment_band,.008)
  _box(Vector3(5.234,y,3.84),Vector3(.055,.105,3.74),mats.apartment_band,.008)
  _box(Vector3(3.78,y,1.876),Vector3(2.86,.105,.055),mats.apartment_band,.008)

# Bedroom-only imported visual set. Physical collision boxes and the room's
# controller/layout remain exactly the commissioned dimensions.
func _bedroom_model(path:String,at:Vector3,name_:String)->Node3D:
 var scene:PackedScene=load(path)
 var node:=scene.instantiate() as Node3D
 node.name=name_;node.position=at;add_child(node)
 return node

func _bedroom_finish(kind:String,tint:String,repeat:Vector2,roughness:float,metallic:=0.)->StandardMaterial3D:
 var m:=_textured(kind,tint,repeat,roughness,metallic)
 var orm_path=BASE+kind+"_orm.png"
 if ResourceLoader.exists(orm_path):
  var orm:Texture2D=load(orm_path)
  m.ao_enabled=true;m.ao_texture=orm;m.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
  m.roughness_texture=orm;m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
 m.normal_scale=.18
 return m

func _bedroom_materials()->void:
 mats.bedroom_wood=_bedroom_finish("desk_chestnut","e1b990",Vector2(1.35,1.9),.63)
 mats.bedroom_edge=_bedroom_finish("desk_chestnut","a58260",Vector2(1.35,2.1),.70)
 mats.bedroom_panel=_bedroom_finish("cabin_wall","c6aa80",Vector2(1.15,1.75),.68)
 mats.bedroom_metal=_bedroom_finish("brass","c09b63",Vector2.ONE,.48,.45)
 mats.bedroom_paper=_bedroom_finish("paper","e0d1b3",Vector2(2.,2.),.93)
 mats.bedroom_red=_cloth("9e5e46",Vector2(2.,2.),.95)
 var cloth_orm:Texture2D=load(BASE+"fabric_orm.png")
 mats.bedroom_red.ao_enabled=true;mats.bedroom_red.ao_texture=cloth_orm;mats.bedroom_red.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
 mats.bedroom_red.roughness_texture=cloth_orm;mats.bedroom_red.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
 mats.bedroom_book=[]
 for c in ["986451","a6996b","84987f","647e89","695449","b3a68a","79566c","786d58"]:
  mats.bedroom_book.append(_cloth(c,Vector2(1.6,1.6),.86))

func _bed()->void:
 _bedroom_materials()
 _bedroom_model("res://assets/nightshift/apartment/bedroom/bedroom_bed.glb",Vector3(-1.65,0.,-.21),"BedroomBedAuthored")
 _floor_proxy(Vector3(-1.65,.46,-.21),Vector3(1.18,.92,2.18))

func _pillow_point(u:float,v:float,w:float,d:float,top:float)->Vector3:
 var x=(u-.5)*w*(.91+.09*sin(v*PI))
 var z=(v-.5)*d*(.89+.11*sin(u*PI))
 var loft=pow(maxf(0.,sin(u*PI)*sin(v*PI)),.55)
 var crease=.010*sin(u*PI*5.+v*.9)*sin(v*PI)*loft
 var y=top*(.016+.074*loft+crease)
 return Vector3(x,y,z)

func _pillow(p:Vector3,w:float,d:float)->void:
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var perimeter=PackedVector2Array()
 var nx=16
 var nz=10
 for top in [-1.,1.]:
  for i in range(nx):
   for j in range(nz):
    var corners=[Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]
    var order=[0,1,2,0,2,3] if top>0. else [0,2,1,0,3,2]
    for k in order:
     var u=(float(i)+corners[k].x)/float(nx)
     var v=(float(j)+corners[k].y)/float(nz)
     st.set_uv(Vector2(u,v))
     st.add_vertex(_pillow_point(u,v,w,d,top))
 for i in range(nx):perimeter.append(Vector2(float(i)/nx,0.))
 for i in range(nz):perimeter.append(Vector2(1.,float(i)/nz))
 for i in range(nx):perimeter.append(Vector2(1.-float(i)/nx,1.))
 for i in range(nz):perimeter.append(Vector2(0.,1.-float(i)/nz))
 for i in range(perimeter.size()):
  var a=perimeter[i]
  var b=perimeter[(i+1)%perimeter.size()]
  var pts=[_pillow_point(a.x,a.y,w,d,-1.),_pillow_point(b.x,b.y,w,d,-1.),_pillow_point(b.x,b.y,w,d,1.),_pillow_point(a.x,a.y,w,d,1.)]
  for k in [0,2,1,0,3,2]:
   st.set_uv(Vector2(float(i)/perimeter.size(),.1 if k<2 else .9))
   st.add_vertex(pts[k])
  var aa=(pts[0]+pts[3])*.5
  var bb=(pts[1]+pts[2])*.5
  _pipe(p+aa,p+bb,.004,mats.linen_edge)
 st.generate_normals();st.generate_tangents()
 _piece(st.commit(),mats.linen,p)

func _quilt(pos:Vector3,width:float,length:float,mat:Material)->void:
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(25):
  for j in range(36):
   for c in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
    var u=(i+c.x)/25.;var v=(j+c.y)/36.
    var padded=.052*pow(sin(u*PI*5.),2.)*pow(sin(v*PI*6.),2.)
    var fold=.012*sin(u*TAU*2.7+v*.85)+.011*cos(v*TAU*2.4+u*1.9)
    var edge=-.025*smoothstep(.43,.5,maxf(absf(u-.5),absf(v-.5)))
    var p=Vector3((u-.5)*width,.015+padded+fold+edge,(v-.5)*length)
    st.set_uv(Vector2(u,v))
    st.add_vertex(p)
 st.generate_normals()
 st.generate_tangents()
 _piece(st.commit(),mat,pos)
 # Thin edge piping beside the quilted pads, sewn into the hem.
 for x in [-width*.485,width*.485]:
  _box(pos+Vector3(x,.005,0),Vector3(.018,.014,length*.96),mats.quilt_edge,.006)
 for z in [-length*.485,length*.485]:
  _box(pos+Vector3(0,.005,z),Vector3(width*.96,.014,.018),mats.quilt_edge,.006)

func _bedroom_pull(pos:Vector3,width:float)->void:
 var metal:Material=mats.bedroom_metal
 for x in [-width*.43,width*.43]:
  _cyl(pos+Vector3(x,0,0),.015,.016,metal,Vector3(PI*.5,0,0))
 var pts=PackedVector3Array()
 for i in range(9):
  var u=float(i)/8.
  pts.append(pos+Vector3((u-.5)*width*.86,-.018*sin(u*PI),.008+.025*sin(u*PI)))
 for i in range(pts.size()-1):_pipe(pts[i],pts[i+1],.0055,metal)

func _desk()->void:
 var c=Vector3(.02,0.,-1.42)
 var m:Material=mats.bedroom_wood
 var edge:Material=mats.bedroom_edge
 var panel:Material=mats.bedroom_panel
 # Separate laminated top, mortised rails and pedestal joinery.
 _box(c+Vector3(0,.758,0),Vector3(1.48,.105,.71),m,.026)
 _box(c+Vector3(0,.712,.343),Vector3(1.40,.035,.038),edge,.011)
 _box(c+Vector3(0,.677,.332),Vector3(1.37,.025,.030),m,.009)
 _box(c+Vector3(0,.64,-.25),Vector3(1.24,.15,.035),edge,.01)
 for x in [-.64,.64]:
  _box(c+Vector3(x,.395,0),Vector3(.105,.69,.58),m,.018)
  for z in [-.235,.235]:
   _box(c+Vector3(x,.39,z),Vector3(.115,.68,.045),edge,.011)
  _box(c+Vector3(x,.05,.22),Vector3(.14,.075,.115),edge,.014)
 _box(c+Vector3(.39,.43,0),Vector3(.40,.58,.64),m,.022)
 for y in [.19,.38,.57]:
  _box(c+Vector3(.39,y,.332),Vector3(.37,.16,.045),edge,.016)
  _box(c+Vector3(.39,y,.357),Vector3(.319,.127,.013),panel,.008)
  _bedroom_pull(c+Vector3(.39,y,.371),.15)
 _floor_proxy(c+Vector3(0,.40,0),Vector3(1.44,.81,.70))
 _bedroom_model("res://assets/nightshift/apartment/bedroom/bedroom_workstation.glb",c,"BedroomWorkstationAuthored")
 # Lamp moved behind the computer, no shaft through the plastic casing.
 var l=c+Vector3(.60,.804,-.235)
 _cyl(l+Vector3(0,.015,0),.086,.027,mats.blue_enamel)
 _pipe(l+Vector3(0,.02,0),l+Vector3(0,.34,0),.014,mats.bronze)
 _torus(l+Vector3(0,.33,0),.022,.006,mats.dark)
 _pipe(l+Vector3(0,.34,0),l+Vector3(-.145,.44,0),.014,mats.bronze)
 _lamp_shade(l+Vector3(-.15,.39,0))
 _ellipsoid(l+Vector3(-.15,.344,0),Vector3(.06,.069,.061),mats.diffuser)
 # A small open notebook and pencil are tangible geometry on the desk.
 var note=c+Vector3(.435,.828,.250)
 _box(note,Vector3(.230,.030,.214),mats.book[5],.009,Vector3(0,-.09,0))
 _box(note+Vector3(-.004,.020,0),Vector3(.213,.012,.200),mats.paper,.004,Vector3(0,-.09,0))
 _box(note+Vector3(0,.026,0),Vector3(.006,.006,.192),mats.wood_dark,.002,Vector3(0,-.09,0))
 for i in range(5):
  _box(note+Vector3(-.052,.027,(i-2)*.025),Vector3(.073,.002,.003),mats.wood_dark,.0007,Vector3(0,-.09,0))
 _pipe(note+Vector3(.065,.037,-.075),note+Vector3(.103,.037,.085),.006,mats.gold)
 _ellipsoid(note+Vector3(.103,.037,.085),Vector3(.012,.012,.026),mats.dark)
 # chair turned off-axis to leave a generous walking aisle
 var chair=Vector3(.18,0.,-.64)
 _box(chair+Vector3(0,.425,0),Vector3(.46,.048,.46),mats.bedroom_wood,.019)
 _box(chair+Vector3(0,.465,0),Vector3(.448,.074,.448),mats.bedroom_red,.042)
 for x in [-.207,.207]:_box(chair+Vector3(x,.452,0),Vector3(.012,.012,.39),mats.bedroom_edge,.005)
 for x in [-.19,.19]:
  for z in [-.18,.18]:
   _pipe(chair+Vector3(x,.43,z),chair+Vector3(x*1.1,.035,z*1.12),.030,mats.wood_dark)
  _pipe(chair+Vector3(x,.45,.19),chair+Vector3(x,.94,.26),.028,mats.bedroom_edge)
  _pipe(chair+Vector3(x,.17,-.18),chair+Vector3(x,.17,.18),.018,mats.bedroom_wood)
 _box(chair+Vector3(0,.815,.245),Vector3(.45,.24,.055),mats.bedroom_wood,.026)
 _box(chair+Vector3(0,.815,.210),Vector3(.37,.16,.034),mats.bedroom_red,.018)
 _floor_proxy(chair+Vector3(0,.42,0),Vector3(.46,.84,.48))

# A spun hollow shade with real thickness and contrasting pale inside.
func _lamp_shade(p:Vector3)->void:
 var outside=SurfaceTool.new();outside.begin(Mesh.PRIMITIVE_TRIANGLES)
 var inside=SurfaceTool.new();inside.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(28):
  var a=float(i)*TAU/28.
  var b=float(i+1)*TAU/28.
  var vertices=[Vector3(cos(a)*.133,-.060,sin(a)*.133),Vector3(cos(b)*.133,-.060,sin(b)*.133),Vector3(cos(b)*.052,.065,sin(b)*.052),Vector3(cos(a)*.052,.065,sin(a)*.052)]
  for idx in [0,2,1,0,3,2]:
   outside.set_uv(Vector2(float(i)/28.,0. if idx<2 else 1.))
   outside.add_vertex(vertices[idx])
  for idx in [0,1,2,0,2,3]:
   inside.set_uv(Vector2(float(i)/28.,0. if idx<2 else 1.))
   inside.add_vertex(vertices[idx]*Vector3(.94,1.,.94))
 outside.generate_normals();inside.generate_normals()
 _piece(outside.commit(),mats.blue_enamel,p)
 _piece(inside.commit(),mats.cream_enamel,p)
 _torus(p+Vector3(0,-.06,0),.131,.005,mats.gold)
 _cyl(p+Vector3(0,.067,0),.054,.027,mats.blue_enamel,Vector3.ZERO,.042)

func _handle(pos:Vector3,width:float)->void:
 _box(pos+Vector3(-width*.45,0,0),Vector3(.032,.024,.037),mats.bronze,.006)
 _box(pos+Vector3(width*.45,0,0),Vector3(.032,.024,.037),mats.bronze,.006)
 _box(pos+Vector3(0,0,.025),Vector3(width,.032,.024),mats.gold,.010)

func _shelf()->void:
 var p=Vector3(1.98,0.,-.84)
 var wood:Material=mats.bedroom_wood;var edge:Material=mats.bedroom_edge;var panel:Material=mats.bedroom_panel
 _box(p+Vector3(.19,1.055,0),Vector3(.075,2.12,1.05),edge,.013)
 for z in [-.50,.50]:
  _box(p+Vector3(-.018,1.05,z),Vector3(.52,2.15,.085),wood,.018)
  _box(p+Vector3(-.284,1.05,z),Vector3(.036,2.13,.11),edge,.009)
 for y in [.11,.65,1.11,1.56,2.06]:
  _box(p+Vector3(-.012,y,0),Vector3(.51,.078,1.08),wood,.012)
  _box(p+Vector3(-.275,y,0),Vector3(.028,.052,1.02),edge,.012)
 _box(p+Vector3(-.014,2.135,0),Vector3(.55,.056,1.13),edge,.017)
 # Closed hardbacks have distinct cloth cover boards, cream paper blocks and
 # physical spine. Preserve the existing once-rendered title atlas.
 var old_quality=low_quality;low_quality=true
 for row in range(3):
  var base=[.69,1.15,1.60][row]
  var z=-.405
  for i in range(8):
   var w=rng.randf_range(.047,.075)
   var h=rng.randf_range(.238,.365)
   var zc=z+w*.5
   var book:Material=mats.bedroom_book[(i+row*3)%mats.bedroom_book.size()]
   var depth=rng.randf_range(.275,.314)
   var front=-.270+rng.randf_range(-.005,.009)
   _box(p+Vector3(front+depth*.52,base+h*.50,zc),Vector3(depth*.94,h-.018,w-.012),mats.bedroom_paper,.004)
   for dz in [-w*.5+.003,w*.5-.003]:
    _box(p+Vector3(front+depth*.50,base+h*.50,zc+dz),Vector3(depth,h,.006),book,.0025)
   _box(p+Vector3(front+.008,base+h*.50,zc),Vector3(.019,h,w),book,.009)
   for line in [.063,h-.055]:
    _box(p+Vector3(front-.002,base+line,zc),Vector3(.003,.005,w*.74),mats.bedroom_metal,.001)
   var tile=posmod(i+row*3,BOOK_TITLES.size())
   _printed_quad(p+Vector3(front-.0024,base+h*.53,zc),w*.75,h*.53,_book_region(tile),Vector3(0,-PI*.5,0))
   z+=w+.009
   if z>.27:break
  # The remaining shelf space contains a small set of horizontal volumes,
  # arranged by hand rather than filling the whole shelf uniformly.
  var rz=minf(z+.073,.36)
  for k in range(2 if row!=1 else 3):
   var h=.032;var col:Material=mats.bedroom_book[(row+k+2)%mats.bedroom_book.size()]
   _box(p+Vector3(-.103,base+.017+k*.035,rz),Vector3(.29,h,.143),mats.bedroom_paper,.003)
   for sign_ in [-1.,1.]:_box(p+Vector3(-.103,base+.017+k*.035+sign_*h*.5,rz),Vector3(.305,.004,.152),col,.0015)
   _box(p+Vector3(-.251,base+.017+k*.035,rz),Vector3(.012,h+.009,.152),col,.004)
 low_quality=old_quality
 _box(p+Vector3(-.255,.35,0),Vector3(.05,.46,.91),wood,.02)
 for z in [-.235,.235]:
  _box(p+Vector3(-.286,.35,z),Vector3(.017,.34,.39),edge,.010)
  _box(p+Vector3(-.30,.35,z),Vector3(.018,.28,.33),panel,.009)
  _cyl(p+Vector3(-.325,.35,z*.52),.021,.028,mats.bedroom_metal,Vector3(0,0,PI*.5))
 _floor_proxy(p+Vector3(-.024,1.08,0),Vector3(.48,2.16,1.08))

func _wardrobe()->void:
 var p=Vector3(1.75,0.,1.13)
 var wood:Material=mats.bedroom_wood;var edge:Material=mats.bedroom_edge;var panel:Material=mats.bedroom_panel
 _box(p+Vector3(0,.99,.09),Vector3(1.04,1.91,.74),wood,.032)
 for x in [-.53,.53]:
  _box(p+Vector3(x,.99,.09),Vector3(.105,1.91,.77),edge,.022)
  # Visible end panels read as joinery, not plain veneer slabs.
  var sg=signf(x)
  for z in [-.19,.36]:_box(p+Vector3(x+sg*.052,1.04,z),Vector3(.016,1.69,.035),wood,.006)
  for y in [.205,1.865]:_box(p+Vector3(x+sg*.052,y,.09),Vector3(.016,.039,.59),wood,.006)
  _box(p+Vector3(x+sg*.049,1.04,.09),Vector3(.013,1.56,.50),panel,.014)
 _box(p+Vector3(0,.105,-.30),Vector3(1.02,.13,.09),edge,.015)
 for x in [-.24,.24]:
  _box(p+Vector3(x,1.01,-.30),Vector3(.455,1.76,.10),wood,.025)
  _box(p+Vector3(x,1.01,-.36),Vector3(.37,1.56,.035),edge,.012)
  for y in [.61,1.40]:
   _box(p+Vector3(x,y,-.384),Vector3(.31,.72,.022),panel,.010)
   _box(p+Vector3(x,y,-.398),Vector3(.272,.67,.011),wood,.008)
  var hx=x*.22
  for dy in [-.052,.052]:_cyl(p+Vector3(hx,1.04+dy,-.415),.015,.015,mats.bedroom_metal,Vector3(PI*.5,0,0))
  _pipe(p+Vector3(hx,1.092,-.421),p+Vector3(hx,1.067,-.442),.008,mats.bedroom_metal)
  _pipe(p+Vector3(hx,1.067,-.442),p+Vector3(hx,1.013,-.442),.008,mats.bedroom_metal)
  _pipe(p+Vector3(hx,1.013,-.442),p+Vector3(hx,.988,-.421),.008,mats.bedroom_metal)
  _box(p+Vector3(hx,.92,-.412),Vector3(.025,.037,.006),mats.bedroom_metal,.004)
 _box(p+Vector3(0,1.955,.09),Vector3(1.04,.10,.79),edge,.023)
 for x in [-.43,.43]:
  for z in [-.21,.38]:_cyl(p+Vector3(x,.05,z),.055,.10,edge)
 _floor_proxy(p+Vector3(0,1.,.09),Vector3(1.06,2.00,.82))

func _rug()->void:
 var p=Vector3(.25,.029,.25)
 _box(p,Vector3(1.78,.025,2.16),mats.rug,.022)
 # Woven bands and stars create a muted Soviet kilim, not a flat mat.
 for x in [-.79,.79]:
  _box(p+Vector3(x,.014,0),Vector3(.09,.006,2.08),mats.rug_cream,.002)
  _box(p+Vector3(x*.92,.014,0),Vector3(.024,.007,2.08),mats.rug_dark,.0015)
 for z in [-.98,.98]:
  _box(p+Vector3(0,.014,z),Vector3(1.67,.008,.075),mats.rug_cream,.002)
  for i in range(34):
   _box(p+Vector3((i-16.5)*.049,.005,z*1.14),Vector3(.018,.008,.095),mats.rug_cream,.0015)
 for z in [-.60,0.,.60]:
  for x in [-.39,.39]:
   _box(p+Vector3(x,.015,z),Vector3(.30,.006,.30),mats.rug_dark,.003,Vector3(0,PI*.25,0))
   _box(p+Vector3(x,.018,z),Vector3(.24,.006,.24),mats.rug_cream,.003,Vector3(0,PI*.25,0))
   _box(p+Vector3(x,.021,z),Vector3(.17,.005,.17),mats.rug_green,.002,Vector3(0,PI*.25,0))
   _box(p+Vector3(x,.024,z),Vector3(.08,.005,.08),mats.rug_dark,.002,Vector3(0,PI*.25,0))

func _window()->void:
 # Deep sill, white re-painted sash, exposed radiator cast fins and curtain rod.
 _box(Vector3(0,.89,-1.87),Vector3(1.80,.10,.36),mats.trim,.017)
 for x in [-.84,0.,.84]:
  _box(Vector3(x,1.51,-1.94),Vector3(.115,1.32,.16),mats.trim,.011)
 for y in [.93,1.74,2.15]:
  _box(Vector3(0,y,-1.94),Vector3(1.78,.085,.16),mats.trim,.012)
 for x in [-.43,.43]:
  for y in [1.32,1.95]:
   # recessed inner seam, a visible edge highlight, and hinged handle
   _box(Vector3(x-.385,y,-1.879),Vector3(.024,.34 if y>1.8 else .75,.027),mats.wood_light,.006)
  _box(Vector3(x*.11,1.43,-1.84),Vector3(.045,.15,.027),mats.gold,.008)
 _pipe(Vector3(-1.05,2.37,-1.73),Vector3(1.05,2.37,-1.73),.023,mats.bronze)
 for x in [-1.06,1.06]:
  _ellipsoid(Vector3(x,2.37,-1.73),Vector3(.075,.075,.075),mats.gold)
  _pipe(Vector3(x*.92,2.37,-1.73),Vector3(x*.92,2.37,-1.91),.018,mats.bronze)
 _curtain(-1.)
 _curtain(1.)
 for i in range(11):
  var x=(i-5)*.11
  _box(Vector3(x,.46,-1.78),Vector3(.098,.58,.15),mats.iron,.043)
  _cyl(Vector3(x,.22,-1.695),.020,.38,mats.iron,Vector3(PI*.5,0,0))
 _pipe(Vector3(-.69,.67,-1.76),Vector3(.69,.67,-1.76),.030,mats.iron)
 _pipe(Vector3(-.69,.22,-1.76),Vector3(.69,.22,-1.76),.030,mats.iron)
 for x in [-.75,.75]:
  _pipe(Vector3(x,.67,-1.78),Vector3(x,.23,-1.78),.028,mats.iron)
  _pipe(Vector3(x,.23,-1.78),Vector3(x,.10,-1.78),.026,mats.iron)
 _floor_proxy(Vector3(0,.46,-1.80),Vector3(1.56,.75,.19))

func _curtain(side:float)->void:
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(20):
  for j in range(14):
   for o in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
    var u=(i+o.x)/20.;var v=(j+o.y)/14.
    var outer=1.04
    var inner=.71+.15*sin(v*PI)
    var x=side*lerpf(outer,inner,u)
    var y=lerpf(2.35,.96,v)+.014*cos(u*TAU*5.)*v
    var z=-1.72+.043*cos(u*TAU*5.+v*.45)
    st.set_uv(Vector2(u,v))
    st.add_vertex(Vector3(x,y,z))
 st.generate_normals();st.generate_tangents()
 _piece(st.commit(),mats.curtain,Vector3.ZERO)
 for i in range(6):
  var x=side*(1.02-i*.068)
  _torus(Vector3(x,2.35,-1.73),.030,.006,mats.gold,Vector3(0,0,PI*.5))
 var hem=PackedVector3Array()
 for i in range(21):
  var u=float(i)/20.
  hem.append(Vector3(side*lerpf(1.04,.71,u),.966+.014*cos(u*TAU*5.),-1.72+.043*cos(u*TAU*5.+.45)))
 for i in range(hem.size()-1):_pipe(hem[i],hem[i+1],.008,mats.linen_edge)
 for i in range(10):
  var a=Vector3(side*lerpf(1.04,.82,float(i)/10.),1.33,-1.665+.005*sin(float(i)*PI))
  var b=Vector3(side*lerpf(1.04,.82,float(i+1)/10.),1.33,-1.665+.005*sin(float(i+1)*PI))
  _pipe(a,b,.012,mats.gold)
 _pipe(Vector3(side*.82,1.33,-1.66),Vector3(side*.80,1.20,-1.65),.010,mats.gold)
 _cyl(Vector3(side*.80,1.19,-1.65),.019,.063,mats.gold,Vector3.ZERO,.011)

func _clock()->void:
 # Real printed dial and stepped Art Deco rim; existing time hands unchanged.
 var p=Vector3(-1.46,1.86,-1.825)
 _bedroom_model("res://assets/nightshift/apartment/bedroom/bedroom_clock.glb",p,"BedroomClockAuthored")
 minute_hand=_hand(p+Vector3(0,0,.062),.148,.015,mats.dark)
 hour_hand=_hand(p+Vector3(0,0,.071),.100,.021,mats.dark)
 second_hand=_hand(p+Vector3(0,0,.082),.168,.006,mats.red)
 _cyl(p+Vector3(0,0,.090),.016,.016,mats.bronze,Vector3(PI*.5,0,0))

func _hand(pos:Vector3,length:float,width:float,mat:Material)->Node3D:
 var n=Node3D.new();n.position=pos;add_child(n)
 _box(Vector3(0,length*.4,0),Vector3(width,length,.007),mat,.002,Vector3.ZERO,n)
 return n

func update_clock(hour:float,seconds:float)->void:
 if not is_instance_valid(hour_hand):return
 hour_hand.rotation.z=-fposmod(hour/12.*TAU,TAU)
 minute_hand.rotation.z=-fposmod(hour*TAU,TAU)
 second_hand.rotation.z=-fposmod(seconds/60.*TAU,TAU)

# One immutable atlas rendered ONCE in Godot by a 2D canvas, then printed
# onto the real physical calendar face and book covers. No billboards,
# floating UI labels, per-frame atlas redraws or individual text materials.
func _setup_printed_atlas()->void:
 printed_atlas=SubViewport.new()
 printed_atlas.name="ApartmentPrintedPaper"
 printed_atlas.size=Vector2i(1024,1024)
 printed_atlas.disable_3d=true
 printed_atlas.transparent_bg=true
 add_child(printed_atlas)
 var canvas=Control.new()
 canvas.mouse_filter=Control.MOUSE_FILTER_IGNORE
 printed_atlas.add_child(canvas)
 canvas.draw.connect(func():_draw_printed_atlas(canvas))
 canvas.queue_redraw()
 if DisplayServer.get_name()=="headless":
  printed_atlas.render_target_update_mode=SubViewport.UPDATE_DISABLED
 else:
  printed_atlas.render_target_update_mode=SubViewport.UPDATE_ONCE
  # The rendering backend auto-consumes UPDATE_ONCE but its public getter
  # can retain that request. Explicitly disable after the rendered frame.
  RenderingServer.frame_post_draw.connect(_freeze_print_atlas,CONNECT_ONE_SHOT)
 print_material=StandardMaterial3D.new()
 print_material.albedo_texture=printed_atlas.get_texture()
 print_material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
 print_material.roughness=.92
 print_material.cull_mode=BaseMaterial3D.CULL_DISABLED
 print_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
 print_material.alpha_scissor_threshold=.32

func _freeze_print_atlas()->void:
 if is_instance_valid(printed_atlas):
  printed_atlas.render_target_update_mode=SubViewport.UPDATE_DISABLED

func _book_region(i:int)->Rect2:
 return Rect2(512+(i%4)*120, floori(float(i)/4.)*330, 112, 300)

func _centered_text(canvas:Control,font:Font,value:String,center:Vector2,fs:int,ink:Color)->void:
 var w=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
 canvas.draw_string(font,Vector2(center.x-w*.5,center.y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,ink)

func _draw_printed_atlas(canvas:Control)->void:
 var font:Font=ThemeDB.fallback_font
 var paper=Color("dfd0ac")
 var brown=Color("493b33")
 var red=Color("9d5346")
 canvas.draw_rect(Rect2(0,0,480,660),paper,true)
 canvas.draw_rect(Rect2(9,9,462,642),Color("b7a481"),false,5.0)
 canvas.draw_rect(Rect2(13,13,454,101),red,true)
 _centered_text(canvas,font,"ИЮНЬ",Vector2(240,83),75,Color("f4e3bf"))
 var week=["ПН","ВТ","СР","ЧТ","ПТ","СБ","ВС"]
 for i in range(7):
  var px=45.+65.*i
  _centered_text(canvas,font,week[i],Vector2(px,163),31,red if i>=5 else brown)
 canvas.draw_line(Vector2(19,181),Vector2(460,181),Color("a79573"),2.,true)
 for d in range(1,31):
  var col=(d-1)%7
  var row=floori(float(d-1)/7.)
  var x=45.+65.*col
  var y=236.+83.*row
  if d==16:canvas.draw_circle(Vector2(x,y-15.),26.,Color("b87c61"),false,3.,true)
  _centered_text(canvas,font,str(d),Vector2(x,y),48,red if col>=5 else brown)
 canvas.draw_line(Vector2(19,605),Vector2(460,605),Color("a79573"),2.,true)
 _centered_text(canvas,font,"НАСТЕННЫЙ КАЛЕНДАРЬ",Vector2(240,635),23,brown)
 for i in range(BOOK_TITLES.size()):
  var box=_book_region(i)
  canvas.draw_set_transform(box.get_center(),-PI*.5)
  var title:String=BOOK_TITLES[i]
  var fs=35 if title.length()>8 else 40
  var text_width=font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
  canvas.draw_string(font,Vector2(-text_width*.5,fs*.37),title,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color("e3cb96"))
  canvas.draw_set_transform(Vector2.ZERO)

func _printed_quad(pos:Vector3,w:float,h:float,region:Rect2,rot:Vector3)->void:
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var points=[Vector3(-w*.5,h*.5,0),Vector3(w*.5,h*.5,0),Vector3(w*.5,-h*.5,0),Vector3(-w*.5,-h*.5,0)]
 var uvs=[region.position,Vector2(region.end.x,region.position.y),region.end,Vector2(region.position.x,region.end.y)]
 for i in [0,1,2,0,2,3]:
  st.set_uv(uvs[i]/1024.)
  st.set_normal(Vector3.BACK)
  st.add_vertex(points[i])
 _piece(st.commit(),print_material,pos,rot)

func _sign(value:String,pos:Vector3,px:float,color:Color,rot:Vector3=Vector3.ZERO)->void:
 var label=Label3D.new()
 label.text=value;label.font_size=42;label.pixel_size=px/42.
 label.modulate=color;label.outline_size=0
 label.position=pos;label.rotation=rot
 label.no_depth_test=false;label.shaded=true
 add_child(label)

func _detail()->void:
 # Bedside table with drawer, enamel mug, little potted geranium and
 # space for the actual daily newspaper; wall art printed on physical backing.
 var p=Vector3(-1.75,0,1.25)
 _box(p+Vector3(0,.51,0),Vector3(.67,.065,.62),mats.bedroom_wood,.023)
 _box(p+Vector3(0,.478,0),Vector3(.65,.022,.59),mats.bedroom_edge,.010)
 for x in [-.275,.275]:
  for z in [-.24,.24]:_pipe(p+Vector3(x,.51,z),p+Vector3(x*.94,.03,z*.94),.034,mats.wood_dark)
 _box(p+Vector3(0,.39,0),Vector3(.59,.19,.52),mats.wood_dark,.017)
 _box(p+Vector3(0,.39,.273),Vector3(.55,.16,.045),mats.bedroom_edge,.015)
 _box(p+Vector3(0,.39,.299),Vector3(.49,.12,.012),mats.bedroom_panel,.007)
 _bedroom_pull(p+Vector3(0,.39,.311),.16)
 _floor_proxy(p+Vector3(0,.27,0),Vector3(.69,.56,.64))
 var mug=p+Vector3(.17,.604,.05)
 _cyl(mug,.047,.12,mats.ceramic,Vector3.ZERO,.059)
 _cyl(mug+Vector3(0,.062,0),.048,.004,mats.wood_dark)
 _torus(mug+Vector3(.055,.007,0),.041,.008,mats.ceramic,Vector3(PI*.5,0,0))
 # Left half reserved for the physical daily newspaper; ordinary books remain
 # on the bookshelf. Avoid decorative geometry intersecting the newspaper.
 _plant(Vector3(-.63,.945,-1.83),.09)
 _plant(Vector3(.63,.945,-1.83),.10)
 # Familiar paper wall calendar, printed numerals on backing.
 _box(Vector3(-2.257,1.80,-.65),Vector3(.065,.61,.43),mats.wood_dark,.012)
 _box(Vector3(-2.217,1.80,-.65),Vector3(.016,.56,.39),mats.paper,.008)
 _printed_quad(Vector3(-2.207,1.80,-.65),.385,.55,Rect2(0,0,480,660),Vector3(0,PI*.5,0))
 # Ceiling pendant (enamel shade, fabric cord, cap, warm globe).
 _cyl(Vector3(0,2.59,.05),.10,.065,mats.bronze)
 _pipe(Vector3(0,2.57,.05),Vector3(0,2.32,.05),.011,mats.dark)
 _cyl(Vector3(0,2.28,.05),.245,.19,mats.shade,Vector3.ZERO,.083)
 _ellipsoid(Vector3(0,2.167,.05),Vector3(.15,.076,.15),mats.diffuser)
 # Coat hooks/scarf by the door, light switch, power outlet.
 _box(Vector3(-.55,1.83,1.827),Vector3(.68,.16,.065),mats.wood_dark,.015)
 for x in [-.77,-.55,-.33]:
  _pipe(Vector3(x,1.83,1.80),Vector3(x,1.87,1.68),.018,mats.gold)
  _ellipsoid(Vector3(x,1.89,1.68),Vector3(.050,.050,.050),mats.gold)
 _hanging_coat(Vector3(-.75,1.43,1.71))
 _box(Vector3(-.04,1.23,1.832),Vector3(.075,.10,.022),mats.plastic,.01)
 var rocker=Node3D.new();rocker.position=Vector3(-.04,1.23,1.810);add_child(rocker)
 _box(Vector3.ZERO,Vector3(.044,.045,.023),mats.key,.006,Vector3.ZERO,rocker)
 register_switch("bedroom",rocker,rocker.position)

# Folded broad leaf silhouette with pointed tip and raised midrib.
func _leaf_mesh()->ArrayMesh:
 if mesh_cache.has("leaf"):return mesh_cache["leaf"]
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(8):
  for j in range(2):
   for off in [Vector2(0,0),Vector2(1,1),Vector2(0,1),Vector2(0,0),Vector2(1,0),Vector2(1,1)]:
    var u=(float(i)+off.x)/8.
    var side=float(j)+off.y-1.
    var width=pow(maxf(.001,sin(u*PI)),.78)*.50
    var y=.17*sin(u*PI)-.12*absf(side)*width-.16*u*u
    st.set_uv(Vector2((side+1.)*.5,u))
    st.add_vertex(Vector3(side*width,y,u))
 st.generate_normals();st.generate_tangents()
 var mesh=st.commit();mesh_cache["leaf"]=mesh
 return mesh

func _petal_mesh()->ArrayMesh:
 if mesh_cache.has("petal"):return mesh_cache["petal"]
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 # Thin cupped petal, domed centre and asymmetric rounded scallop.
 for i in range(7):
  for j in range(2):
   for off in [Vector2(0,0),Vector2(1,1),Vector2(0,1),Vector2(0,0),Vector2(1,0),Vector2(1,1)]:
    var u=(i+off.x)/7.
    var side=float(j)+off.y-1.
    var width=pow(maxf(.001,sin(u*PI)),.54)*.43
    var y=.12*sin(u*PI)+.17*side*side*width+.12*u*u
    st.set_uv(Vector2((side+1.)*.5,u))
    st.add_vertex(Vector3(side*width*(1.+.08*sin(u*PI*3.)),y,u))
 st.generate_normals()
 var mesh=st.commit();mesh_cache["petal"]=mesh
 return mesh

func _plant(p:Vector3,radius:float)->void:
 _cyl(p+Vector3(0,radius*.7,0),radius*.72,radius*1.4,mats.terracotta,Vector3.ZERO,radius)
 _torus(p+Vector3(0,radius*1.39,0),radius,.009,mats.terracotta)
 _cyl(p+Vector3(0,radius*1.36,0),radius*.90,.014,mats.earth)
 for i in range(8):
  var a=i*TAU/8.
  var stem=p+Vector3(sin(a)*radius*.48,radius*(2.4+rng.randf()),cos(a)*radius*.48)
  _pipe(p+Vector3(0,radius*1.35,0),stem,.006,mats.green)
  _piece(_leaf_mesh(),mats.foliage,stem,Vector3(-.25,a,.18),Vector3(radius*.94,radius*.85,radius*1.35))
 for i in range(4):
  var a=i*TAU/4.
  var crown=p+Vector3(sin(a)*radius*.50,radius*(3.52+.2*sin(float(i))),cos(a)*radius*.50)
  _pipe(p+Vector3(0,radius*1.35,0),crown,.005,mats.green)
  for j in range(5):
   var b=float(j)*TAU/5.+a
   _piece(_petal_mesh(),mats.petal_red if (i+j)%3!=0 else mats.petal_salmon,crown,Vector3(-.2,b,.11*sin(b)),Vector3(radius*.50,radius*.39,radius*.48))
  _ellipsoid(crown+Vector3(0,radius*.055,0),Vector3(radius*.14,radius*.08,radius*.14),mats.gold)

# Authored local prop dressing. All additions stay on furniture / wall surfaces,
# or fully inside the existing furniture collision footprints.
func _dressing()->void:
 # Woven household carpet, botanical centre pattern composed on the fabric.
 var carpet_shader=Shader.new()
 carpet_shader.code="""shader_type spatial;
 render_mode cull_disabled;
 void fragment(){
 vec2 q=abs(UV-vec2(.5));vec2 p=(UV-vec2(.5))*2.;
 float border=max(q.x,q.y);
 float diamond=abs(p.x)+abs(p.y);
 float weave=.012*sin(UV.x*240.)*cos(UV.y*190.);
 vec3 rust=vec3(.39,.17,.13);vec3 straw=vec3(.70,.53,.32);
 vec3 sage=vec3(.33,.42,.33);vec3 ink=vec3(.20,.25,.23);
 vec3 c=rust;
 c=mix(c,ink,1.-smoothstep(.535,.55,diamond));
 c=mix(c,straw,1.-smoothstep(.46,.473,diamond));
 c=mix(c,sage,1.-smoothstep(.39,.403,diamond));
 c=mix(c,straw,1.-smoothstep(.29,.303,diamond));
 c=mix(c,rust,1.-smoothstep(.19,.203,diamond));
 vec2 v=abs(p)-vec2(.40,.35);
 c=mix(c,straw,1.-smoothstep(.085,.102,length(v*vec2(1.,1.4))));
 c=mix(c,straw,smoothstep(.310,.318,border));
 vec2 z=fract(UV*vec2(15.,11.))-.5;
 vec3 motif=mix(ink,straw,1.-smoothstep(.29,.40,abs(z.x)+abs(z.y)));
 c=mix(c,motif,smoothstep(.333,.342,border));
 c=mix(c,ink,smoothstep(.375,.383,border));
 c=mix(c,straw,smoothstep(.426,.435,border));
 c=mix(c,ink,smoothstep(.46,.468,border));
 ALBEDO=c+weave;ROUGHNESS=.96;
 }"""
 var textile=ShaderMaterial.new();textile.shader=carpet_shader
 _box(Vector3(-2.272,1.57,.42),Vector3(.027,1.01,1.17),mats.rug_dark,.012)
 _box(Vector3(-2.252,1.57,.42),Vector3(.018,.976,1.134),textile,.008)
 _pipe(Vector3(-2.224,2.115,-.20),Vector3(-2.224,2.115,1.04),.015,mats.wood_dark)
 for i in range(9):
  var z=-.1+i*.13
  _torus(Vector3(-2.223,2.105,z),.022,.004,mats.bronze,Vector3(PI*.5,0,0))
 for i in range(27):
  _pipe(Vector3(-2.238,1.072,-.12+i*.041),Vector3(-2.232,1.041,-.12+i*.041),.004,mats.rug_cream)
 # A framed landscape, hand painted in UV on a physical paper insert.
 var landscape=Shader.new()
 landscape.code="""shader_type spatial;
 void fragment(){
 vec2 p=UV;
 vec3 c=mix(vec3(.83,.73,.47),vec3(.31,.53,.58),clamp(p.y*1.6,0.,1.));
 float hill=.42+.05*sin(p.x*12.)+.061*sin(p.x*6.+1.4);
 if(p.y<hill)c=vec3(.34,.48,.35);
 if(p.y<.34+.055*cos(p.x*9.))c=vec3(.49,.53,.30);
 if(p.y<.19+.03*sin(p.x*20.))c=vec3(.67,.58,.34);
 if(length((p-vec2(.76,.71))*vec2(1.,1.45))<.067)c=vec3(.96,.80,.47);
 if(abs(p.x-(.18+.017*sin(p.y*9.)))<.009&&p.y>.13&&p.y<.79)c=vec3(.80,.75,.56);
 if(abs(p.x-(.31-.011*sin(p.y*8.)))<.009&&p.y>.17&&p.y<.93)c=vec3(.84,.80,.63);
 if(length((p-vec2(.18,.76))*vec2(1.,.72))<.12)c=vec3(.43,.58,.30);
 if(length((p-vec2(.31,.89))*vec2(1.,.65))<.13)c=vec3(.42,.54,.27);
 ALBEDO=c;ROUGHNESS=.9;
 }"""
 var print_mat=ShaderMaterial.new();print_mat.shader=landscape
 var frame=Vector3(1.23,1.79,-1.827)
 _box(frame,Vector3(.45,.34,.042),mats.wood_dark,.012)
 _box(frame+Vector3(0,0,.026),Vector3(.399,.29,.015),mats.rug_cream,.006)
 _box(frame+Vector3(0,0,.035),Vector3(.348,.239,.008),print_mat,.003)
 # CRT station details: mat under mouse, leads, diskette sleeves,
 # vent grilles, contrast badge and speaker controls.
 var desk=Vector3(.02,0.,-1.42)
 _box(desk+Vector3(.15,.816,.224),Vector3(.22,.009,.17),mats.blue_enamel,.012)
 for i in range(3):
  var p=desk+Vector3(-.545,.825+i*.014,-.19+.007*i)
  _box(p,Vector3(.088,.012,.097),mats.dark,.003,Vector3(0,.08*i,0))
  _box(p+Vector3(0,.007,.012),Vector3(.082,.002,.039),mats.paper,.002,Vector3(0,.08*i,0))
  _box(p+Vector3(0,.008,-.029),Vector3(.050,.002,.026),mats.iron,.002)
 # Real white electrical outlet and braided lead on the wall under the desk.
 var socket=Vector3(.92,.31,-1.853)
 _box(socket,Vector3(.12,.12,.028),mats.cream_enamel,.012)
 for x in [-.025,.025]:_cyl(socket+Vector3(x,0,.019),.011,.010,mats.dark,Vector3(PI*.5,0,0))
 _pipe(Vector3(.90,.27,-1.826),Vector3(.91,.13,-1.82),.009,mats.rubber)
 _pipe(Vector3(.91,.13,-1.82),Vector3(.88,.09,-1.73),.009,mats.rubber)
 # Rust enamel alarm clock, pins and hour marks, beside the pillow.
 var clock=Vector3(-1.93,.64,1.00)
 _cyl(clock,.078,.047,mats.blue_enamel,Vector3(PI*.5,0,0))
 _cyl(clock+Vector3(0,0,.028),.064,.010,mats.paper,Vector3(PI*.5,0,0))
 _torus(clock+Vector3(0,0,.036),.069,.004,mats.bronze,Vector3(PI*.5,0,0))
 for dx in [-.045,.045]:
  _ellipsoid(clock+Vector3(dx,.079,0),Vector3(.059,.036,.048),mats.blue_enamel,Vector3(0,0,-signf(dx)*.4))
  _pipe(clock+Vector3(dx*.72,-.06,0),clock+Vector3(dx*1.3,-.086,.026),.008,mats.bronze)
 for i in range(12):
  var a=i*TAU/12.
  _box(clock+Vector3(sin(a)*.053,cos(a)*.053,.035),Vector3(.005,.010,.003),mats.dark,.001,Vector3(0,0,-a))
 _box(clock+Vector3(-.01,.016,.038),Vector3(.008,.045,.002),mats.dark,.001,Vector3(0,0,.5))
 _box(clock+Vector3(.016,.006,.040),Vector3(.041,.006,.002),mats.dark,.001,Vector3(0,0,.33))
 # Natural dresser top: small suitcase with handle and reinforced corners.
 var suitcase=Vector3(1.75,2.07,1.15)
 _box(suitcase,Vector3(.77,.14,.53),mats.mahogany,.035)
 _box(suitcase+Vector3(0,.06,0),Vector3(.77,.027,.53),mats.wood_light,.013)
 for x in [-.28,.28]:
  _box(suitcase+Vector3(x,.035,-.272),Vector3(.056,.10,.018),mats.gold,.006)
  _box(suitcase+Vector3(x,.073,0),Vector3(.043,.008,.52),mats.wood_dark,.002)
 _pipe(suitcase+Vector3(-.09,.025,-.278),suitcase+Vector3(-.09,.013,-.315),.012,mats.bronze)
 _pipe(suitcase+Vector3(.09,.025,-.278),suitcase+Vector3(.09,.013,-.315),.012,mats.bronze)
 _pipe(suitcase+Vector3(-.09,.013,-.315),suitcase+Vector3(.09,.013,-.315),.017,mats.dark)

func _hanging_coat(p:Vector3)->void:
 # Gravity-shaped heavy work jacket: shoulders, sleeves, seam, folded lapels.
 var main=_cloth("6b7560",Vector2(3.,4.))
 var seam=_cloth("3f4c38",Vector2.ONE)
 _pipe(p+Vector3(0,.435,-.005),p+Vector3(0,.32,-.005),.009,mats.bronze)
 _pipe(p+Vector3(0,.32,-.005),p+Vector3(-.15,.23,-.005),.013,mats.wood)
 _pipe(p+Vector3(0,.32,-.005),p+Vector3(.15,.23,-.005),.013,mats.wood)
 _pipe(p+Vector3(-.15,.23,-.005),p+Vector3(.15,.23,-.005),.009,mats.wood)
 _box(p,Vector3(.30,.54,.115),main,.052)
 _ellipsoid(p+Vector3(0,.240,.005),Vector3(.35,.15,.13),main)
 for side in [-1.,1.]:
  _ellipsoid(p+Vector3(side*.173,-.018,-.015),Vector3(.10,.51,.11),main,Vector3(0,0,-side*.30))
  _box(p+Vector3(side*.235,-.26,-.015),Vector3(.081,.075,.102),seam,.012,Vector3(0,0,-side*.30))
  _box(p+Vector3(side*.09,.205,-.068),Vector3(.105,.19,.021),seam,.009,Vector3(0,0,side*.4))
  _box(p+Vector3(side*.083,-.085,-.067),Vector3(.108,.105,.021),seam,.010)
  _box(p+Vector3(side*.083,-.046,-.081),Vector3(.108,.025,.009),main,.005)
 for i in range(4):_cyl(p+Vector3(0,.10-i*.095,-.070),.012,.013,mats.bronze,Vector3(PI*.5,0,0))
 _pipe(p+Vector3(.015,.25,-.074),p+Vector3(.015,-.24,-.074),.005,seam)

func _yard()->void:
 # Real foreground court, paving, asphalt street, opposite apartment houses.
 _box(Vector3(0,-2.14,-11.8),Vector3(58,.20,30.),mats.earth,.032)
 _box(Vector3(0,-2.012,-3.9),Vector3(54,.07,2.6),mats.sidewalk,.012)
 _box(Vector3(0,-2.045,-8.25),Vector3(58,.13,4.10),mats.street_asphalt,.018)
 _box(Vector3(0,-1.988,-11.25),Vector3(58,.07,1.78),mats.sidewalk,.012)
 for x in range(-28,29):
  _box(Vector3(x,-1.959,-6.12),Vector3(.97,.16,.22),mats.plaster,.012)
  _box(Vector3(x,-1.959,-10.38),Vector3(.97,.16,.22),mats.plaster,.012)
  _box(Vector3(x,-1.939,-11.25),Vector3(.96,.036,1.40),mats.sidewalk,.008)
  if x%2==0:
   _box(Vector3(x,-1.973,-8.24),Vector3(.73,.006,.055),mats.rug_cream,.002)
 for side in [-1.,1.]:
  _box(Vector3(side*4.8,-1.99,-5.22),Vector3(8.15,.095,.85),mats.earth,.015)
  for i in range(10):
   _box(Vector3(side*(.81+i*.77),-1.93,-4.78),Vector3(.72,.125,.10),mats.base_plaster,.008)
  for i in range(3):
   _street_tree(Vector3(side*(3.75+i*2.85),-1.91,-5.18-rng.randf_range(0.,.42)),2.42+rng.randf_range(.15,.55),i+int(side))
 # Inset windows, sills, projecting cornices, corner pilasters and balcony rails.
 _street_house(Vector3(0.,-1.98,-14.5),8.65,2,mats.face_ochre,0)
 _street_house(Vector3(-8.65,-1.98,-16.3),7.75,3,mats.face_sage,1)
 _street_house(Vector3(8.65,-1.98,-15.65),7.9,3,mats.face_cream,2)
 # Extend the actual street around both side sightlines. No empty horizon
 # from an oblique eye position by the sill; low-detail real depth behind.
 for side in [-1.,1.]:
  _distant_house(Vector3(side*16.1,-1.98,-13.6),7.25,3,mats.face_cream if side<0. else mats.face_sage)
  _distant_house(Vector3(side*22.2,-1.98,-11.8),5.35,3,mats.face_sage if side<0. else mats.face_ochre)
  _distant_house(Vector3(side*13.4,-1.98,-21.0),7.2,4,mats.face_ochre)
  _distant_house(Vector3(side*21.2,-1.98,-19.2),7.1,4,mats.face_cream)
  for i in range(3):
   var px=side*(12.0+i*4.2)
   _pipe(Vector3(px,-1.91,-8.1),Vector3(px+.09,.08,-8.1),.072,mats.street_bark)
   for j in range(3):
    _piece(_crown_mesh(j+1),mats.street_leaf[(i+j)%5],Vector3(px-.28+j*.29,.17+.18*j,-8.12+.15*j),Vector3(0,.8*j,0),Vector3(.88,1.24,.93))
 _box(Vector3(-5.3,1.1,-21.9),Vector3(10.0,6.1,2.1),mats.face_sage,.035)
 _box(Vector3(-5.3,4.24,-21.9),Vector3(10.30,.16,2.3),mats.wood_dark,.020)
 _box(Vector3(6.6,1.4,-23.1),Vector3(9.0,6.7,2.0),mats.face_cream,.032)
 _box(Vector3(6.6,4.8,-23.1),Vector3(9.2,.16,2.25),mats.wood_dark,.02)
 for i in range(5):
  _facade_window(Vector3(-8.9+i*1.78,3.10,-20.71),i+58)
  _facade_window(Vector3(3.2+i*1.68,3.65,-22.0),i+91)
 _box(Vector3(0,-1.935,-12.26),Vector3(2.1,.055,2.0),mats.sidewalk,.012)
 _street_bench(Vector3(1.4,-1.926,-4.50))
 _street_bench(Vector3(-4.3,-1.934,-11.1))
 _street_lantern(Vector3(-2.0,-1.900,-6.0),3.7)
 _street_lantern(Vector3(5.1,-1.90,-10.77),3.45)
 _street_lantern(Vector3(-7.3,-1.90,-10.77),3.7)
 _street_car(Vector3(-2.7,-1.965,-9.27))
 for i in range(7):
  _box(Vector3(2.40,-1.974,-9.75+i*.48),Vector3(.66,.004,.26),mats.trim,.002)
 for side in [-1.,1.]:
  var pos=Vector3(side*2.8,-1.93,-4.60)
  _cyl(pos+Vector3(0,.26,0),.19,.47,mats.base_plaster,Vector3.ZERO,.23)
  _torus(pos+Vector3(0,.49,0),.23,.019,mats.wood_dark)
  _cyl(pos+Vector3(0,.475,0),.192,.02,mats.earth)
  for i in range(4):
   var a=i*TAU/4.
   _ellipsoid(pos+Vector3(.11*cos(a),.58,.11*sin(a)),Vector3(.22,.18,.18),mats.street_leaf[i])
 for i in range(16):
  var x=-4.5+float(i)*.56
  if absf(x)<1.07:continue
  var p=Vector3(x,-1.84,-5.49)
  _ellipsoid(p+Vector3(0,.10,0),Vector3(.31,.32,.34),mats.street_leaf[i%5])
  for j in range(3):
   var a=j*TAU/3.+i
   var flower=p+Vector3(.105*cos(a),.25+.025*j,.105*sin(a))
   _pipe(p+Vector3(0,.04,0),flower,.007,mats.green)
   _ellipsoid(flower,Vector3(.094,.06,.094),mats.red if (i+j)%3==0 else mats.rug_cream)

func _street_house(p:Vector3,w:float,floors:int,facade:Material,id:int)->void:
 var height=2.58*float(floors)
 _box(p+Vector3(0,height*.5+0.20,-.77),Vector3(w,height+.4,1.35),facade,.035)
 _box(p+Vector3(0,.31,.06),Vector3(w+.056,.62,.20),mats.base_plaster,.025)
 _box(p+Vector3(0,.65,.16),Vector3(w+.12,.10,.36),mats.trim,.014)
 for x in [-w*.5+.11,w*.5-.11]:
  _box(p+Vector3(x,height*.53,.008),Vector3(.21,height-.60,.22),mats.face_cream,.020)
 for floor in range(floors):
  var y=1.60+floor*2.58
  _box(p+Vector3(0,y-.96,.03),Vector3(w+.06,.095,.255),mats.face_cream,.012)
  for col in range(5):
   var x=(float(col)-2.)*(w-.92)/5.
   if col==2 and floor==0 and id==0:continue
   var win=p+Vector3(x,y,.10)
   _facade_window(win,id*37+floor*11+col)
   if (col==1 or col==3) and floor>0 and (id==0 or (floor+id)%2==0):
    _balcony(win)
 _box(p+Vector3(0,height+.39,.05),Vector3(w+.19,.18,.35),mats.face_cream,.018)
 _box(p+Vector3(0,height+.57,-.76),Vector3(w+.28,.23,1.70),mats.wood_dark,.025)
 for i in range(3):
  var x=(-1+i)*w*.29
  _box(p+Vector3(x,height+.78,-.77),Vector3(.36,.31,.50),mats.brick,.024)
  _box(p+Vector3(x,height+.95,-.77),Vector3(.47,.08,.61),mats.base_plaster,.018)
 if id==0:
  var entry=p+Vector3(0,.96,.20)
  _box(entry,Vector3(1.37,1.95,.22),mats.street_shadow,.025)
  _box(entry+Vector3(0,0,.13),Vector3(1.10,1.82,.12),mats.green,.018)
  for x in [-.31,.31]:
   _box(entry+Vector3(x,.11,.203),Vector3(.46,1.33,.042),mats.wood_dark,.010)
   _box(entry+Vector3(x,.15,.228),Vector3(.35,1.10,.025),mats.wood,.012)
  for x in [-.065,.065]:_box(entry+Vector3(x,.04,.255),Vector3(.040,.20,.035),mats.gold,.007)
  _box(entry+Vector3(0,1.14,.28),Vector3(1.65,.17,.88),mats.base_plaster,.028)
  for x in [-.67,.67]:_pipe(entry+Vector3(x,.53,.24),entry+Vector3(x,1.12,.62),.023,mats.street_rail)
  _box(p+Vector3(0,.10,.43),Vector3(1.55,.18,.66),mats.base_plaster,.019)
  _box(entry+Vector3(-.87,.59,.19),Vector3(.18,.25,.026),mats.blue_enamel,.009)
  _sign("12",entry+Vector3(-.87,.59,.209),.10,Color("f1e7cf"))

# Distant facade LOD: actual recessed panels and projecting sills with
# reduced small mouldings, maintaining material-batched geometry.
func _far_panel(p:Vector3,dim:Vector3,mat:Material)->void:
 # At more than 12 m away these layered trims are sub-pixel bevels.
 # Use twelve-triangle solid panels only for this distant LOD.
 var mesh=BoxMesh.new();mesh.size=dim
 _piece(mesh,mat,p)

func _distant_house(p:Vector3,w:float,floors:int,facade:Material)->void:
 var h=2.51*float(floors)
 _box(p+Vector3(0,h*.5,-.88),Vector3(w,h,1.82),facade,.029)
 _box(p+Vector3(0,.24,.055),Vector3(w+.06,.48,.21),mats.base_plaster,.019)
 _box(p+Vector3(0,h+.05,-.88),Vector3(w+.27,.19,2.06),mats.wood_dark,.023)
 for floor in range(floors):
  _box(p+Vector3(0,.70+floor*2.51,.055),Vector3(w+.07,.079,.13),mats.face_cream,.012)
  for bay in range(4):
   var x=(float(bay)-1.5)*(w-.30)/4.
   var q=p+Vector3(x,1.44+floor*2.51,.078)
   _far_panel(q,Vector3(.79,1.14,.083),mats.trim)
   _far_panel(q+Vector3(0,0,.048),Vector3(.64,.99,.049),mats.street_glass if (bay+floor)%5!=0 else mats.house_lit)
   _far_panel(q+Vector3(0,0,.078),Vector3(.041,1.02,.049),mats.trim)
   _far_panel(q+Vector3(0,-.585,.115),Vector3(.89,.077,.20),mats.face_cream)
 # Small rooftop chimneys produce a differentiated skyline.
 for x in [-w*.32,w*.30]:
  _box(p+Vector3(x,h+.25,-.87),Vector3(.31,.36,.48),mats.brick,.020)

func _facade_window(p:Vector3,seed:int)->void:
 var panel=mats.house_lit if posmod(seed,7)==0 or posmod(seed,11)==0 else mats.street_glass
 _box(p,Vector3(.87,1.35,.105),mats.street_shadow,.013)
 _box(p+Vector3(0,0,.057),Vector3(.72,1.20,.049),panel,.012)
 for x in [-.38,.38]:
  _box(p+Vector3(x,0,.11),Vector3(.095,1.35,.095),mats.trim,.010)
 for y in [-.635,.635]:
  _box(p+Vector3(0,y,.11),Vector3(.85,.09,.095),mats.trim,.010)
 _box(p+Vector3(0,0,.11),Vector3(.051,1.20,.073),mats.trim,.008)
 _box(p+Vector3(0,.27,.11),Vector3(.74,.055,.073),mats.trim,.007)
 _box(p+Vector3(0,-.70,.22),Vector3(1.01,.114,.34),mats.face_cream,.015)
 if posmod(seed,3)==0:_box(p+Vector3(-.20,.16,.088),Vector3(.27,.98,.014),mats.fabric,.003)
 if posmod(seed,5)==0:
  _box(p+Vector3(.27,-.54,.18),Vector3(.22,.18,.16),mats.pottery,.009)
  _ellipsoid(p+Vector3(.27,-.37,.19),Vector3(.26,.26,.23),mats.street_leaf[2])

func _balcony(p:Vector3)->void:
 _box(p+Vector3(0,-.76,.48),Vector3(1.13,.14,.81),mats.base_plaster,.022)
 for x in [-.49,.49]:
  for z in [.21,.78]:_pipe(p+Vector3(x,-.69,z),p+Vector3(x,-.05,z),.022,mats.street_rail)
  _pipe(p+Vector3(x,-.05,.20),p+Vector3(x,-.05,.78),.025,mats.street_rail)
 for i in range(6):
  var x=-.42+i*.168
  _pipe(p+Vector3(x,-.68,.78),p+Vector3(x,-.06,.78),.017,mats.street_rail)
 _pipe(p+Vector3(-.53,-.05,.78),p+Vector3(.53,-.05,.78),.026,mats.street_rail)
 _pipe(p+Vector3(-.53,-.65,.78),p+Vector3(.53,-.65,.78),.021,mats.street_rail)

func _crown_vertex(u:float,v:float,seed:int)->Vector3:
 var a=u*TAU
 var b=v*PI
 var r=.50*(1.+.13*sin(3.*a+float(seed)*.66)*sin(b)+.082*cos(5.*a+2.8*b+float(seed))*sin(b))
 var y=.5*cos(b)+.048*sin(2.*a+float(seed))*sin(b)*sin(b)
 return Vector3(cos(a)*sin(b)*r,y,sin(a)*sin(b)*r)

func _crown_mesh(seed:int)->ArrayMesh:
 # Six deterministic, irregular crown meshes, broad curved silhouettes.
 var key="crown_"+str(seed)
 if mesh_cache.has(key):return mesh_cache[key]
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var ns=12
 var nr=7
 for i in range(ns):
  for j in range(nr):
   for off in [Vector2(0,0),Vector2(1,1),Vector2(1,0),Vector2(0,0),Vector2(0,1),Vector2(1,1)]:
    var u=(float(i)+off.x)/float(ns)
    var v=(float(j)+off.y)/float(nr)
    var p=_crown_vertex(u,v,seed)
    st.set_uv(Vector2(u,v))
    st.set_normal(p.normalized())
    st.add_vertex(p)
 st.generate_tangents()
 var mesh=st.commit();mesh_cache[key]=mesh
 return mesh

func _street_tree(p:Vector3,h:float,seed:int)->void:
 var top=p+Vector3(.11,h*.81,-.08)
 _pipe(p,top,.09,mats.street_bark)
 for i in range(5):
  var a=float(i)*TAU/5.+float(seed)*.82
  var limb=p+Vector3(cos(a)*h*.24,h*(.60+.045*i),sin(a)*h*.24)
  _pipe(p+Vector3(.035,h*.43,0),limb,.039,mats.street_bark)
  _pipe(limb,limb+Vector3(cos(a)*.10,h*.13,sin(a)*.10),.021,mats.street_bark)
  for j in range(3):
   var ang=a+j*2.1
   var offset=Vector3(cos(ang)*h*.115,h*.09+float(j)*h*.045,sin(ang)*h*.115)
   var clump=limb+offset
   _piece(_crown_mesh(posmod(seed+i+j,6)),mats.street_leaf[posmod(seed+i+j,5)],clump,Vector3(.09*j,a,.12),Vector3(h*.37,h*.33,h*.39))
   for k in range(5):
    var leaf_angle=ang+float(k)*TAU/5.
    var leaf_pos=clump+Vector3(sin(leaf_angle)*h*.105,h*.043*(k%3),cos(leaf_angle)*h*.105)
    _piece(_leaf_mesh(),mats.street_leaf[posmod(seed+i+j+k,5)],leaf_pos,Vector3(-.42+.18*k,leaf_angle,.3*sin(leaf_angle)),Vector3(h*.125,h*.1,h*.14))
 for j in range(3):
  var a=float(j)*TAU/3.
  _piece(_crown_mesh(posmod(seed+j+2,6)),mats.street_leaf[posmod(seed+j,5)],top+Vector3(cos(a)*h*.12,h*.10,sin(a)*h*.1),Vector3(.13*j,a,.22*j),Vector3(h*.37,h*.33,h*.40))

func _street_bench(p:Vector3)->void:
 for dx in [-.55,.55]:
  _box(p+Vector3(dx,.24,0),Vector3(.105,.47,.29),mats.base_plaster,.024)
  _pipe(p+Vector3(dx,.38,.16),p+Vector3(dx,.83,.18),.036,mats.street_rail)
 for j in range(4):
  _box(p+Vector3(0,.49,-.19+j*.105),Vector3(1.35,.047,.09),mats.wood,.012)
 for j in range(3):
  _box(p+Vector3(0,.64+j*.093,.18),Vector3(1.35,.075,.045),mats.wood,.011)

func _street_lantern(p:Vector3,h:float)->void:
 _cyl(p+Vector3(0,.18,0),.115,.36,mats.street_rail,Vector3.ZERO,.080)
 _cyl(p+Vector3(0,h*.50,0),.055,h,mats.street_rail,Vector3.ZERO,.042)
 _pipe(p+Vector3(0,h-.06,0),p+Vector3(.34,h+.05,0),.032,mats.street_rail)
 _pipe(p+Vector3(.34,h+.05,0),p+Vector3(.66,h-.035,0),.025,mats.street_rail)
 _box(p+Vector3(.74,h-.04,0),Vector3(.38,.09,.19),mats.street_rail,.025)
 _box(p+Vector3(.74,h-.095,0),Vector3(.29,.033,.15),mats.street_lit,.012)
 var practical=OmniLight3D.new()
 practical.position=p+Vector3(.74,h-.17,0)
 practical.omni_range=4.8
 practical.omni_attenuation=1.4
 practical.light_color=Color("ffc58c")
 practical.light_cull_mask=2
 practical.shadow_enabled=false
 add_child(practical);street_lights.append(practical)

func _street_car(p:Vector3)->void:
 # Compact four-door saloon viewed in profile, with modeled pillar and trim.
 _box(p+Vector3(0,.34,0),Vector3(3.57,.52,1.46),mats.car_paint,.12)
 _box(p+Vector3(0,.19,0),Vector3(3.28,.19,1.37),mats.car_tire,.052)
 _box(p+Vector3(-.07,.75,0),Vector3(1.94,.45,1.27),mats.car_windows,.11)
 _box(p+Vector3(-.10,1.005,0),Vector3(1.96,.14,1.36),mats.car_paint,.065)
 for z in [-.686,.686]:
  for x in [-.95,-.06,.85]:
   _box(p+Vector3(x,.755,z),Vector3(.065,.48,.055),mats.car_paint,.012,Vector3(0,0,-.13 if x<-.5 else (.14 if x>.5 else 0.)))
  for x in [-.46,.42]:
   _box(p+Vector3(x,.565,z),Vector3(.17,.032,.035),mats.car_trim,.007)
  _box(p+Vector3(0,.29,z),Vector3(3.30,.035,.035),mats.car_trim,.010)
  for x in [-1.10,1.13]:
   _cyl(p+Vector3(x,.30,z),.315,.17,mats.car_tire,Vector3(PI*.5,0,0))
   _cyl(p+Vector3(x,.30,z+signf(z)*.091),.208,.024,mats.car_trim,Vector3(PI*.5,0,0))
   _cyl(p+Vector3(x,.30,z+signf(z)*.108),.057,.018,mats.wood_dark,Vector3(PI*.5,0,0))
 for side in [-1.,1.]:
  _box(p+Vector3(side*1.80,.24,0),Vector3(.14,.11,1.43),mats.car_trim,.021)
  for z in [-.46,.46]:
   _box(p+Vector3(side*1.797,.46,z),Vector3(.035,.13,.22),mats.car_tail if side<0. else mats.car_glass,.014)
 _box(p+Vector3(1.80,.42,0),Vector3(.034,.12,.66),mats.street_rail,.009)

func _lighting()->void:
 var world=WorldEnvironment.new()
 environment=Environment.new()
 environment.background_mode=Environment.BG_SKY
 var sky_res=Sky.new()
 # The sky is a smooth gradient: low-frequency radiance at 64px is ample,
 # and incremental processing avoids an expensive all-at-once refresh.
 sky_res.radiance_size=Sky.RADIANCE_SIZE_64
 sky_res.process_mode=Sky.PROCESS_MODE_INCREMENTAL
 sky=ProceduralSkyMaterial.new()
 sky_res.sky_material=sky
 environment.sky=sky_res
 environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 environment.ambient_light_energy=.38
 environment.ambient_light_color=Color("e1d6c6")
 world.environment=environment
 add_child(world)
 sun=DirectionalLight3D.new()
 sun.rotation_degrees=Vector3(-39,24,-4)
 sun.light_energy=.43
 sun.shadow_enabled=false
 sun.light_cull_mask=2
 sun.directional_shadow_max_distance=13.
 add_child(sun)
 window_light=OmniLight3D.new()
 window_light.position=Vector3(.05,1.76,-1.24)
 window_light.omni_range=5.0
 window_light.omni_attenuation=1.45
 window_light.light_energy=.50
 window_light.light_color=Color("e5e9e9")
 window_light.light_cull_mask=1
 window_light.shadow_enabled=false
 add_child(window_light)
 lamp=OmniLight3D.new()
 lamp.position=Vector3(0,2.10,.10)
 lamp.omni_range=4.7
 lamp.omni_attenuation=1.5
 lamp.light_energy=.47
 lamp.light_color=Color("ffe4c5")
 lamp.light_cull_mask=1
 lamp.shadow_enabled=false
 add_child(lamp)
 # Light emerges from underneath the physical green desk shade and is
 # aimed onto the notebook/keyboard, not a global warm overlay.
 desk_lamp=SpotLight3D.new()
 desk_lamp.position=Vector3(.47,1.10,-1.655)
 desk_lamp.spot_range=1.65
 desk_lamp.spot_angle=55.
 desk_lamp.spot_attenuation=1.15
 desk_lamp.spot_angle_attenuation=1.7
 desk_lamp.light_color=Color("ffd3a7")
 desk_lamp.light_energy=.54
 desk_lamp.light_cull_mask=1
 desk_lamp.shadow_enabled=false
 add_child(desk_lamp)
 desk_lamp.look_at(Vector3(.23,.79,-1.36),Vector3.UP)

# Palette entries: top/horizon/ambient, ambient energy, sun/energy,
# bedroom window/energy, ceiling/energy, desk/energy, street and facade.
const PALETTES={
 "night":["121f39","314b6d","b9c9de",.10,"a7bddf",.23,"91b5e3",.40,"ffe5c5",.70,"ffd8ad",.66,1.18,.94],
 "dawn":["7996b0","e7c2a8","e1e0d9",.41,"f7dfc8",.65,"cbe4ef",.60,"ffe5c7",.11,"ffe0bc",.14,.28,.32],
 "day":["6b96b5","dce5e2","ede7da",.44,"fff3df",.86,"e2eff5",.55,"ffe9ca",.025,"ffe5c1",.055,0.,0.],
 "evening":["435b80","bf907f","dedbd7",.36,"f7cba2",.52,"b1cbeb",.46,"ffe1bd",.70,"ffd3a7",.59,.65,.58]
}
func set_phase(phase:String)->void:
 set_time(ApartmentTime.start_hour(phase),true)

func set_time(hour:float,force:bool=false)->void:
 if not is_instance_valid(environment):return
 current_hour=fposmod(hour,24.)
 current_phase=ApartmentTime.phase(current_hour)
 var mix:Array=ApartmentTime.palette(current_hour)
 var palette_changed:bool=mix!=current_palette
 if not force and not palette_changed:return
 current_palette=mix
 var a:Array=PALETTES[mix[0]]
 var b:Array=PALETTES[mix[1]]
 var t:float=float(mix[2])
 if palette_changed:
  sky.sky_top_color=Color(a[0]).lerp(Color(b[0]),t)
  sky.sky_horizon_color=Color(a[1]).lerp(Color(b[1]),t)
  environment.ambient_light_color=Color(a[2]).lerp(Color(b[2]),t)
  environment.ambient_light_energy=lerpf(float(a[3]),float(b[3]),t)
  sun.light_color=Color(a[4]).lerp(Color(b[4]),t)
  sun.light_energy=lerpf(float(a[5]),float(b[5]),t)
  window_light.light_color=Color(a[6]).lerp(Color(b[6]),t)
  window_light.light_energy=lerpf(float(a[7]),float(b[7]),t)
  lamp.light_color=Color(a[8]).lerp(Color(b[8]),t)
 lamp.light_energy=lerpf(float(a[9]),float(b[9]),t) if light_is_on("bedroom") else 0.
 desk_lamp.light_color=Color(a[10]).lerp(Color(b[10]),t)
 desk_lamp.light_energy=lerpf(float(a[11]),float(b[11]),t) if light_is_on("bedroom") else 0.
 var lantern_power:=lerpf(float(a[12]),float(b[12]),t)
 var window_power:=lerpf(float(a[13]),float(b[13]),t)
 lamp.shadow_enabled=false
 mats.diffuser.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED if light_is_on("bedroom") else BaseMaterial3D.SHADING_MODE_PER_PIXEL
 mats.diffuser.emission_energy_multiplier=.09 if light_is_on("bedroom") else 0.
 Entry.set_phase_mix(self,str(mix[0]),str(mix[1]),t)
 if kitchen!=null:kitchen.set_phase_mix(self,str(mix[0]),str(mix[1]),t)
 if palette_changed:
  mats.street_lit.emission_energy_multiplier=lantern_power*.72
  mats.house_lit.emission_energy_multiplier=window_power
  for practical in street_lights:
   practical.light_energy=lantern_power
   practical.visible=lantern_power>.01
  sky.ground_bottom_color=Color("494641")
  sky.ground_horizon_color=sky.sky_horizon_color

## Reusable local door and switch state. Physics animations share the existing FPS
## scene tree pause lifetime, and the hinge collision follows the actual leaf.
func _build_kitchen_door()->void:
 _build_inner_door("kitchen",Vector3(1.63,0,2.89),.88,-PI*.5,0.)

func _build_inner_door(id:String,p:Vector3,w:float,closed:float,opened:float)->void:
 var d=Node3D.new();d.name="ApartmentDoor_"+id;d.position=p;add_child(d)
 _box(Vector3(w*.5,1.055,0),Vector3(w,2.095,.075),mats.wood,.018,Vector3.ZERO,d)
 for face in [-1.,1.]:
  for y in [.55,1.55]:
   _box(Vector3(w*.5,y,face*.043),Vector3(w*.78,.82,.018),mats.wood_dark,.011,Vector3.ZERO,d)
   _box(Vector3(w*.5,y,face*.057),Vector3(w*.65,.72,.025),mats.wood_light,.013,Vector3.ZERO,d)
  _box(Vector3(w-.11,1.04,face*.061),Vector3(.075,.19,.026),mats.gold,.010,Vector3.ZERO,d)
  _cyl(Vector3(w-.11,1.08,face*.102),.025,.066,mats.bronze,Vector3(PI*.5,0,0),-1.,d)
  _box(Vector3(w-.168,1.08,face*.14),Vector3(.145,.039,.037),mats.gold,.010,Vector3.ZERO,d)
 for y in [.33,1.72]:_cyl(Vector3(.015,y,-.041),.019,.13,mats.bronze,Vector3.ZERO,-1.,d)
 var collider=AnimatableBody3D.new()
 collider.name="LeafCollision_"+id
 collider.collision_layer=LAYER;collider.collision_mask=0
 collider.sync_to_physics=false
 collider.position=Vector3(w*.5,1.055,0)
 var shape=CollisionShape3D.new();var box=BoxShape3D.new();box.size=Vector3(w,2.095,.075);shape.shape=box
 collider.add_child(shape);d.add_child(collider)
 d.rotation.y=opened
 interior_doors[id]={"pivot":d,"collider":collider,"closed":closed,"opened":opened,"open":true,"width":w,"moving":false}

func register_switch(id:String,rocker:Node3D,anchor:Vector3)->void:
 switches[id]={"rocker":rocker,"anchor":anchor,"closed_rotation":rocker.rotation}

func light_is_on(id:String)->bool:
 return bool(light_states.get(id,true))

func toggle_light(id:String)->bool:
 if not switches.has(id):return false
 light_states[id]=not light_is_on(id)
 var info:Dictionary=switches[id]
 var rocker:Node3D=info.rocker
 var r:Vector3=info.closed_rotation
 rocker.rotation=r+Vector3(.10 if light_is_on(id) else -.12,0,.10 if light_is_on(id) else -.12)
 var p=AudioStreamPlayer3D.new();p.bus=&"SFX";p.stream=switch_on if light_is_on(id) else switch_off;p.volume_db=-26.
 p.position=info.anchor;add_child(p);p.play();p.finished.connect(p.queue_free)
 set_time(current_hour,true)
 return true

func door_is_open(id:String)->bool:
 return bool(interior_doors.get(id,{}).get("open",false))

func toggle_interior_door(id:String,player:Vector3)->bool:
 if not interior_doors.has(id):return false
 var info:Dictionary=interior_doors[id]
 if bool(info.moving):return false
 var d:Node3D=info.pivot
 # Do not swing a solid leaf through a player standing in the swept sector.
 # Check both directions; permit the person to stand beside the jamb,
 # not in the hinge radius. This never introduces a hidden barrier.
 var rel:Vector3=player-d.global_position
 var planar:=Vector2(rel.x,rel.z)
 if planar.length()<float(info.width)+.19:
  var closed_dir:Vector3=Basis(Vector3.UP,float(info.closed))*Vector3.RIGHT
  var open_dir:Vector3=Basis(Vector3.UP,float(info.opened))*Vector3.RIGHT
  if planar.dot(Vector2(closed_dir.x,closed_dir.z))>-.16 and planar.dot(Vector2(open_dir.x,open_dir.z))>-.16:return false
 var next_open:=not bool(info.open)
 info.open=next_open;info.moving=true
 var p=AudioStreamPlayer3D.new();p.bus=&"SFX";p.stream=door_stream if next_open else close_stream;p.volume_db=-17.
 d.add_child(p);p.play();p.finished.connect(p.queue_free)
 var tw=d.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
 tw.tween_property(d,"rotation:y",float(info.opened if next_open else info.closed),.44)
 tw.tween_callback(func():
  info.moving=false
  if not next_open:
   var latch=AudioStreamPlayer3D.new();latch.bus=&"SFX";latch.stream=latch_stream;latch.volume_db=-17.
   d.add_child(latch);latch.play();latch.finished.connect(latch.queue_free))
 return true

func door_id_from_collider(collider:Object)->String:
 for id in interior_doors:
  if interior_doors[id].collider==collider:return str(id)
 return ""

func _mesh_layers_since(start:int,layer:int)->void:
 for i in range(start,get_child_count()):
  var n:Node=get_child(i)
  if n is MeshInstance3D:n.layers=layer
  for mi in n.find_children("*","MeshInstance3D",true,false):mi.layers=layer

func snapshot_layout()->Dictionary:
 var doors={}
 for id in interior_doors:doors[id]=bool(interior_doors[id].open)
 return {"doors":doors,"lights":light_states.duplicate(true)}

func restore_layout(state:Dictionary)->void:
 var doors:Variant=state.get("doors",{})
 var lights:Variant=state.get("lights",{})
 if doors is Dictionary:
  for id in interior_doors:
   if doors.get(id) is bool:
    var info:Dictionary=interior_doors[id]
    info.open=bool(doors[id])
    info.pivot.rotation.y=float(info.opened if info.open else info.closed)
 if lights is Dictionary:
  for id in light_states:
   if lights.get(id) is bool:light_states[id]=lights[id]
 for id in switches:
  var sw:Dictionary=switches[id]
  var r:Vector3=sw.closed_rotation
  sw.rocker.rotation=r+Vector3(.10 if light_is_on(id) else -.12,0,.10 if light_is_on(id) else -.12)
 set_time(current_hour,true)
