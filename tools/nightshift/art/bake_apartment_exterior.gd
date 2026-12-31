extends SceneTree
# Original compact apartment outside set; one car UV atlas, two vegetation
# batches using the already accepted sculpted leaf/petal authoring.
const Plant=preload("res://tools/nightshift/art/bake_foliage_geometry.gd")
const OUT="res://assets/nightshift/art/apartment_exterior/"
func _initialize()->void:_bake.call_deferred()
func _save(mesh:ArrayMesh,name:String)->void:
 var count:=mesh.surface_get_array_len(0)
 print(name," triangles=",int(count/3)," bounds=",mesh.get_aabb())
 assert(ResourceSaver.save(mesh,OUT+name+".res",ResourceSaver.FLAG_COMPRESS)==OK)
func _vegetation()->void:
 var rng:=RandomNumberGenerator.new();rng.seed=927114
 for side:float in [-1.,1.]:
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  for i in 3:
   var p:=Vector3(side*(3.75+i*2.85),-1.91,-5.30-.10*i)
   Plant._tree(st,p,2.60+.12*i,rng,40)
  for i in 3:
   var p:=Vector3(side*(12.+i*4.2),-1.91,-8.1)
   Plant._tree(st,p,2.80+.20*i,rng,19)
  for i in 8:
   var x:float=side*(1.15+.53*i)
   Plant._shrub(st,Vector3(x,-1.84,-5.48),.43+.06*sin(i*1.6),.33+.045*cos(i*1.8),3 if i%2==0 else 2,rng,true,i<4)
  Plant._shrub(st,Vector3(side*2.8,-1.93+.49,-4.60),.40,.33,3,rng,false,true)
  _save(st.commit(),"courtyard_plants_"+("west" if side<0. else "east"))
# One atlas: 0 paint, 1 glass, 2 rubber, 3 bright metal, 4 lights, 5 dark seam.
func _v(st:SurfaceTool,p:Vector3,n:Vector3,tile:int,uv:Vector2,tone:=Color.WHITE)->void:
 var col:=float(tile%3);var row:=floorf(float(tile)/3.)
 st.set_uv(Vector2((col+.07+.86*clampf(uv.x,0.,1.))/3.,(row+.07+.86*clampf(uv.y,0.,1.))/2.))
 st.set_normal(n);st.set_color(tone);st.add_vertex(p)
func _q(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,tile:int,tone:=Color.WHITE,custom_uv:Array=[])->void:
 var pts:=[a,b,c,d]
 var uv:Array=[Vector2.ZERO,Vector2(1,0),Vector2.ONE,Vector2(0,1)] if custom_uv.is_empty() else custom_uv
 var order:=[0,1,2,0,2,3]
 if (c-a).cross(b-a).dot(n)<0.:order=[0,2,1,0,3,2]
 for idx:int in order:_v(st,pts[idx],n,tile,uv[idx],tone)
# Chamfered trim follows its actual slanted surface, not floating labels.
func _rail(st:SurfaceTool,a:Vector3,b:Vector3,w:float,d:float,normal:Vector3,tile:int,tone:=Color.WHITE)->void:
 var axis:=(b-a).normalized()
 var z:=(normal-axis*normal.dot(axis)).normalized()
 if z.length_squared()<.2:z=axis.cross(Vector3.RIGHT).normalized()
 var x:=z.cross(axis).normalized()
 var h:=d*.5;var r:=w*.5;var cut:=minf(w,d)*.28
 var sec:=[Vector2(-r+cut,-h),Vector2(r-cut,-h),Vector2(r,-h+cut),Vector2(r,h-cut),Vector2(r-cut,h),Vector2(-r+cut,h),Vector2(-r,h-cut),Vector2(-r,-h+cut)]
 for i in 8:
  var j:=(i+1)%8
  var s:Vector3=x*sec[i].x+z*sec[i].y
  var q:Vector3=x*sec[j].x+z*sec[j].y
  _q(st,a+s,a+q,b+q,b+s,(s+q).normalized(),tile,tone)
  for e in [0,1]:
   var p:=a if e==0 else b
   var n:Vector3=-axis if e==0 else axis
   var pts:=[p,p+s,p+q]
   var ids:=[0,1,2] if (q).cross(s).dot(n)>0. else [0,2,1]
   for k:int in ids:_v(st,pts[k],n,tile,Vector2(.5,.5),tone)
