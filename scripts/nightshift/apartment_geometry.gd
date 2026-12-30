extends Node3D
## Authored modular bedroom set. True 3D shell, bevelled joinery, woven forms,
## batched static surfaces and separate collision proxies/interactive door.
const BASE="res://assets/nightshift/art/materials/"
const LAYER=1<<25
const DOOR_CENTER=Vector3(.56,1.07,1.82)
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
var mats={}
var batches={}
var mesh_cache={}
var rng=RandomNumberGenerator.new()
var low_quality=false

func setup(low:bool, phase:String)->void:
 low_quality=low
 rng.seed=71134
 _materials()
 _shell()
 _bed()
 _desk()
 _shelf()
 _wardrobe()
 _rug()
 _window()
 _clock()
 _detail()
 _yard()
 _finish_batches()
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

func _materials()->void:
 mats.wood=_textured("desk_chestnut","d0c7bb",Vector2(1.25,1.),.76)
 mats.wood_dark=_textured("desk_chestnut","85796c",Vector2(1.25,1.),.82)
 mats.wood_light=_textured("cabin_wall","c8b699",Vector2(1.,1.),.79)
 mats.floor=[]
 for c in ["c7bdad","b6ab9a","c1b19b","aba08b","bfb2a0"]:
  mats.floor.append(_textured("cabin_floor",c,Vector2(.95,.65),.86))
 mats.wall=_mat("e5cfac")
 var shader=Shader.new()
 shader.code="""shader_type spatial;
 render_mode cull_disabled;
 varying vec3 local_pos;
 void vertex(){local_pos=VERTEX;}
 void fragment(){
 vec2 uv=vec2(local_pos.x+local_pos.z,local_pos.y);
 vec2 p=uv*vec2(4.5,3.8);
 p.x+=.5*mod(floor(p.y),2.);
 p=fract(p)-.5;
 float blossom=1.-smoothstep(.035,.075,abs(length(p*vec2(1.,1.4))-.14));
 float leaf=1.-smoothstep(.020,.055,abs(abs(p.x)-(.16+abs(p.y)*.45)));
 leaf*=1.-smoothstep(.08,.27,abs(p.y));
 float stem=1.-smoothstep(.012,.036,abs(p.x));
 stem*=1.-smoothstep(.03,.16,abs(abs(p.y)-.26));
 float stripe=.5+.5*sin(uv.x*3.14159*9.);
 vec3 paper=mix(vec3(.36,.325,.255),vec3(.53,.49,.39),.55+.16*stripe);
 ALBEDO=mix(paper,vec3(.235,.29,.20),clamp(leaf*.26+stem*.13+blossom*.22,0.,.23));
 ROUGHNESS=.92;
 }"""
 mats.wall=ShaderMaterial.new()
 mats.wall.shader=shader
 mats.ceiling=_mat("c7c1af",.94)
 mats.trim=_mat("c9c4b1",.81)
 mats.plaster=_textured("concrete","ddd0ba",Vector2(1.5,1.5),.85)
 mats.brick=_textured("brick","d8afa0",Vector2(3,3),.85)
 mats.fabric=_cloth("c4b59c",Vector2(2.,2.))
 mats.blanket=_cloth("697e68",Vector2(2.,2.))
 mats.quilt=_cloth("a97456",Vector2(1.8,2.4))
 mats.curtain=_cloth("d7c7a6",Vector2(2.,3.))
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
 mats.paper=_textured("paper","e7dbb2",Vector2.ONE,.86)
 mats.book=[]
 for c in ["925343","9b8054","66806a","426c73","695449","b3a68a","754b5c","786d58"]:
  mats.book.append(_cloth(c,Vector2.ONE,.84))
 mats.foliage=_textured("foliage","92aa68",Vector2.ONE,.96)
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
 # Small stationary contact shadow decals support mobile GL without
 # expensive competing hard shadowmaps. The alpha is radially feathered.
 var sh=Shader.new()
 sh.code="""shader_type spatial;
 render_mode unshaded,cull_disabled,depth_draw_never,blend_mix;
 void fragment(){
 vec2 d=(UV-vec2(.5))*2.;
 float e=1.-smoothstep(.15,1.,mix(length(d),max(abs(d.x),abs(d.y)),.42));
 ALBEDO=vec3(.085,.075,.065);
 ALPHA=e*.30+pow(e,3.)*.085;
 }"""
 var m=ShaderMaterial.new();m.shader=sh
 for bounds in [
  Vector4(-1.65,-.21,1.32,2.29),
  Vector4(.02,-1.42,1.55,.86),
  Vector4(.18,-.64,.65,.66),
  Vector4(1.94,-.84,.69,1.19),
  Vector4(1.75,1.22,1.17,.92),
  Vector4(-1.75,1.25,.78,.74)]:
  var pl=PlaneMesh.new();pl.size=Vector2(bounds.z,bounds.w)
  var mi=MeshInstance3D.new();mi.mesh=pl;mi.material_override=m
  mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  mi.position=Vector3(bounds.x,.047 if absf(bounds.x-.18)<.01 else .028,bounds.y);add_child(mi)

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
 _wall(Vector3(-2.35,1.32,0),Vector3(.12,2.64,3.92))
 _wall(Vector3(2.35,1.32,0),Vector3(.12,2.64,3.92))
 _wall(Vector3(-1.60,1.32,-1.96),Vector3(1.52,2.64,.18))
 _wall(Vector3(1.60,1.32,-1.96),Vector3(1.52,2.64,.18))
 _wall(Vector3(0,.435,-1.96),Vector3(1.70,.87,.18))
 _wall(Vector3(0,2.40,-1.96),Vector3(1.70,.48,.18))
 # uninterrupted south wall and a separate frame/hinged door
 _wall(Vector3(-1.13,1.32,1.95),Vector3(2.44,2.64,.16))
 _wall(Vector3(1.72,1.32,1.95),Vector3(1.28,2.64,.16))
 _wall(Vector3(.56,2.42,1.95),Vector3(.94,.44,.16))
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
 _box(Vector3(.56,.008,2.25),Vector3(1.10,.04,.68),mats.wood_dark,.006)
 _box(Vector3(.56,1.34,2.79),Vector3(1.20,2.68,.17),mats.plaster,.010)
 for x in [-.04,1.16]:
  _box(Vector3(x,1.34,2.32),Vector3(.12,2.68,.85),mats.plaster,.010)
 _box(Vector3(.56,2.65,2.30),Vector3(1.20,.12,.90),mats.ceiling,.010)
 door_pivot=Node3D.new()
 door_pivot.position=Vector3(.13,0,1.90)
 add_child(door_pivot)
 _box(Vector3(.43,1.06,0),Vector3(.86,2.10,.075),mats.wood,.018,Vector3.ZERO,door_pivot)
 for y in [.55,1.55]:
  _box(Vector3(.43,y,-.041),Vector3(.63,.82,.018),mats.wood_dark,.01,Vector3.ZERO,door_pivot)
  _box(Vector3(.43,y,-.055),Vector3(.54,.73,.027),mats.wood,.013,Vector3.ZERO,door_pivot)
  for dx in [.11,.75]:
   _box(Vector3(dx,y,-.066),Vector3(.045,.86,.025),mats.wood_light,.008,Vector3.ZERO,door_pivot)
  for dy in [-.42,.42]:
   _box(Vector3(.43,y+dy,-.067),Vector3(.67,.043,.025),mats.wood_light,.008,Vector3.ZERO,door_pivot)
 _box(Vector3(.74,1.02,-.066),Vector3(.075,.19,.026),mats.gold,.012,Vector3.ZERO,door_pivot)
 _cyl(Vector3(.74,1.075,-.11),.027,.070,mats.bronze,Vector3(PI*.5,0,0),-1.,door_pivot)
 _box(Vector3(.68,1.075,-.15),Vector3(.15,.040,.035),mats.gold,.012,Vector3.ZERO,door_pivot)
 for y in [.33,1.72]:_cyl(Vector3(.01,y,-.032),.019,.13,mats.bronze,Vector3.ZERO,-1.,door_pivot)
 _floor_proxy(Vector3(.56,1.06,1.91),Vector3(.88,2.14,.12))

