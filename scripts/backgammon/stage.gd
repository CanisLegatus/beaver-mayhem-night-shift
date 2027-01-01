extends Node3D
const MeshFactory=preload("res://scripts/systems/scene_mesh_factory.gd")
const Picking=preload("res://scripts/systems/tabletop_interaction.gd")
const NightJoinery=preload("res://scripts/nightshift/art/minigames_ui/joinery.gd")
const R=preload("res://scripts/backgammon/rules.gd")
var camera:Camera3D
var markers:Array[MeshInstance3D]=[]
var checkers:Array=[]
var die_nodes:Array[Node3D]=[]
var material_white:StandardMaterial3D
var material_black:StandardMaterial3D
var m_select:StandardMaterial3D
var m_dest:StandardMaterial3D
var m_source:StandardMaterial3D
var mesh_checker:ArrayMesh
const BASE:=0.22
const OFF_X:=6.72

func _mat(c:Color,rough:=0.65)->StandardMaterial3D:
 return MeshFactory.material(c,rough)
func _node(parent:Node3D,mesh:Mesh,at:Vector3,m:Material)->MeshInstance3D:
 return MeshFactory.mesh_instance(parent,mesh,at,m)
func _box(parent:Node3D,at:Vector3,extent:Vector3,m:Material)->MeshInstance3D:
 var mesh:=NightJoinery.block(extent);return _node(parent,mesh,at,m)
func _lathe(profile:Array)->ArrayMesh:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var n:=40
 for i in n:
  var a:=TAU*i/n;var b:=TAU*(i+1)/n
  for j in profile.size()-1:
   var p:Vector2=profile[j];var q:Vector2=profile[j+1]
   var vertices:=[Vector3(cos(a)*p.x,p.y,sin(a)*p.x),Vector3(cos(b)*p.x,p.y,sin(b)*p.x),Vector3(cos(b)*q.x,q.y,sin(b)*q.x),Vector3(cos(a)*q.x,q.y,sin(a)*q.x)]
   for k in [0,2,1,0,3,2]:
    var v:Vector3=vertices[k]
    var theta:float=a if k in [0,3] else b
    var delta:Vector2=q-p
    st.set_normal(Vector3(cos(theta)*delta.y,-delta.x,sin(theta)*delta.y).normalized())
    st.set_uv(Vector2(.5+v.x/.8,.5+v.z/.8));st.add_vertex(v)
 return st.commit()
func point_x(p:int)->float:
 var slot:=11-p if p<12 else p-12
 return (float(slot)-5.5)*.88+(-.37 if slot<6 else .37)
func point_pos(p:int,count:=0,player:=1)->Vector3:
 if p==R.BAR:
  return Vector3(0,BASE+.08+float(count/5)*.18,(1.0 if player==1 else -1.0)*(.62+float(count%5)*.52))
 if p==R.OFF:
  return Vector3(OFF_X,BASE+.08+float(count/5)*.18,(1.0 if player==1 else -1.0)*(.75+float(count%5)*.64))
 var row:=1.0 if p<12 else -1.0
 return Vector3(point_x(p),BASE+.09+floorf(float(count)/5.0)*.18,row*(3.52-float(count%5)*.69))
func _triangle(x:float,row:float,m:Material)->void:
 m.cull_mode=BaseMaterial3D.CULL_DISABLED
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var vs:=[Vector3(x-.42,BASE+.007,row*3.93),Vector3(x+.42,BASE+.007,row*3.93),Vector3(x,BASE+.007,row*.43)]
 for i in ([0,1,2] if row>0 else [0,2,1]):
  st.set_normal(Vector3.UP);st.add_vertex(vs[i])
 var node:=_node(self,st.commit(),Vector3.ZERO,m);node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func _disc(parent:Node3D,at:Vector3,radius:float,height:float,m:Material)->MeshInstance3D:
 var mesh:=CylinderMesh.new();mesh.top_radius=radius;mesh.bottom_radius=radius;mesh.height=height;mesh.radial_segments=24
 return _node(parent,mesh,at,m)
func _pip(face:Node3D,n:int,m:Material)->void:
 var positions:Array=[]
 if n%2==1:positions.append(Vector2.ZERO)
 if n>=2:positions.append_array([Vector2(-1,-1),Vector2(1,1)])
 if n>=4:positions.append_array([Vector2(-1,1),Vector2(1,-1)])
 if n==6:positions.append_array([Vector2(-1,0),Vector2(1,0)])
 for v in positions:_disc(face,Vector3(v.x*.14,.283,v.y*.14),.065,.016,m)
func _facet(st:SurfaceTool,points:Array,normal:Vector3)->void:
 for i in range(1,points.size()-1):
  for j in [0,i,i+1]:
   st.set_normal(normal.normalized());st.add_vertex(points[j])