func _belt(x:float)->float:
 var a:=absf(x)
 return .68-.16*smoothstep(1.38,1.84,a)-.035*smoothstep(.86,1.45,a)
func _width(x:float)->float:
 return .728-.105*smoothstep(1.40,1.84,absf(x))
func _arch(x:float)->float:
 var floor_h:=.17
 for wheel in [-1.12,1.12]:
  var d:float=absf(x-wheel)
  if d<.335:floor_h=maxf(floor_h,.30+sqrt(maxf(0.,.335*.335-d*d)))
 return minf(floor_h,_belt(x)-.025)
func _body(st:SurfaceTool)->void:
 # Curved sill and fender side panels following the actual wheel opening.
 var xs:Array[float]=[]
 for i in 49:xs.append(lerpf(-1.84,1.84,float(i)/48.))
 for i in xs.size()-1:
  var a:=xs[i];var b:=xs[i+1]
  var pa:=_width(a);var pb:=_width(b)
  var ya:=_belt(a);var yb:=_belt(b)
  var la:=_arch(a);var lb:=_arch(b)
  for side:float in [-1.,1.]:
   var low_a:=Vector3(a,la,side*(pa-.043))
   var low_b:=Vector3(b,lb,side*(pb-.043))
   var mid_a:=Vector3(a,lerpf(la,ya,.58),side*pa)
   var mid_b:=Vector3(b,lerpf(lb,yb,.58),side*pb)
   var top_a:=Vector3(a,ya,side*(pa-.022))
   var top_b:=Vector3(b,yb,side*(pb-.022))
   var ua:=remap(a,-1.84,1.84,.02,.98)
   var ub:=remap(b,-1.84,1.84,.02,.98)
   _q(st,low_a,low_b,mid_b,mid_a,Vector3(0,-.17,side).normalized(),0,Color("#e4e6e1"),[Vector2(ua,low_a.y/1.25),Vector2(ub,low_b.y/1.25),Vector2(ub,mid_b.y/1.25),Vector2(ua,mid_a.y/1.25)])
   _q(st,mid_a,mid_b,top_b,top_a,Vector3(0,.15,side).normalized(),0,Color.WHITE,[Vector2(ua,mid_a.y/1.25),Vector2(ub,mid_b.y/1.25),Vector2(ub,top_b.y/1.25),Vector2(ua,top_a.y/1.25)])
   _q(st,top_a,top_b,Vector3(b,yb+.027,side*pb*.62),Vector3(a,ya+.027,side*pa*.62),Vector3(0,.96,side*.26).normalized(),0,Color.WHITE,[Vector2(ua,.55),Vector2(ub,.55),Vector2(ub,.72),Vector2(ua,.72)])
  _q(st,Vector3(a,ya+.027,-pa*.62),Vector3(b,yb+.027,-pb*.62),Vector3(b,yb+.027,pb*.62),Vector3(a,ya+.027,pa*.62),Vector3.UP,0,Color.WHITE,[Vector2(remap(a,-1.84,1.84,.02,.98),.10),Vector2(remap(b,-1.84,1.84,.02,.98),.10),Vector2(remap(b,-1.84,1.84,.02,.98),.9),Vector2(remap(a,-1.84,1.84,.02,.98),.9)])
 # Curved end panels and actual lower bumpers.
 for s:float in [-1.,1.]:
  var x:=s*1.84
  var w:=_width(x)-.02
  var y:=_belt(x)
  _q(st,Vector3(x,.19,-w+.07),Vector3(x,.19,w-.07),Vector3(x,y,w),Vector3(x,y,-w),Vector3(s,0,0),0)
  _rail(st,Vector3(x+s*.018,.245,-.61),Vector3(x+s*.018,.245,.61),.106,.094,Vector3(s,0,0),3)
  _rail(st,Vector3(x+s*.062,.259,-.49),Vector3(x+s*.062,.259,.49),.029,.025,Vector3(s,0,0),5)
 # Real black inner wheel arch lip, slim line not a painted hole.
 for x:float in [-1.12,1.12]:
  for side:float in [-1.,1.]:
   for i in 12:
    var a:=lerpf(.10,PI-.10,float(i)/12.)
    var b:=lerpf(.10,PI-.10,float(i+1)/12.)
    var aa:=Vector3(x+.337*cos(a),.30+.337*sin(a),side*(_width(x+.337*cos(a))+.013))
    var bb:=Vector3(x+.337*cos(b),.30+.337*sin(b),side*(_width(x+.337*cos(b))+.013))
    _rail(st,aa,bb,.018,.012,Vector3(0,0,side),5)