func _wall(pos:Vector3,dim:Vector3)->void:
 _box(pos,dim,mats.wall,.012)
 _floor_proxy(pos,dim)

func _bed()->void:
 var x=-1.65
 var z=-.21
 # Side rail, headboard with panel + posts, turned legs and mattress piping.
 _box(Vector3(x,.35,z),Vector3(1.14,.25,2.11),mats.wood,.032)
 _box(Vector3(x,.53,z),Vector3(1.09,.23,2.02),mats.linen,.085)
 for dx in [-.48,.48]:
  for dz in [-.94,.94]:
   _cyl(Vector3(x+dx,.18,z+dz),.065,.36,mats.wood_dark,Vector3.ZERO,.05)
 for dz in [-1.025,1.025]:
  var head=dz<0.
  var ht=.72 if head else .35
  var cy=.45+ht*.5
  _box(Vector3(x,cy,z+dz),Vector3(1.15,ht,.09),mats.wood,.025)
  _box(Vector3(x,cy,z+dz+( .052 if head else -.052)),Vector3(.96,ht*.72,.025),mats.wood_dark,.014)
  _box(Vector3(x,cy,z+dz+(.068 if head else -.068)),Vector3(.85,ht*.58,.017),mats.wood_light,.013)
  for dx in [-.56,.56]:
   _cyl(Vector3(x+dx,cy,z+dz),.052,ht+.08,mats.wood_dark)
   _ellipsoid(Vector3(x+dx,cy+ht*.53,z+dz),Vector3(.12,.13,.12),mats.wood)
 # quilt overlaps mattress and drapes at edge. Low amplitude wavy folds.
 _quilt(Vector3(x,.665,z+.26),1.11,1.55,mats.quilt)
 _box(Vector3(x,.665,z-.72),Vector3(.79,.18,.43),mats.linen,.08,Vector3(0,.035,.01))
 # Pillow seam lies flush around the compressed end, never a floating edge.
 _box(Vector3(x,.665,z-.513),Vector3(.68,.012,.014),mats.linen_edge,.004)
 _box(Vector3(x,.705,z-.34),Vector3(.99,.10,.27),mats.blanket,.035)
 _box(Vector3(x,.737,z-.239),Vector3(.93,.034,.055),mats.blanket,.014)
 _box(Vector3(x,.645,z-.217),Vector3(.94,.036,.035),mats.quilt_edge,.010)
 for dx in [-.44,.44]:
  _box(Vector3(x+dx,.54,z+.27),Vector3(.07,.20,1.55),mats.quilt,.025)
 _floor_proxy(Vector3(x,.46,z),Vector3(1.18,.92,2.18))

