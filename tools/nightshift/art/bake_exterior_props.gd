extends SceneTree
# Offline-only authored metal skin and three body-distinct refuse shapes.
# All meshes have exact metre scale; original collider and grip remain public.
const SACK=preload("res://assets/jobs/guard/yard-ground-sack.glb")
const OUT="res://assets/nightshift/art/props/exterior/"
func _initialize()->void:_bake.call_deferred()

func _save(mesh:ArrayMesh,name:String)->void:
 var count:=mesh.surface_get_array_len(0)
 var indices:=mesh.surface_get_array_index_len(0)
 print(name," triangles=",int((indices if indices>0 else count)/3)," vertices=",count," bounds=",mesh.get_aabb())
 assert(ResourceSaver.save(mesh,OUT+name+".res",ResourceSaver.FLAG_COMPRESS)==OK)

func _sacks()->void:
 var obj:=SACK.instantiate()
 var skin:=obj as MeshInstance3D
 if skin==null:skin=obj.find_children("*","MeshInstance3D",true,false)[0]
 var original:Mesh=skin.mesh
 for id:int in 3:
  var arrays:=original.surface_get_arrays(0)
  var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX].duplicate()
  for i in vertices.size():
   var p:=vertices[i]
   # Position-dependent deformation of the authored, sealed bag shell.
   # Not a uniform scale: weighted lower body bulges, shoulder creases and
   # asymmetry change independently; neck/top/ground/grip are untouched.
   var y:=clampf(p.y/.44,0.,1.)
   var belly:=sin(PI*y)*smoothstep(.0,.13,y)*(1.-smoothstep(.83,1.,y))
   var a:=atan2(p.z,p.x-.025)
   var broad:=.105*cos(a*3.+id*1.7)+.043*sin(5.*a-id*.81+y*6.)
   var sx:float=[1.06,.93,1.10][id];var sz:float=[.95,1.06,.92][id]
   var offset:float=[.012,-.018,.006][id]
   p.x=(p.x-.025)*(1.+belly*(sx-1.+broad))+.025+offset*belly
   p.z=p.z*(1.+belly*(sz-1.+broad))+.012*sin(a+float(id))*belly
   p.y+=belly*[.010,-.026,-.008][id]+.007*cos(a*4.+id)*belly
   vertices[i]=p
  arrays[Mesh.ARRAY_VERTEX]=vertices
  var temp:=ArrayMesh.new();temp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  var st:=SurfaceTool.new();st.create_from(temp,0);st.generate_normals();st.generate_tangents()
  _save(st.commit(),"refuse_"+str(id))
 obj.free()

# Metal skip surfacing. One UV/PBR atlas and one draw, including all rails and
# reinforcement. Per-vertex baked curvature tint and gently bowed panels.
# Origin coincides with original hopper at (3.94,0,-13.30).
func _vert(st:SurfaceTool,p:Vector3,n:Vector3,c:Color,uv:Vector2,steel:bool)->void:
 st.set_normal(n);st.set_color(c)
 st.set_uv(Vector2(.035+.93*clampf(uv.x,0.,1.),(.535 if steel else .035)+.43*clampf(uv.y,0.,1.)))
 st.add_vertex(p)
func _quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,co:Color,steel:bool,uv_a:=Vector2.ZERO,uv_b:=Vector2(1,0),uv_c:=Vector2.ONE,uv_d:=Vector2(0,1))->void:
 var points:=[a,b,c,d]
 var uv:=[uv_a,uv_b,uv_c,uv_d]
 var order:=[0,1,2,0,2,3]
 if (c-a).cross(b-a).dot(n)<0.:order=[0,2,1,0,3,2]
 for idx:int in order:_vert(st,points[idx],n,co,uv[idx],steel)

# Convex chamfered section extruded along any slope: eight flats, real
# perimeter bevels rather than a stack of visible boxes.
func _rail(st:SurfaceTool,a:Vector3,b:Vector3,width:float,depth:float,norm:Vector3,co:Color,steel:bool)->void:
 var axis:=(b-a).normalized()
 var z:=(norm-axis*norm.dot(axis)).normalized()
 if z.length_squared()<.2:z=axis.cross(Vector3.RIGHT).normalized()
 var x:=z.cross(axis).normalized()
 var cut:=minf(width,depth)*.24
 var w:=width*.5;var h:=depth*.5
 var section:Array[Vector2]=[Vector2(-w+cut,-h),Vector2(w-cut,-h),Vector2(w,-h+cut),Vector2(w,h-cut),Vector2(w-cut,h),Vector2(-w+cut,h),Vector2(-w,h-cut),Vector2(-w,-h+cut)]
 for i in 8:
  var j:=(i+1)%8
  var s:=x*section[i].x+z*section[i].y
  var q:=x*section[j].x+z*section[j].y
  var nor:=(s+q).normalized()
  _quad(st,a+s,a+q,b+q,b+s,nor,co.lightened(.11*maxf(0.,nor.y)),steel)
  # Small cap triangles keep closed ends, especially the lifting ears.
  for end in [0,1]:
   var p:=a if end==0 else b
   var normal:=-axis if end==0 else axis
   var tri:Array[Vector3]=[p,p+s,p+q]
   if (tri[2]-tri[0]).cross(tri[1]-tri[0]).dot(normal)<0.:
    var t:Vector3=tri[1];tri[1]=tri[2];tri[2]=t
   for v:Vector3 in tri:_vert(st,v,normal,co,Vector2(.5,.5),steel)