func _cabin(st:SurfaceTool)->void:
 # Slant rear, softly curved roof and front windscreen. Glass inset between
 # real body-painted pillars; no opaque rectangular cabin block.
 var rear_b:=-1.05;var rear_t:=-.67;var front_t:=.40;var front_b:=.97
 var y:=.704;var top:=1.135
 var base_width:=.642;var roof_width:=.541
 for s:float in [-1.,1.]:
  var a:=Vector3(rear_b,y,s*base_width);var b:=Vector3(front_b,y,s*base_width)
  var c:=Vector3(front_t,top,s*roof_width);var d:=Vector3(rear_t,top,s*roof_width)
  _q(st,a,b,c,d,Vector3(0,.18,s).normalized(),1)
  _rail(st,a,d,.060,.038,Vector3(0,0,s),0)
  _rail(st,b,c,.060,.038,Vector3(0,0,s),0)
  _rail(st,d,c,.057,.035,Vector3(0,0,s),0)
  _rail(st,a,b,.032,.024,Vector3(0,0,s),3)
  _rail(st,Vector3(-.14,y,s*base_width+.012),Vector3(-.14,top,s*roof_width+.012),.065,.038,Vector3(0,0,s),0)
  # Door gaps and fixed chrome pulls in the actual body.
  for x:float in [-.11,.79,-.91]:
   _rail(st,Vector3(x,.29,s*(_width(x)+.006)),Vector3(x,.654,s*(_width(x)+.006)),.009,.006,Vector3(0,0,s),5)
  for x:float in [-.42,.51]:
   _rail(st,Vector3(x-.06,.598,s*(_width(x)+.004)),Vector3(x+.06,.598,s*(_width(x)+.004)),.030,.025,Vector3(0,0,s),3)
  _rail(st,Vector3(.68,.75,s*.66),Vector3(.73,.82,s*.79),.035,.030,Vector3.UP,0)
  _rail(st,Vector3(.65,.83,s*.79),Vector3(.81,.83,s*.79),.087,.052,Vector3(0,0,s),3)
 _q(st,Vector3(front_b,y,-base_width),Vector3(front_b,y,base_width),Vector3(front_t,top,roof_width),Vector3(front_t,top,-roof_width),Vector3(.75,.66,0).normalized(),1)
 _q(st,Vector3(rear_b,y,base_width),Vector3(rear_b,y,-base_width),Vector3(rear_t,top,-roof_width),Vector3(rear_t,top,roof_width),Vector3(-.75,.66,0).normalized(),1)
 for x:float in [rear_b,front_b]:
  _rail(st,Vector3(x,y,-base_width),Vector3(x,y,base_width),.036,.022,Vector3(0,1,0),3)
 for i in 6:
  var za:=lerpf(-roof_width,roof_width,float(i)/6.)
  var zb:=lerpf(-roof_width,roof_width,float(i+1)/6.)
  var ya:=top+.062*(1.-pow(za/roof_width,2.));var yb:=top+.062*(1.-pow(zb/roof_width,2.))
  _q(st,Vector3(rear_t-.025,ya,za),Vector3(front_t+.025,ya,za),Vector3(front_t+.025,yb,zb),Vector3(rear_t-.025,yb,zb),Vector3(0,1,(za+zb)*.18).normalized(),0)