func _quilt(pos:Vector3,width:float,length:float,mat:Material)->void:
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(25):
  for j in range(36):
   for c in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
    var u=(i+c.x)/25.;var v=(j+c.y)/36.
    var padded=.033*pow(sin(u*PI*5.),2.)*pow(sin(v*PI*6.),2.)
    var fold=.008*sin(u*TAU*2.7+v*.85)+.007*cos(v*TAU*2.4+u*1.9)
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

func _desk()->void:
 var c=Vector3(.02,0.,-1.42)
 _box(c+Vector3(0,.758,0),Vector3(1.48,.105,.71),mats.wood,.026)
 _box(c+Vector3(0,.697,.342),Vector3(1.40,.054,.045),mats.wood_light,.009)
 _box(c+Vector3(0,.64,-.25),Vector3(1.24,.15,.035),mats.wood_dark,.01)
 for x in [-.64,.64]:
  _box(c+Vector3(x,.395,0),Vector3(.105,.69,.58),mats.wood_dark,.018)
  _box(c+Vector3(x,.05,.22),Vector3(.14,.075,.115),mats.wood,.014)
 _box(c+Vector3(.39,.43,0),Vector3(.40,.58,.64),mats.wood,.022)
 for y in [.19,.38,.57]:
  _box(c+Vector3(.39,y,.332),Vector3(.37,.16,.045),mats.wood_light,.016)
  _handle(c+Vector3(.39,y,.366),.16)
 _floor_proxy(c+Vector3(0,.40,0),Vector3(1.44,.81,.70))
 # Beige late-Soviet CRT station, monitor moulding, vents, LEDs, keys.
 var p=c+Vector3(-.25,.80,.0)
 _box(p+Vector3(0,.045,-.005),Vector3(.43,.090,.35),mats.plastic,.03)
 _cyl(p+Vector3(0,.12,-.02),.135,.085,mats.plastic)
 _box(p+Vector3(0,.34,-.03),Vector3(.56,.43,.40),mats.plastic,.055)
 _box(p+Vector3(0,.34,-.235),Vector3(.46,.35,.15),mats.plastic,.045)
 _box(p+Vector3(0,.36,.175),Vector3(.455,.34,.06),mats.rubber,.035)
 _box(p+Vector3(0,.36,.208),Vector3(.404,.289,.039),mats.screen,.041)
 for i in range(5):
  _box(p+Vector3(.286,.40-i*.035,-.08),Vector3(.012,.012,.20),mats.rubber,.003)
 for i in range(4):
  _cyl(p+Vector3(.115+i*.045,.155,.19),.008,.012,mats.dark,Vector3(PI*.5,0,0))
 _cyl(p+Vector3(.216,.16,.19),.007,.014,mats.green,Vector3(PI*.5,0,0))
 _sign("БМ-ЭВМ",p+Vector3(-.155,.155,.197),.009,mats.dark.albedo_color)
 _sign("СИСТЕМА\nГОТОВА",p+Vector3(-.015,.37,.231),.020,Color("bedcaa"))
 # keyboard base and individual divided key rows, numpad and spacebar
 var k=c+Vector3(-.24,.816,.216)
 _box(k,Vector3(.50,.047,.18),mats.plastic,.020,Vector3(-.10,0,0))
 for j in range(4):
  for i in range(13):
   _box(k+Vector3((i-6)*.033,.032+(3-j)*.003,(j-1.5)*.034),Vector3(.028,.014,.026),mats.key,.0035)
 _box(k+Vector3(-.069,.037,.075),Vector3(.19,.012,.026),mats.key,.003)
 _ellipsoid(c+Vector3(.151,.831,.225),Vector3(.073,.075,.124),mats.plastic)
 _box(c+Vector3(.151,.866,.225),Vector3(.006,.004,.060),mats.rubber,.001)
 _box(c+Vector3(.44,.94,-.08),Vector3(.26,.26,.38),mats.plastic,.028)
 for y in [.89,.95,1.01]:_box(c+Vector3(.44,y,.116),Vector3(.21,.024,.016),mats.rubber,.004)
 _cyl(c+Vector3(.515,.868,.121),.013,.018,mats.green,Vector3(PI*.5,0,0))
 # Desk lamp: cast round base, bent neck and enamel shade.
 var l=c+Vector3(.48,.79,-.205)
 _cyl(l+Vector3(0,.019,0),.115,.037,mats.green)
 _pipe(l+Vector3(0,.02,0),l+Vector3(0,.29,0),.014,mats.bronze)
 _pipe(l+Vector3(0,.29,0),l+Vector3(-.13,.37,0),.014,mats.bronze)
 _cyl(l+Vector3(-.15,.34,0),.145,.132,mats.green,Vector3(0,0,-.15),.066)
 _ellipsoid(l+Vector3(-.15,.271,0),Vector3(.09,.045,.09),mats.diffuser)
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
 _box(chair+Vector3(0,.455,0),Vector3(.46,.095,.46),mats.red,.035)
 for x in [-.19,.19]:
  for z in [-.18,.18]:
   _pipe(chair+Vector3(x,.43,z),chair+Vector3(x*1.1,.035,z*1.12),.030,mats.wood_dark)
  _pipe(chair+Vector3(x,.45,.19),chair+Vector3(x,.94,.26),.028,mats.wood_dark)
 _box(chair+Vector3(0,.815,.245),Vector3(.45,.24,.055),mats.wood,.026)
 _box(chair+Vector3(0,.815,.210),Vector3(.37,.16,.034),mats.red,.018)
 _floor_proxy(chair+Vector3(0,.42,0),Vector3(.46,.84,.48))