func _die_mesh()->ArrayMesh:
 # True chamfered cube: six inset faces, twelve beveled edge strips,
 # and eight corner facets. Pips are separate inlaid 3D geometry.
 var h:=.27;var a:=.231
 var axes:=[Vector3.RIGHT,Vector3.UP,Vector3.BACK]
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in 3:
  var n:Vector3=axes[i];var u:Vector3=axes[(i+1)%3];var v:Vector3=axes[(i+2)%3]
  for sign_n in [-1,1]:
   var c:Vector3=n*sign_n*h
   _facet(st,[c-u*a-v*a,c+u*a-v*a,c+u*a+v*a,c-u*a+v*a],n*sign_n)
 for i in 3:
  for j in range(i+1,3):
   var k:=3-i-j
   var u:Vector3=axes[i];var v:Vector3=axes[j];var w:Vector3=axes[k]
   for su in [-1,1]:
    for sv in [-1,1]:
     var c:Vector3=u*su*h+v*sv*a;var d:Vector3=u*su*a+v*sv*h
     _facet(st,[c-w*a,c+w*a,d+w*a,d-w*a],u*su+v*sv)
 for sx in [-1,1]:
  for sy in [-1,1]:
   for sz in [-1,1]:
    var n:=Vector3(sx,sy,sz)
    _facet(st,[Vector3(sx*h,sy*a,sz*a),Vector3(sx*a,sy*h,sz*a),Vector3(sx*a,sy*a,sz*h)],n)
 return st.commit()
func _dice(position_at:Vector3)->Node3D:
 var die:=Node3D.new();add_child(die);die.position=position_at
 var ivory:=_mat(Color("#f4e3bd"),.33);var dot:=_mat(Color("#2c2019"),.52)
 ivory.cull_mode=BaseMaterial3D.CULL_DISABLED
 _node(die,_die_mesh(),Vector3.ZERO,ivory)
 var faces=[Vector3(0,0,0),Vector3(0,0,-PI/2),Vector3(PI/2,0,0),Vector3(-PI/2,0,0),Vector3(0,0,PI/2),Vector3(PI,0,0)]
 for i in 6:
  var face:=Node3D.new();die.add_child(face);face.rotation=faces[i];_pip(face,i+1,dot)
 return die
func orient_die(die:Node3D,n:int)->void:
 var orientations=[Vector3.ZERO,Vector3(0,0,PI/2),Vector3(-PI/2,0,0),Vector3(PI/2,0,0),Vector3(0,0,-PI/2),Vector3(PI,0,0)]
 die.rotation=orientations[clampi(n-1,0,5)]
func build()->void:
 var world:=WorldEnvironment.new();world.environment=Environment.new()
 world.environment.background_mode=Environment.BG_COLOR;world.environment.background_color=Color("#151b1c")
 world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 world.environment.ambient_light_color=Color("#b9b8a1");world.environment.ambient_light_energy=.52
 add_child(world)
 var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-56,-35,0);light.light_color=Color("#ffddae");light.light_energy=1.18;light.shadow_enabled=true;add_child(light)
 var fill:=OmniLight3D.new();fill.position=Vector3(5,6,6);fill.light_color=Color("#a3c6d6");fill.light_energy=.45;fill.omni_range=19;add_child(fill)
 camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=10.4;camera.keep_aspect=Camera3D.KEEP_HEIGHT
 add_child(camera);camera.position=Vector3(.38,15.2,3.8);camera.look_at(Vector3(.38,0,0),Vector3.UP);camera.current=true
 var wood:=NightJoinery.finish(&"lacquered_wood",Color("#bda98f"),.87);wood.uv1_scale=Vector3(1.7,1.7,1.0)
 var dark_wood:=NightJoinery.finish(&"old_wood",Color("#806d60"),.9)
 var inlay:=_mat(Color("#eac18a"),.7);var burgundy:=_mat(Color("#623035"),.76);var cream:=_mat(Color("#c0bba0"),.78)
 var brass:=_mat(Color("#b88a46"),.34);brass.metallic=.55
 var table:=NightJoinery.finish(&"old_wood",Color("#917c6d"),.95);table.uv1_scale=Vector3(4,4,1)
 _box(self,Vector3(0,-.7,0),Vector3(24,.9,16),table)
 _box(self,Vector3(.4,.02,0),Vector3(14.55,.37,8.64),dark_wood)
 # Two inlaid board leaves, raised rims and a real center spine.
 for x in [-2.97,2.97]:
  _box(self,Vector3(x,.18,0),Vector3(5.5,.08,7.88),wood)
  for z in [-4.06,4.06]:
   _box(self,Vector3(x,.27,z),Vector3(5.53,.32,.23),dark_wood)
   _box(self,Vector3(x,.445,z),Vector3(5.45,.035,.15),inlay)
 _box(self,Vector3(0,.27,0),Vector3(.58,.42,8.31),dark_wood)
 for x in [-5.86,5.86,7.48]:
  _box(self,Vector3(x,.27,0),Vector3(.23,.36,8.30),dark_wood)
  _box(self,Vector3(x,.465,0),Vector3(.12,.03,8.20),inlay)
 _box(self,Vector3(6.67,.18,0),Vector3(1.36,.08,7.88),wood)
 _box(self,Vector3(6.67,.24,0),Vector3(1.36,.24,.14),dark_wood)
 for z in [-4.06,4.06]:
  _box(self,Vector3(6.67,.27,z),Vector3(1.36,.3,.23),dark_wood)
 for z in [-2.53,2.53]:
  _box(self,Vector3(0,.51,z),Vector3(.47,.055,.29),brass)
  for x in [-.15,.15]:_disc(self,Vector3(x,.55,z),.055,.024,dark_wood)
 for p in 24:_triangle(point_x(p),1.0 if p<12 else -1.0,burgundy if p%2==0 else cream)
 material_white=_mat(Color("#f6e1bb"),.32);material_black=_mat(Color("#351f20"),.32)
 material_white.cull_mode=BaseMaterial3D.CULL_DISABLED;material_black.cull_mode=BaseMaterial3D.CULL_DISABLED
 mesh_checker=_lathe([Vector2(0,-.09),Vector2(.31,-.09),Vector2(.35,-.055),Vector2(.35,.035),Vector2(.31,.075),Vector2(.26,.08),Vector2(.24,.055),Vector2(0,.055)])
 for p in [1,-1]:
  var chips:Array=[]
  for i in 15:
   var piece:=_node(self,mesh_checker,Vector3.ZERO,material_white if p==1 else material_black)
   var ring:=_disc(piece,Vector3(0,.075,0),.237,.012,_mat(Color("#b79871") if p==1 else Color("#71483c"),.4))
   ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   chips.append(piece)
  checkers.append(chips)
 m_select=_mat(Color("#eabc5d"),.9);m_dest=_mat(Color("#69bf91"),.9);m_source=_mat(Color("#e3b58a"),.9)
 for m in [m_select,m_dest,m_source]:
  m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.albedo_color.a=.77
 for p in 26:
  var marker:=_disc(self,point_pos(p,0,1)+Vector3(0,.16 if p==R.BAR else -.075,0),.39,.015,m_source)
  marker.visible=false;marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;markers.append(marker)
 die_nodes=[_dice(Vector3(-2.18,.53,.0)),_dice(Vector3(2.18,.53,0))]
 for d in die_nodes:d.visible=false