func _wheel(st:SurfaceTool,x:float,side:float)->void:
 # Curved tire profile, inset metal hub and alternating stamped radial slots.
 var center:=Vector3(x,.30,side*.665)
 var rows:=[Vector2(.202,-.084),Vector2(.268,-.084),Vector2(.297,-.061),Vector2(.300,0.),Vector2(.287,.080),Vector2(.222,.098)]
 for i in 28:
  var a:=float(i)*TAU/28.;var b:=float(i+1)*TAU/28.
  var na:=Vector3(cos(a),sin(a),0.);var nb:=Vector3(cos(b),sin(b),0.)
  for j in rows.size()-1:
   var r0:Vector2=rows[j];var r1:Vector2=rows[j+1]
   var points:=[center+na*r0.x+Vector3(0,0,side*r0.y),center+nb*r0.x+Vector3(0,0,side*r0.y),center+nb*r1.x+Vector3(0,0,side*r1.y),center+na*r1.x+Vector3(0,0,side*r1.y)]
   var normal:=(na+nb+Vector3(0,0,side*.18)).normalized()
   _q(st,points[0],points[1],points[2],points[3],normal,2)
  var hub:=center+Vector3(0,0,side*.097)
  _q(st,hub+na*.215,hub+nb*.215,hub+nb*.155+Vector3(0,0,side*.018),hub+na*.155+Vector3(0,0,side*.018),Vector3(0,0,side),3)
  _q(st,hub+na*.154+Vector3(0,0,side*.018),hub+nb*.154+Vector3(0,0,side*.018),hub+nb*.057+Vector3(0,0,side*.023),hub+na*.057+Vector3(0,0,side*.023),Vector3(0,0,side),3 if i%4!=0 else 5)
  var center_cap:=hub+Vector3(0,0,side*.033)
  _q(st,hub+na*.057+Vector3(0,0,side*.023),hub+nb*.057+Vector3(0,0,side*.023),center_cap,center_cap,Vector3(0,0,side),3)
func _car()->void:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 _body(st);_cabin(st)
 for x:float in [-1.12,1.12]:
  for s:float in [-1.,1.]:_wheel(st,x,s)
 for side:float in [-1.,1.]:
  for z:float in [-.455,.455]:
   # Headlamp glass physically protrudes through a metal bezel.
   if side>0.:
    _rail(st,Vector3(1.847,.442,z-.102),Vector3(1.847,.442,z+.102),.175,.044,Vector3.RIGHT,3)
    _rail(st,Vector3(1.873,.442,z-.076),Vector3(1.873,.442,z+.076),.136,.032,Vector3.RIGHT,4)
   else:
    _rail(st,Vector3(-1.847,.412,z-.093),Vector3(-1.847,.412,z+.093),.120,.045,Vector3.LEFT,4,Color("#c04c36"))
  _rail(st,Vector3(side*1.849,.365,-.29),Vector3(side*1.849,.365,.29),.105,.024,Vector3(side,0,0),5)
  if side>0.:
   for i in 8:_rail(st,Vector3(1.869,.327,-.254+i*.072),Vector3(1.869,.396,-.254+i*.072),.012,.013,Vector3.RIGHT,3)
 st.generate_tangents()
 _save(st.commit(),"courtyard_saloon")
func _bake()->void:
 _vegetation();_car();quit()