func _handle(pos:Vector3,width:float)->void:
 _box(pos+Vector3(-width*.45,0,0),Vector3(.032,.024,.037),mats.bronze,.006)
 _box(pos+Vector3(width*.45,0,0),Vector3(.032,.024,.037),mats.bronze,.006)
 _box(pos+Vector3(0,0,.025),Vector3(width,.032,.024),mats.gold,.010)

func _shelf()->void:
 # Shelves face into the room from the right, with book spines modeled
 # individually and page block exposed between the front/back covers.
 var p=Vector3(1.98,0.,-.84)
 _box(p+Vector3(.19,1.055,0),Vector3(.075,2.12,1.05),mats.wood_dark,.013)
 for z in [-.50,.50]:
  _box(p+Vector3(-.018,1.05,z),Vector3(.52,2.15,.085),mats.wood,.018)
  _box(p+Vector3(-.284,1.05,z),Vector3(.036,2.13,.11),mats.wood_light,.009)
 for y in [.11,.65,1.11,1.56,2.06]:
  _box(p+Vector3(-.012,y,0),Vector3(.51,.078,1.08),mats.wood_light,.012)
 for row in range(3):
  var base=[.69,1.15,1.60][row]
  var z=-.405
  for i in range(10):
   var w=rng.randf_range(.047,.084)
   var h=rng.randf_range(.24,.39)
   var zc=z+w*.5
   var book=mats.book[(i+row*3)%mats.book.size()]
   _box(p+Vector3(-.11,base+h*.5,zc),Vector3(.31,h,w),book,.012)
   _box(p+Vector3(-.12,base+h-.012,zc),Vector3(.277,.013,w*.78),mats.paper,.003)
   for line in [.095,h-.065]:
    _box(p+Vector3(-.269,base+line,zc),Vector3(.008,.010,w*.81),mats.gold,.002)
   if (i+row)%3==0:
    _box(p+Vector3(-.272,base+h*.52,zc),Vector3(.008,.12,w*.57),mats.paper,.004)
   z+=w+.010
   if z>.39:break
 _box(p+Vector3(-.255,.35,0),Vector3(.05,.46,.91),mats.wood,.02)
 for z in [-.235,.235]:
  _box(p+Vector3(-.286,.35,z),Vector3(.017,.34,.39),mats.wood_dark,.01)
  _box(p+Vector3(-.30,.35,z),Vector3(.018,.28,.33),mats.wood_light,.008)
  _cyl(p+Vector3(-.325,.35,z*.52),.029,.035,mats.gold,Vector3(0,0,PI*.5))
 _floor_proxy(p+Vector3(-.024,1.08,0),Vector3(.48,2.16,1.08))