func _panel(st:SurfaceTool,side:int,inside:bool)->void:
 var longitudinal:=side<2
 var sign_:= -1. if side%2==0 else 1.
 var color:=Color("#e4c9ad") if not inside else Color("#aaa69b")
 # A strip subdivided in length and height; slight stamped curvature keeps
 # the material highlights broad and intentional. Outer skin is 8 mm from
 # original surface, inner skin 7 mm towards the hopper void.
 for yi in 5:
  for xi in 10:
   var y0:=float(yi)/5.;var y1:=float(yi+1)/5.
   var x0:=-1.+float(xi)/5.;var x1:=-1.+float(xi+1)/5.
   var pts:Array[Vector3]=[]
   for uv:Vector2 in [Vector2(x0,y0),Vector2(x1,y0),Vector2(x1,y1),Vector2(x0,y1)]:
    var t:=uv.y
    var y:=lerpf(.155,1.039,t)
    var ex:=lerpf(.744,.984,t);var ez:=lerpf(.504,.704,t)
    if inside:
     ex-=lerpf(.048,.067,t);ez-=lerpf(.035,.067,t);y=maxf(y,.216)
    var belly:=.006*sin(PI*t)*sin((uv.x+1.)*PI*2.)*(0. if inside else 1.)
    pts.append(Vector3(uv.x*ex,y,sign_*(ez+belly)) if longitudinal else Vector3(sign_*(ex+belly),y,uv.x*ez))
   var n:=Vector3(0.,-.22,sign_).normalized() if longitudinal else Vector3(sign_,-.27,0.).normalized()
   if inside:n=-n
   var shade:=color.darkened(.16*(1.-(y0+y1)*.5)+.055*absf((x0+x1)*.5))
   _quad(st,pts[0],pts[1],pts[2],pts[3],n,shade,inside,Vector2((x0+1.)*.5,y0),Vector2((x1+1.)*.5,y0),Vector2((x1+1.)*.5,y1),Vector2((x0+1.)*.5,y1))

func _skip()->void:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var metal:=Color("#bdb9ac")
 var paint:=Color("#d9c0a3")
 for i in 4:
  _panel(st,i,false);_panel(st,i,true)
 # Open rectangular rim and floor remain visibly hollow. Continuous
 # rounded rail, rather than a dark, thin knife edge.
 for s in [-1,1]:
  _rail(st,Vector3(-1.005,1.039,.723*s),Vector3(1.005,1.039,.723*s),.060,.064,Vector3(0,0,s),metal,true)
  _rail(st,Vector3(1.004*s,1.039,-.723),Vector3(1.004*s,1.039,.723),.060,.064,Vector3(s,0,0),metal,true)
  # Sloped formed reinforcements on BOTH long walls. Individual top and
  # bottom weld plates give thickness and believable fabricated joints.
  for x in [-.66,-.33,0.,.33,.66]:
   _rail(st,Vector3(x*.78,.204,s*.526),Vector3(x,.992,s*.707),.075,.046,Vector3(0,0,s),paint,false)
   _rail(st,Vector3(x-.045,.973,s*.731),Vector3(x+.045,.973,s*.731),.035,.013,Vector3(0,0,s),metal,true)
  for z in [-.40,.0,.40]:
   _rail(st,Vector3(s*.754,.207,z*.72),Vector3(s*.995,.992,z),.075,.046,Vector3(s,0,0),paint,false)
  _rail(st,Vector3(-.72,.143,s*.498),Vector3(.72,.143,s*.498),.055,.067,Vector3(0,0,s),metal,true)
  # Fabrication marks: two raised forklift/lifting tabs on each end.
  for z in [-.44,.44]:
   var x:float=s*.996
   _rail(st,Vector3(x,.83,z-.055),Vector3(x,.93,z-.055),.035,.024,Vector3(s,0,0),metal,true)
   _rail(st,Vector3(x,.93,z-.055),Vector3(x,.93,z+.055),.035,.024,Vector3(s,0,0),metal,true)
   _rail(st,Vector3(x,.93,z+.055),Vector3(x,.83,z+.055),.035,.024,Vector3(s,0,0),metal,true)
 # The original tub stands on two recessed steel skids at x=±.63.
 # Refinish the actual runner envelope, closing the visible lower support
 # rather than changing the ground/collision shape.
 for x:float in [-.63,.63]:
  _rail(st,Vector3(x,.096,-.448),Vector3(x,.096,.448),.133,.176,Vector3.UP,metal,true)
  for side:float in [-1.,1.]:
   _rail(st,Vector3(x,.108,.43*side),Vector3(x,.149,.505*side),.133,.053,Vector3.UP,metal,true)
 _quad(st,Vector3(-.70,.218,-.47),Vector3(-.70,.218,.47),Vector3(.70,.218,.47),Vector3(.70,.218,-.47),Vector3.UP,Color("#767875"),true)
 st.generate_tangents()
 _save(st.commit(),"depot_skip")

func _bake()->void:
 _sacks()
 _skip()
 quit()