func sync(s:Dictionary,rolled:Array,legal:Array,selected:int,animate_source:=-1,animate_dest:=-1,side:=1)->void:
 for side_index in 2:
  var p:=1 if side_index==0 else -1
  var placements:Array[Vector3]=[]
  for j in 24:
   for i in maxi(0,s.points[j]*p):placements.append(point_pos(j,i,p))
  for i in s.bar[side_index]:placements.append(point_pos(R.BAR,i,p))
  for i in s.off[side_index]:placements.append(point_pos(R.OFF,i,p))
  if placements.size()!=15:continue
  # Preserve as many stationary checker objects as possible; animate only transferred pieces.
  var remaining:Array=placements.duplicate();var displaced:Array=[]
  for piece:MeshInstance3D in checkers[side_index]:
   var idx:=remaining.find(piece.position)
   if idx>=0:remaining.remove_at(idx)
   else:displaced.append(piece)
  for i in displaced.size():
   var piece:MeshInstance3D=displaced[i];var target:Vector3=remaining[i]
   if animate_source>=0:
    var tween:=create_tween();tween.tween_property(piece,"position",Vector3(target.x,target.y+.35,target.z),.14).set_trans(Tween.TRANS_SINE)
    tween.tween_property(piece,"position",target,.13)
   else:piece.position=target
 for marker in markers:marker.visible=false
 for m in legal:
  var idx:int=m[0] if selected<0 else m[1]
  if selected>=0 and m[0]!=selected:continue
  markers[idx].visible=true;markers[idx].material_override=m_source if selected<0 else m_dest
 if selected>=0:
  markers[selected].visible=true;markers[selected].material_override=m_select
 for i in 2:
  die_nodes[i].visible=rolled.size()==2
  if rolled.size()==2:orient_die(die_nodes[i],rolled[i])
func fit(viewport_size:Vector2)->void:
 if viewport_size.y>0:camera.size=maxf(9.55,15.8/(viewport_size.x/viewport_size.y))
func pick_at(screen:Vector2)->int:
 var hit=Picking.plane_point(camera,screen,Transform3D.IDENTITY,BASE)
 if hit==null:return -1
 var p:Vector3=hit
 if absf(p.z)>4.12:return -1
 if p.x>5.99 and p.x<7.5:return R.OFF
 if absf(p.x)<.38:return R.BAR
 if p.z>-.25 and p.z<.25:return -1
 var row:=0 if p.z>0 else 12
 var best:=-1;var dist:=.48
 for i in range(row,row+12):
  var d:=absf(p.x-point_x(i))
  if d<dist:dist=d;best=i
 return best