func _wardrobe()->void:
 var p=Vector3(1.75,0.,1.13)
 _box(p+Vector3(0,.99,.09),Vector3(1.04,1.91,.74),mats.wood_dark,.032)
 for x in [-.53,.53]:
  _box(p+Vector3(x,.99,.09),Vector3(.105,1.91,.77),mats.wood,.022)
 _box(p+Vector3(0,.105,-.30),Vector3(1.02,.13,.09),mats.wood_light,.015)
 for x in [-.24,.24]:
  _box(p+Vector3(x,1.01,-.30),Vector3(.455,1.76,.10),mats.wood,.025)
  _box(p+Vector3(x,1.01,-.36),Vector3(.37,1.56,.035),mats.wood_dark,.012)
  _box(p+Vector3(x,1.01,-.384),Vector3(.31,1.48,.022),mats.wood_light,.010)
  _box(p+Vector3(x*.22,1.04,-.415),Vector3(.035,.14,.05),mats.gold,.012)
 _box(p+Vector3(0,1.955,.09),Vector3(1.04,.10,.79),mats.wood,.023)
 for x in [-.43,.43]:
  for z in [-.21,.38]:_cyl(p+Vector3(x,.05,z),.055,.10,mats.wood_dark)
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
    var outer=1.02
    var inner=.60+.12*sin(v*PI)
    var x=side*lerpf(outer,inner,u)
    var y=lerpf(2.35,.96,v)+.014*cos(u*TAU*5.)*v
    var z=-1.72+.038*cos(u*TAU*5.+v*.45)
    st.set_uv(Vector2(u,v))
    st.add_vertex(Vector3(x,y,z))
 st.generate_normals();st.generate_tangents()
 _piece(st.commit(),mats.curtain,Vector3.ZERO)
 for i in range(6):
  var x=side*(1.02-i*.084)
  _torus(Vector3(x,2.35,-1.73),.030,.006,mats.gold,Vector3(0,0,PI*.5))

func _clock()->void:
 # Bakelite wall clock, true dial and rotating hands, visible from bed and desk.
 var p=Vector3(-1.46,1.86,-1.825)
 _cyl(p,.225,.064,mats.wood_dark,Vector3(PI*.5,0,0))
 _cyl(p+Vector3(0,0,.037),.198,.022,mats.paper,Vector3(PI*.5,0,0))
 _torus(p+Vector3(0,0,.05),.206,.013,mats.gold,Vector3(PI*.5,0,0))
 for i in range(12):
  var a=i*TAU/12.
  var c=Vector3(sin(a)*.169,cos(a)*.169,.052)
  _box(p+c,Vector3(.013,.031,.007),mats.dark,.002,Vector3(0,0,-a))
  if i%3==0:_sign(str(12 if i==0 else i),p+Vector3(sin(a)*.128,cos(a)*.128,.058),.022,Color("463631"))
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

func _sign(value:String,pos:Vector3,px:float,color:Color,rot:Vector3=Vector3.ZERO)->void:
 var label=Label3D.new()
 label.text=value;label.font_size=42;label.pixel_size=px/42.
 label.modulate=color;label.outline_size=0
 label.position=pos;label.rotation=rot
 label.no_depth_test=false;label.shaded=true
 add_child(label)

func _detail()->void:
 # Bedside table with drawer, enamel mug, little potted geranium and
 # folded paper stack; wall art printed on physical backing.
 var p=Vector3(-1.75,0,1.25)
 _box(p+Vector3(0,.51,0),Vector3(.67,.065,.62),mats.wood,.023)
 for x in [-.275,.275]:
  for z in [-.24,.24]:_pipe(p+Vector3(x,.51,z),p+Vector3(x*.94,.03,z*.94),.034,mats.wood_dark)
 _box(p+Vector3(0,.39,0),Vector3(.59,.19,.52),mats.wood_dark,.017)
 _box(p+Vector3(0,.39,.273),Vector3(.55,.16,.045),mats.wood_light,.015)
 _handle(p+Vector3(0,.39,.306),.16)
 _floor_proxy(p+Vector3(0,.27,0),Vector3(.69,.56,.64))
 var mug=p+Vector3(.17,.604,.05)
 _cyl(mug,.047,.12,mats.ceramic,Vector3.ZERO,.059)
 _cyl(mug+Vector3(0,.062,0),.048,.004,mats.wood_dark)
 _torus(mug+Vector3(.055,.007,0),.041,.008,mats.ceramic,Vector3(PI*.5,0,0))
 for i in range(3):
  _box(p+Vector3(-.17,.557+.025*i,-.04),Vector3(.22,.025,.32),mats.book[(i+3)%mats.book.size()],.009,Vector3(0,.12*i,0))
  _box(p+Vector3(-.16,.557+.025*i,.120),Vector3(.20,.015,.008),mats.paper,.003)
 _plant(Vector3(-.63,.945,-1.83),.09)
 _plant(Vector3(.63,.945,-1.83),.10)
 # Familiar paper wall calendar, printed numerals on backing.
 _box(Vector3(-2.257,1.80,-.65),Vector3(.065,.61,.43),mats.wood_dark,.012)
 _box(Vector3(-2.217,1.80,-.65),Vector3(.016,.56,.39),mats.paper,.008)
 _box(Vector3(-2.202,2.01,-.65),Vector3(.008,.11,.38),mats.red,.005)
 _sign("ИЮНЬ",Vector3(-2.194,2.008,-.65),.032,Color("f2ddba"),Vector3(0,PI*.5,0))
 _sign("ПН ВТ СР ЧТ ПТ СБ ВС\n 1  2  3  4  5  6  7\n 8  9 10 11 12 13 14\n15 16 17 18 19 20 21\n22 23 24 25 26 27 28\n29 30",Vector3(-2.192,1.80,-.65),.019,Color("554737"),Vector3(0,PI*.5,0))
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
 _box(Vector3(-.75,1.47,1.74),Vector3(.16,.64,.12),mats.green,.052,Vector3(.05,0,-.08))
 _box(Vector3(-.04,1.23,1.832),Vector3(.075,.10,.022),mats.plastic,.01)
 _box(Vector3(-.04,1.23,1.816),Vector3(.044,.045,.016),mats.key,.006)

func _plant(p:Vector3,radius:float)->void:
 _cyl(p+Vector3(0,radius*.7,0),radius*.72,radius*1.4,mats.terracotta,Vector3.ZERO,radius)
 _torus(p+Vector3(0,radius*1.39,0),radius,.009,mats.terracotta)
 _cyl(p+Vector3(0,radius*1.36,0),radius*.90,.014,mats.earth)
 for i in range(8):
  var a=i*TAU/8.
  var stem=p+Vector3(sin(a)*radius*.8,radius*(2.5+rng.randf()),cos(a)*radius*.8)
  _pipe(p+Vector3(0,radius*1.35,0),stem,.008,mats.green)
  _ellipsoid(stem,Vector3(radius*.84,radius*.34,radius*1.55),mats.foliage,Vector3(.45,a,.35))
 for i in range(5):
  var a=i*TAU/5.
  _ellipsoid(p+Vector3(sin(a)*radius*.52,radius*3.6,cos(a)*radius*.52),Vector3(radius*.65,radius*.48,radius*.65),mats.red)

func _yard()->void:
 # Actual exterior parallax visible through the window. No backdrop image.
 _box(Vector3(0,-2.05,-6.9),Vector3(16,.15,10.),mats.earth,.035)
 _box(Vector3(0,-1.95,-5.7),Vector3(14,.05,1.6),mats.plaster,.010)
 for i in range(8):
  _box(Vector3(-6.+i*1.5,-1.90,-5.70),Vector3(1.42,.06,1.55),mats.plaster,.018)
 for side in [-1.,1.]:
  var x=side*4.2
  _box(Vector3(x,1.5,-9.6),Vector3(3.35,6.85,1.8),mats.brick,.05)
  for row in range(3):
   for col in range(3):
    var win=Vector3(x+(col-1)*.92,.1+row*2.15,-8.67)
    _box(win,Vector3(.63,.86,.055),mats.glass,.008)
    for dx in [-.34,.34]:_box(win+Vector3(dx,0,.05),Vector3(.065,.98,.08),mats.trim,.007)
    for dy in [-.468,.468]:_box(win+Vector3(0,dy,.05),Vector3(.75,.064,.09),mats.trim,.007)
    _box(win+Vector3(0,0,.073),Vector3(.057,.9,.07),mats.trim,.006)
  _box(Vector3(x,4.97,-9.55),Vector3(3.65,.23,2.05),mats.wood_dark,.025)
 for i in range(5):
  var x=-3.9+i*1.95
  var z=-6.7+sin(i*2.)*.46
  _cyl(Vector3(x,-.95,z),.105,2.,mats.wood_dark,Vector3(0,0,.035),.075)
  for limb in range(4):
   var a=limb*TAU/4.+i
   _ellipsoid(Vector3(x+cos(a)*.42,.6+sin(limb)*.17,z+sin(a)*.42),Vector3(1.55,1.7,1.55),mats.foliage if limb%2==0 else mats.leaf2)
 _pipe(Vector3(-1.85,-1.87,-5.2),Vector3(-1.85,.54,-5.2),.055,mats.iron)
 _pipe(Vector3(-1.85,.54,-5.2),Vector3(-1.45,.54,-5.2),.035,mats.iron)
 _box(Vector3(-1.36,.52,-5.2),Vector3(.34,.14,.18),mats.gold,.028)
 _ellipsoid(Vector3(-1.36,.43,-5.2),Vector3(.22,.09,.13),mats.diffuser)

func _lighting()->void:
 var world=WorldEnvironment.new()
 environment=Environment.new()
 environment.background_mode=Environment.BG_SKY
 var sky_res=Sky.new()
 sky=ProceduralSkyMaterial.new()
 sky_res.sky_material=sky
 environment.sky=sky_res
 environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 environment.ambient_light_energy=.38
 environment.ambient_light_color=Color("e1d6c6")
 world.environment=environment
 add_child(world)
 sun=DirectionalLight3D.new()
 sun.rotation_degrees=Vector3(-27,151,-4)
 sun.light_energy=.43
 sun.shadow_enabled=false
 sun.directional_shadow_max_distance=13.
 add_child(sun)
 window_light=OmniLight3D.new()
 window_light.position=Vector3(.05,1.86,-1.59)
 window_light.omni_range=5.0
 window_light.omni_attenuation=1.45
 window_light.light_energy=.60
 window_light.light_color=Color("e9deca")
 window_light.shadow_enabled=false
 add_child(window_light)
 lamp=OmniLight3D.new()
 lamp.position=Vector3(0,2.10,.10)
 lamp.omni_range=4.7
 lamp.omni_attenuation=1.5
 lamp.light_energy=.37
 lamp.light_color=Color("ffe2b4")
 lamp.shadow_enabled=false
 add_child(lamp)
 # Light emerges from underneath the physical green desk shade and is
 # aimed onto the notebook/keyboard, not a global warm overlay.
 desk_lamp=SpotLight3D.new()
 desk_lamp.position=Vector3(.35,.995,-1.62)
 desk_lamp.spot_range=1.65
 desk_lamp.spot_angle=55.
 desk_lamp.spot_attenuation=1.15
 desk_lamp.spot_angle_attenuation=1.7
 desk_lamp.light_color=Color("ffd3a7")
 desk_lamp.light_energy=.36
 desk_lamp.shadow_enabled=false
 add_child(desk_lamp)
 desk_lamp.look_at(Vector3(.23,.79,-1.36),Vector3.UP)

func set_phase(phase:String)->void:
 if not is_instance_valid(environment):return
 match phase:
  "night":
   sky.sky_top_color=Color("101c35");sky.sky_horizon_color=Color("263a57")
   environment.ambient_light_color=Color("c0c5d0");environment.ambient_light_energy=.30
   sun.light_color=Color("9fb5cf");sun.light_energy=.040
   window_light.light_color=Color("92b4df");window_light.light_energy=.31
   lamp.light_color=Color("ffe0b9");lamp.light_energy=.31
   desk_lamp.light_color=Color("ffd3a2");desk_lamp.light_energy=.42
  "dawn":
   sky.sky_top_color=Color("7996b0");sky.sky_horizon_color=Color("e7c2a8")
   environment.ambient_light_color=Color("d8d5cc");environment.ambient_light_energy=.46
   sun.light_color=Color("f7dfc8");sun.light_energy=.32
   window_light.light_color=Color("d4e0df");window_light.light_energy=.65
   lamp.light_color=Color("ffe5c7");lamp.light_energy=.11
   desk_lamp.light_color=Color("ffe0bc");desk_lamp.light_energy=.13
  "day":
   sky.sky_top_color=Color("6b96b5");sky.sky_horizon_color=Color("dce5e2")
   environment.ambient_light_color=Color("dfded5");environment.ambient_light_energy=.50
   sun.light_color=Color("fff3df");sun.light_energy=.50
   window_light.light_color=Color("e8ede7");window_light.light_energy=.78
   lamp.light_color=Color("ffe9ca");lamp.light_energy=.025
   desk_lamp.light_color=Color("ffe5c1");desk_lamp.light_energy=.055
  _:
   sky.sky_top_color=Color("324766");sky.sky_horizon_color=Color("b17f73")
   environment.ambient_light_color=Color("d5d3cf");environment.ambient_light_energy=.41
   sun.light_color=Color("e5c4aa");sun.light_energy=.15
   window_light.light_color=Color("a7bdd7");window_light.light_energy=.29
   lamp.light_color=Color("ffe1bd");lamp.light_energy=.30
   desk_lamp.light_color=Color("ffd3a7");desk_lamp.light_energy=.36
 sky.ground_bottom_color=Color("494641")
 sky.ground_horizon_color=sky.sky_horizon_color
