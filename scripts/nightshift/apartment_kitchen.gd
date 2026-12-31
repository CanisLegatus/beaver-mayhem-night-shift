extends RefCounted
## Compact late-Soviet kitchen, constructed in world space with the apartment's
## existing material batching and static collision layer. No independent controls.
## Bounds x=1.65..5.10, z=2.03..5.65, floor y=.02. Open west doorway.
static func build(h:Node3D)->void:
 var m:Dictionary=h.mats
 # Resolved bevel geometry, efficient mobile curve tessellation confined to this room.
 var original_quality:bool=h.low_quality
 h.low_quality=true
 m.kitchen_wall=m.wall # existing floral printed wallpaper, continuous art language
 m.kitchen_sage=h._facade_paint("a5b3a0")
 m.kitchen_cabinet=h._facade_paint("b7bcab")
 m.kitchen_cabinet_edge=h._facade_paint("d1d1b7")
 m.kitchen_counter=h._textured("concrete","af9c87",Vector2(2.,2.),.67)
 m.kitchen_tile=h._mat("ded8c4",.62)
 m.kitchen_tile_blue=h._mat("a6b8ad",.63)
 m.kitchen_tile_cream=h._mat("e5d7b6",.65)
 m.kitchen_grout=h._mat("827d6a",.95)
 m.kitchen_white=h._mat("e0d9c3",.39,.08)
 m.kitchen_steel=h._textured("steel","c8c3ad",Vector2.ONE,.42,.55)
 m.kitchen_steel_dark=h._mat("6c706c",.52,.47)
 m.kitchen_green=h._mat("819882",.44,.12)
 m.kitchen_blue=h._mat("4e7881",.45,.08)
 m.kitchen_red=h._mat("9e5b47",.48,.08)
 m.kitchen_glaze=h._mat("c7bca0",.39,.06)
 m.kitchen_diffuser=m.diffuser.duplicate()
 m.kitchen_curtain=h._cloth("dfd0b1",Vector2(2.,2.))
 m.kitchen_curtain.cull_mode=BaseMaterial3D.CULL_DISABLED
 m.kitchen_towel=h._cloth("bb705b",Vector2(3.,4.))
 m.kitchen_towel.cull_mode=BaseMaterial3D.CULL_DISABLED
 m.kitchen_curtain_print=_weave_shader()
 m.kitchen_lino=_lino_shader()
 m.kitchen_tile_field=_tile_shader()
 _shell(h,m)
 _window(h,m)
 _cabinet_run(h,m)
 _stove(h,m)
 _sink(h,m)
 _fridge(h,m)
 _table(h,m)
 _dresser(h,m)
 _details(h,m)
 _lighting(h,m)
 h.low_quality=original_quality

static func _lino_shader()->ShaderMaterial:
 var sh=Shader.new()
 sh.code="""shader_type spatial;
 varying vec3 local_pos;
 void vertex(){local_pos=VERTEX;}
 void fragment(){
 vec2 p=local_pos.xz*4.25;
 vec2 b=floor(p); vec2 q=fract(p);
 float alt=mod(b.x+b.y,2.);
 float edge=min(min(q.x,q.y),min(1.-q.x,1.-q.y));
 float cut=1.-smoothstep(.012,.035,edge);
 float sc=sin(p.x*7.+sin(p.y*5.))*cos(p.y*5.2);
 float spot=sin(p.x*23.+p.y*47.)*cos(p.y*15.);
 vec3 tan=mix(vec3(.58,.47,.32),vec3(.70,.61,.43),.5+.15*sc);
 vec3 green=mix(vec3(.43,.48,.35),vec3(.56,.59,.43),.62+.13*sc);
 vec3 base=mix(tan,green,alt*.58);
 ALBEDO=mix(base,vec3(.41,.36,.25),cut*.34)+.009*spot;
 ROUGHNESS=.89;
 }"""
 var m=ShaderMaterial.new();m.shader=sh;return m

static func _tile_shader()->ShaderMaterial:
 var sh=Shader.new()
 sh.code="""shader_type spatial;
 varying vec3 local_pos;
 void vertex(){local_pos=VERTEX;}
 void fragment(){
 vec2 p=vec2(local_pos.x-local_pos.z,local_pos.y)*5.5;
 vec2 q=fract(p);vec2 b=floor(p);
 float edge=min(min(q.x,q.y),min(1.-q.x,1.-q.y));
 float grout=1.-smoothstep(.019,.046,edge);
 float bevel=smoothstep(.04,.085,edge);
 float tone=sin(b.x*13.+b.y*18.)*.032;
 float border=1.-step(.25,abs(p.y-7.5));
 float mottled=.010*sin(p.x*17.+p.y*23.);
 vec3 a=mix(vec3(.55,.65,.59),vec3(.82,.77,.64),.8-border*.45);
 ALBEDO=mix(a+tone+mottled,vec3(.46,.45,.37),grout*.89)+.03*(1.-bevel)*(1.-grout);
 ROUGHNESS=mix(.56,.94,grout);
 }"""
 var m=ShaderMaterial.new();m.shader=sh;return m

static func _weave_shader()->ShaderMaterial:
 var sh=Shader.new()
 sh.code="""shader_type spatial;
 render_mode cull_disabled;
 void fragment(){
 vec2 p=UV*vec2(4.,6.);
 vec2 q=fract(p)-.5;
 float stitch=1.-smoothstep(.020,.070,abs(q.x));
 float stripe=1.-smoothstep(.06,.11,abs(q.y));
 float flower=1.-smoothstep(.15,.22,length(q));
 float star=flower*(.5+.5*cos(atan(q.y,q.x)*5.));
 vec3 base=vec3(.84,.77,.59);
 ALBEDO=mix(base,vec3(.54,.65,.51),stitch*.32+stripe*.18)+vec3(.08,-.08,-.06)*star;
 ROUGHNESS=.95;
 }"""
 var m=ShaderMaterial.new();m.shader=sh;return m

static func _wall(h:Node3D,p:Vector3,d:Vector3,mat:Material)->void:
 h._box(p,d,mat,.006)
 h._floor_proxy(p,d)

static func _shell(h:Node3D,m:Dictionary)->void:
 # Seamless lino, true room cutouts and non-overlapping wall collision proxies.
 h._box(Vector3(3.375,-.0525,3.84),Vector3(3.49,.145,3.70),m.kitchen_lino,.006)
 h._floor_proxy(Vector3(3.375,-.0525,3.84),Vector3(3.49,.145,3.70))
 h._box(Vector3(3.375,2.695,3.84),Vector3(3.59,.115,3.78),m.ceiling,.008)
 h._partition_wall(Vector3(5.16,1.32,3.840),Vector3(.12,2.64,3.74),Vector3.LEFT,m.kitchen_wall)
 h._partition_wall(Vector3(3.375,1.32,5.71),Vector3(3.70,2.64,.12),Vector3.FORWARD,m.kitchen_wall)
 # West door clear width 1.0 m, height 2.12 m; the corridor owns no duplicate wall.
 _wall(h,Vector3(1.59,1.32,2.44),Vector3(.12,2.64,.82),m.kitchen_wall)
 _wall(h,Vector3(1.59,1.32,4.75),Vector3(.12,2.64,1.80),m.kitchen_wall)
 _wall(h,Vector3(1.59,2.38,3.35),Vector3(.12,.52,1.0),m.kitchen_wall)
 for z in [2.85,3.85]:
  h._box(Vector3(1.59,1.06,z),Vector3(.21,2.12,.071),m.wood_light,.012)
  h._box(Vector3(1.673,1.06,z),Vector3(.047,2.18,.104),m.wood_dark,.010)
 h._box(Vector3(1.59,2.13,3.35),Vector3(.23,.095,1.115),m.wood_light,.012)
 h._box(Vector3(1.59,.026,3.35),Vector3(.30,.024,.98),m.wood_dark,.003)
 # Front-facing sash opening x3.16..4.48, y1.02..2.16.
 h._partition_wall(Vector3(2.76,1.32,1.96),Vector3(.80,2.64,.14),Vector3.BACK,m.kitchen_wall) # bedroom south wall owns x<=2.36
 h._box(Vector3(2.005,1.32,2.038),Vector3(.71,2.64,.015),m.kitchen_wall,.002) # kitchen-facing wallpaper, no collision duplicate
 h._partition_wall(Vector3(4.79,1.32,1.96),Vector3(.62,2.64,.14),Vector3.BACK,m.kitchen_wall)
 h._partition_wall(Vector3(3.82,.51,1.96),Vector3(1.32,1.02,.14),Vector3.BACK,m.kitchen_wall)
 h._partition_wall(Vector3(3.82,2.40,1.96),Vector3(1.32,.48,.14),Vector3.BACK,m.kitchen_wall)
 # Skirting, painted dado and ceiling mouldings.
 h._box(Vector3(5.085,.077,3.84),Vector3(.041,.114,3.59),m.wood_dark,.008)
 h._box(Vector3(3.375,.077,5.637),Vector3(3.43,.114,.041),m.wood_dark,.008)
 h._box(Vector3(3.375,.077,2.043),Vector3(3.43,.114,.041),m.wood_dark,.008)
 for s in [Vector2(2.44,.82),Vector2(4.75,1.80)]:
  h._box(Vector3(1.661,.077,s.x),Vector3(.039,.114,s.y),m.wood_dark,.008)
 for x in [1.681,5.069]:
  h._box(Vector3(x,2.577,3.84),Vector3(.071,.088,3.62),m.trim,.012)
 for z in [2.065,5.615]:
  h._box(Vector3(3.375,2.577,z),Vector3(3.45,.088,.071),m.trim,.012)
 # Tiled backsplash is one continuous surface, no coplanar per-tile faces.
 h._box(Vector3(3.97,1.24,5.638),Vector3(2.24,.70,.021),m.kitchen_tile_field,.005)
 h._box(Vector3(5.088,1.24,4.17),Vector3(.022,.70,2.94),m.kitchen_tile_field,.005)
 h._box(Vector3(3.97,1.60,5.617),Vector3(2.24,.026,.031),m.kitchen_tile_blue,.005)
 h._box(Vector3(5.064,1.60,4.17),Vector3(.031,.026,2.94),m.kitchen_tile_blue,.005)
 # Painted panelling on the eating area below the picture rail.
 h._box(Vector3(1.663,.58,4.75),Vector3(.016,1.10,1.72),m.kitchen_sage,.002)
 h._box(Vector3(1.685,1.145,4.75),Vector3(.041,.044,1.72),m.wood_light,.005)

static func _window(h:Node3D,m:Dictionary)->void:
 var x=3.82
 h._box(Vector3(x,1.00,2.05),Vector3(1.47,.10,.29),m.trim,.020)
 for dx in [-.645,0.,.645]:
  h._box(Vector3(x+dx,1.59,1.96),Vector3(.087,1.18,.14),m.trim,.011)
 for y in [1.045,1.775,2.13]:
  h._box(Vector3(x,y,1.96),Vector3(1.34,.075,.14),m.trim,.010)
 for dx in [-.31,.31]:
  h._box(Vector3(x+dx,1.422,2.035),Vector3(.028,.69,.028),m.wood_light,.005)
  h._box(Vector3(x+dx*.17,1.44,2.056),Vector3(.04,.13,.033),m.gold,.007)
 h._floor_proxy(Vector3(x,1.59,1.96),Vector3(1.32,1.14,.055))
 h._pipe(Vector3(x-.82,2.32,2.202),Vector3(x+.82,2.32,2.202),.019,m.bronze)
 for side in [-1.,1.]:
  h._ellipsoid(Vector3(x+side*.83,2.32,2.202),Vector3(.063,.063,.063),m.gold)
  h._pipe(Vector3(x+side*.76,2.32,2.202),Vector3(x+side*.76,2.32,2.045),.013,m.bronze)
  _curtain(h,m,x,side)
 # Cast-iron radiator, not a featureless slab.
 for i in range(10):
  var px=x+(i-4.5)*.11
  h._box(Vector3(px,.46,2.14),Vector3(.094,.56,.14),m.iron,.043)
  for yy in [.24,.68]:h._cyl(Vector3(px,yy,2.212),.027,.049,m.iron,Vector3(PI*.5,0,0))
 for yy in [.24,.68]:
  h._pipe(Vector3(x-.58,yy,2.14),Vector3(x+.58,yy,2.14),.026,m.iron)
 h._pipe(Vector3(x-.62,.68,2.14),Vector3(x-.62,.14,2.14),.027,m.iron)
 h._pipe(Vector3(x+.62,.24,2.14),Vector3(x+.62,.055,2.14),.025,m.iron)
 h._cyl(Vector3(x-.62,.75,2.14),.037,.075,m.gold)
 h._floor_proxy(Vector3(x,.46,2.14),Vector3(1.30,.64,.20))
 # Sill plant: actual pot, soil, broad leaves and separate stems.
 var plant=Vector3(x-.39,1.05,2.155)
 h._cyl(plant+Vector3(0,.068,0),.075,.136,m.pottery,Vector3.ZERO,.095)
 h._torus(plant+Vector3(0,.133,0),.094,.009,m.terracotta)
 h._cyl(plant+Vector3(0,.126,0),.080,.010,m.earth)
 for i in range(7):
  var a=float(i)*TAU/7.
  var q=plant+Vector3(cos(a)*.10,.26+float(i%3)*.035,sin(a)*.085)
  h._pipe(plant+Vector3(0,.13,0),q,.006,m.green)
  h._ellipsoid(q,Vector3(.15,.032,.065),m.foliage,Vector3(.13,a,.38*cos(a)))

static func _curtain(h:Node3D,m:Dictionary,x:float,side:float)->void:
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(15):
  for j in range(10):
   for off in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
    var u=(i+off.x)/15.;var v=(j+off.y)/10.
    var px=x+side*lerpf(.79,.43+.095*sin(v*PI),u)
    var y=lerpf(2.30,1.35,v)+.012*cos(u*TAU*4.)*v
    var z=2.21+.047*cos(u*TAU*4.+v*.40)
    st.set_uv(Vector2(u,v));st.add_vertex(Vector3(px,y,z))
 st.generate_normals();st.generate_tangents()
 h._piece(st.commit(),m.kitchen_curtain_print,Vector3.ZERO)
 for i in range(6):
  h._torus(Vector3(x+side*(.77-i*.06),2.32,2.21),.024,.005,m.gold,Vector3(0,0,PI*.5))
 for i in range(15):
  var u=float(i)/15.;var v=float(i+1)/15.
  var a=Vector3(x+side*lerpf(.79,.43,u),1.35+.012*cos(u*TAU*4.),2.21+.047*cos(u*TAU*4.+.40))
  var b=Vector3(x+side*lerpf(.79,.43,v),1.35+.012*cos(v*TAU*4.),2.21+.047*cos(v*TAU*4.+.40))
  h._pipe(a,b,.006,m.linen_edge)

# Cabinet fronts work in local axes with front=-Z. On the east run rotation
# +PI/2 turns the front towards the west aisle.
static func _at(p:Vector3,q:Vector3,angle:float)->Vector3:
 return p+q.rotated(Vector3.UP,angle)

static func _handle(h:Node3D,m:Dictionary,p:Vector3,a:float,width:float=.15)->void:
 for dx in [-1.,1.]:
  h._pipe(_at(p,Vector3(dx*width*.5,0,-.006),a),_at(p,Vector3(dx*width*.5,0,-.044),a),.012,m.bronze)
 h._pipe(_at(p,Vector3(-width*.5,0,-.044),a),_at(p,Vector3(width*.5,0,-.044),a),.015,m.gold)

static func _cabinet(h:Node3D,m:Dictionary,p:Vector3,w:float,d:float,a:float,drawers:bool=false,top:bool=true,ht:float=.83)->void:
 var rot=Vector3(0,a,0)
 h._box(_at(p,Vector3(0,.075,.035),a),Vector3(w-.048,.12,d-.105),m.wood_dark,.009,rot)
 h._box(_at(p,Vector3(0,.13+(ht-.13)*.5,0),a),Vector3(w,ht-.13,d-.043),m.kitchen_cabinet,.023,rot)
 var f=-d*.5
 var rows=3 if drawers else 1
 for i in range(rows):
  var height=(ht-.16)/float(rows)
  var yy=.14+height*(float(i)+.5)
  h._box(_at(p,Vector3(0,yy,f+.018),a),Vector3(w-.027,height-.018,.052),m.kitchen_cabinet_edge,.018,rot)
  h._box(_at(p,Vector3(0,yy,f-.011),a),Vector3(w-.082,height-.060,.021),m.kitchen_cabinet,.012,rot)
  _handle(h,m,_at(p,Vector3(0,yy if drawers else ht-.13,f-.022),a),a,.17)
 if top:
  h._box(_at(p,Vector3(0,ht+.025,-.018),a),Vector3(w+.026,.060,d+.06),m.kitchen_counter,.016,rot)
  h._box(_at(p,Vector3(0,ht+.025,f-.046),a),Vector3(w+.022,.036,.015),m.wood_dark,.004,rot)
 var footprint=Vector3(w,ht+.06,d+.06) if absf(a)<.1 else Vector3(d+.06,ht+.06,w)
 h._floor_proxy(p+Vector3(0,(ht+.06)*.5,0),footprint)

static func _cabinet_run(h:Node3D,m:Dictionary)->void:
 _cabinet(h,m,Vector3(4.76,.02,3.47),.68,.64,PI*.5,true)
 _cabinet(h,m,Vector3(4.76,.02,4.18),.70,.64,PI*.5)
 # Sink and stove occupy the back row. Corner unit keeps the visible joints.
 _cabinet(h,m,Vector3(4.76,.02,4.744),.40,.64,PI*.5)
 _cabinet(h,m,Vector3(3.16,.02,5.30),.64,.62,0.,true)
 # Upper wood and glass storage on east, fixed wall joins.
 for z in [3.47,4.18]:
  var p=Vector3(4.895,1.98,z)
  var a=PI*.5
  h._box(p,Vector3(.40,.64,.68),m.kitchen_cabinet,.025)
  h._box(p+Vector3(-.211,0,0),Vector3(.045,.59,.63),m.kitchen_cabinet_edge,.018)
  for dz in [-.225,.225]:
   h._box(p+Vector3(-.24,0,dz),Vector3(.022,.48,.12),m.wood_light,.009)
  h._box(p+Vector3(-.24,0,0),Vector3(.022,.47,.31),m.kitchen_cabinet,.009)
  _handle(h,m,p+Vector3(-.258,-.22,.19),a,.119)
  h._floor_proxy(p,Vector3(.44,.64,.68))
 # Dish shelf above sink (separate shelves, brackets and dishes).
 var base=Vector3(3.92,1.65,5.43)
 for dy in [0.,.36]:
  h._box(base+Vector3(0,dy,0),Vector3(.87,.045,.30),m.wood,.012)
 for dx in [-.40,.40]:
  h._box(base+Vector3(dx,.19,0),Vector3(.045,.43,.30),m.wood_dark,.009)
  h._box(base+Vector3(dx,-.083,.08),Vector3(.042,.17,.12),m.wood_dark,.008)
 for i in range(5):
  _plate(h,m,base+Vector3(-.28+.106*i,.12,-.003),.115,m.kitchen_glaze,Vector3(0,0,PI*.5))
 for i in range(3):
  _cup(h,m,base+Vector3(-.26+.26*i,.384,-.04),.054,.097,m.kitchen_blue if i==1 else m.kitchen_white)
 h._floor_proxy(base+Vector3(0,.19,0),Vector3(.88,.43,.32))

static func _stove(h:Node3D,m:Dictionary)->void:
 var p=Vector3(4.695,.02,5.30)
 h._box(p+Vector3(0,.405,0),Vector3(.73,.79,.64),m.kitchen_white,.039)
 h._floor_proxy(p+Vector3(0,.42,0),Vector3(.77,.84,.69))
 for dx in [-.28,.28]:
  for dz in [-.24,.24]:h._cyl(p+Vector3(dx,.047,dz),.040,.095,m.dark)
 h._box(p+Vector3(0,.827,0),Vector3(.75,.085,.67),m.kitchen_white,.018)
 h._box(p+Vector3(0,.848,.29),Vector3(.73,.15,.06),m.kitchen_white,.014)
 for dx in [-.18,.18]:
  for dz in [-.15,.15]:
   var rad=.115 if dx*dz<0. else .084
   var q=p+Vector3(dx,.884,dz)
   h._cyl(q,rad,.024,m.dark)
   h._torus(q+Vector3(0,.011,0),rad*.79,.008,m.kitchen_steel_dark)
   h._torus(q+Vector3(0,.013,0),rad*.52,.005,m.kitchen_steel_dark)
 # Bakelite knobs, steel dial rim and small painted indices.
 h._box(p+Vector3(0,.743,-.334),Vector3(.70,.12,.038),m.kitchen_white,.011)
 for i in range(5):
  var q=p+Vector3(-.26+float(i)*.13,.741,-.363)
  h._cyl(q,.043,.028,m.kitchen_steel_dark,Vector3(PI*.5,0,0))
  h._cyl(q+Vector3(0,0,-.018),.032,.039,m.dark,Vector3(PI*.5,0,0))
  h._box(q+Vector3(0,.017,-.041),Vector3(.009,.022,.006),m.kitchen_white,.002)
 h._box(p+Vector3(0,.381,-.329),Vector3(.67,.58,.055),m.dark,.022)
 h._box(p+Vector3(0,.381,-.364),Vector3(.623,.534,.029),m.kitchen_white,.018)
 h._box(p+Vector3(0,.381,-.387),Vector3(.464,.32,.022),m.kitchen_steel_dark,.016)
 h._box(p+Vector3(0,.381,-.401),Vector3(.425,.285,.016),m.dark,.011)
 for dx in [-.24,.24]:
  h._pipe(p+Vector3(dx,.594,-.393),p+Vector3(dx,.594,-.45),.013,m.kitchen_steel)
 h._pipe(p+Vector3(-.24,.594,-.45),p+Vector3(.24,.594,-.45),.024,m.dark)
 h._box(p+Vector3(0,.087,-.33),Vector3(.65,.077,.046),m.kitchen_white,.010)
 # Cookware has wall thickness and a curved side handle.
 var pot=p+Vector3(-.18,.90,.15)
 _pot(h,m,pot,.095,.13,m.kitchen_blue)
 h._cyl(pot+Vector3(0,.144,0),.102,.015,m.kitchen_blue,Vector3.ZERO,.080)
 h._ellipsoid(pot+Vector3(0,.165,0),Vector3(.045,.041,.045),m.dark)

static func _sink(h:Node3D,m:Dictionary)->void:
 var p=Vector3(3.855,.02,5.30)
 _cabinet(h,m,p,.73,.62,0.,false,false,.68)
 h._floor_proxy(p+Vector3(0,.43,0),Vector3(.73,.86,.66))
 h._box(p+Vector3(0,.746,-.296),Vector3(.69,.119,.041),m.kitchen_cabinet_edge,.010)
 # A true recessed washing basin. The counter top is split around the aperture.
 var y=.884
 for dx in [-.32,.32]:
  h._box(Vector3(p.x+dx,y,p.z),Vector3(.10,.060,.68),m.kitchen_counter,.012)
 for dz in [-.278,.278]:
  h._box(Vector3(p.x,y,p.z+dz),Vector3(.57,.060,.124),m.kitchen_counter,.012)
 # Basin sides slope inward to its recessed floor; no solid top obstructing it.
 var basin=Vector3(p.x,.913,p.z)
 for side in [-1.,1.]:
  h._box(basin+Vector3(side*.268,-.07,0),Vector3(.050,.19,.48),m.kitchen_steel,.022,Vector3(0,0,-side*.19))
  h._box(basin+Vector3(0,-.07,side*.213),Vector3(.50,.19,.048),m.kitchen_steel,.022,Vector3(side*.20,0,0))
 h._box(basin+Vector3(0,-.164,0),Vector3(.48,.039,.37),m.kitchen_steel,.044)
 for dx in [-.276,.276]:h._box(basin+Vector3(dx,.017,0),Vector3(.065,.033,.51),m.kitchen_steel,.017)
 for dz in [-.234,.234]:h._box(basin+Vector3(0,.017,dz),Vector3(.55,.033,.065),m.kitchen_steel,.017)
 h._cyl(basin+Vector3(0,-.140,0),.042,.006,m.kitchen_steel_dark)
 h._torus(basin+Vector3(0,-.133,0),.041,.006,m.kitchen_steel)
 for i in range(6):
  var a=float(i)*TAU/6.
  h._cyl(basin+Vector3(cos(a)*.023,-.134,sin(a)*.023),.006,.004,m.dark)
 # Wall plate, taps and actual articulated curved faucet neck.
 var tap=Vector3(p.x,.943,p.z+.263)
 h._cyl(tap,.063,.035,m.kitchen_steel)
 h._pipe(tap,tap+Vector3(0,.19,0),.022,m.kitchen_steel)
 var last=tap+Vector3(0,.19,0)
 for i in range(1,9):
  var a=float(i)*PI/8.
  var q=tap+Vector3(0,.19+.084*sin(a),-.087+.087*cos(a))
  h._pipe(last,q,.020,m.kitchen_steel);last=q
 h._pipe(last,last+Vector3(0,-.043,0),.022,m.kitchen_steel)
 for dx in [-.115,.115]:
  var valve=tap+Vector3(dx,.033,0)
  h._cyl(valve,.032,.050,m.kitchen_steel)
  h._cyl(valve+Vector3(0,.027,0),.047,.015,m.kitchen_white)
  h._cyl(valve+Vector3(0,.037,0),.015,.007,m.kitchen_red if dx<0. else m.kitchen_blue)

static func _fridge(h:Node3D,m:Dictionary)->void:
 # Off-white enamel, rubber gaskets, curved door and old horizontal badge.
 var p=Vector3(4.70,.02,2.59)
 h._box(p+Vector3(0,.84,0),Vector3(.75,1.59,.80),m.kitchen_white,.078)
 h._floor_proxy(p+Vector3(0,.84,0),Vector3(.81,1.67,.82))
 for dz in [-.27,.27]:
  for dx in [-.26,.26]:h._cyl(p+Vector3(dx,.04,dz),.042,.080,m.dark)
 h._box(p+Vector3(-.387,.84,0),Vector3(.057,1.46,.75),m.rubber,.024)
 h._box(p+Vector3(-.426,.845,0),Vector3(.081,1.44,.73),m.kitchen_white,.063)
 # A small recessed chrome strip and offset mechanical latch.
 h._box(p+Vector3(-.477,1.33,0),Vector3(.021,.055,.31),m.kitchen_steel,.014)
 for i in range(4):
  h._box(p+Vector3(-.490,1.33,-.105+i*.070),Vector3(.006,.016,.046),m.kitchen_steel_dark,.004)
 h._box(p+Vector3(-.478,.94,-.24),Vector3(.036,.235,.085),m.bronze,.016)
 h._pipe(p+Vector3(-.49,.91,-.24),p+Vector3(-.55,.91,-.24),.023,m.kitchen_steel)
 h._pipe(p+Vector3(-.49,1.04,-.24),p+Vector3(-.55,1.04,-.24),.023,m.kitchen_steel)
 h._pipe(p+Vector3(-.55,.91,-.24),p+Vector3(-.55,1.04,-.24),.023,m.kitchen_steel)
 # Right-side compressor ventilation slots; subtle painted shelf wear.
 for i in range(5):
  h._box(p+Vector3(.355,.18+.025*i,.20),Vector3(.014,.012,.24),m.rubber,.004)
 h._box(p+Vector3(0,.115,0),Vector3(.755,.105,.79),m.kitchen_steel_dark,.025)
 # Old enamel bread tin perched on top rather than floating.
 h._box(p+Vector3(.02,1.715,.01),Vector3(.51,.20,.64),m.kitchen_green,.052)
 h._box(p+Vector3(-.241,1.73,.01),Vector3(.026,.15,.54),m.kitchen_cabinet_edge,.017)
 h._pipe(p+Vector3(-.27,1.76,-.11),p+Vector3(-.27,1.76,.11),.014,m.gold)

static func _table(h:Node3D,m:Dictionary)->void:
 # Honest small dining table, two chairs pulled in, central path stays open.
 var p=Vector3(2.23,.02,4.87)
 var cloth=m.kitchen_curtain_print
 h._box(p+Vector3(0,.755,0),Vector3(.88,.068,1.04),m.wood,.031)
 h._box(p+Vector3(0,.792,0),Vector3(.85,.016,1.00),cloth,.005)
 for dx in [-.36,.36]:
  h._box(p+Vector3(dx,.671,0),Vector3(.062,.13,.85),m.wood_dark,.011)
  for dz in [-.42,.42]:
   h._cyl(p+Vector3(dx,.352,dz),.054,.704,m.wood_dark,Vector3.ZERO,.038)
 for dz in [-.42,.42]:h._box(p+Vector3(0,.671,dz),Vector3(.68,.13,.062),m.wood_dark,.011)
 h._floor_proxy(p+Vector3(0,.40,0),Vector3(.91,.80,1.06))
 # One stool under edge and one chair alongside, clear of the doorway.
 _stool(h,m,Vector3(2.22,.02,4.17),false)
 _stool(h,m,Vector3(2.21,.02,5.44),true)
 var q=p+Vector3(-.13,.82,.16)
 _plate(h,m,q,.13,m.kitchen_glaze)
 _cup(h,m,p+Vector3(.17,.806,-.22),.05,.10,m.kitchen_blue)
 h._box(p+Vector3(-.19,.816,-.24),Vector3(.15,.024,.19),m.paper,.003)
 h._box(p+Vector3(-.19,.831,-.24),Vector3(.144,.006,.178),m.kitchen_red,.002)
 h._pipe(p+Vector3(-.25,.84,-.30),p+Vector3(-.08,.84,-.30),.003,m.gold)

static func _stool(h:Node3D,m:Dictionary,p:Vector3,back:bool)->void:
 h._box(p+Vector3(0,.441,0),Vector3(.39,.066,.36),m.wood,.030)
 for dx in [-.145,.145]:
  for dz in [-.126,.126]:
   h._cyl(p+Vector3(dx,.21,dz),.032,.42,m.wood_dark,Vector3(-dz*.50,0,dx*.50),.024)
  h._pipe(p+Vector3(dx,.19,-.126),p+Vector3(dx,.19,.126),.018,m.wood_dark)
 for dz in [-.126,.126]:h._pipe(p+Vector3(-.145,.21,dz),p+Vector3(.145,.21,dz),.018,m.wood_dark)
 if back:
  for dx in [-.145,.145]:
   h._box(p+Vector3(dx,.66,.145),Vector3(.048,.48,.051),m.wood_dark,.012,Vector3(.08,0,0))
  h._box(p+Vector3(0,.83,.162),Vector3(.34,.14,.065),m.wood,.027)
 h._floor_proxy(p+Vector3(0,.24,0),Vector3(.39,.48,.36))
 if back:h._floor_proxy(p+Vector3(0,.67,.145),Vector3(.36,.45,.08))

static func _dresser(h:Node3D,m:Dictionary)->void:
 # Wall-hung open racks: no giant counter obscuring the only clear passage.
 var p=Vector3(2.11,1.63,2.105)
 h._box(p,Vector3(.74,.055,.30),m.wood,.014)
 for dx in [-.31,.31]:
  h._box(p+Vector3(dx,-.105,.075),Vector3(.064,.21,.19),m.wood_dark,.015)
 for i in range(3):
  _jar(h,m,p+Vector3(-.22+.22*i,.032,0),.072,.19 if i==1 else .14,m.kitchen_green if i==1 else m.kitchen_white)
 # Hooks and scalloped towel near the working area.
 var rail=Vector3(3.04,1.22,5.602)
 h._pipe(rail+Vector3(-.18,0,0),rail+Vector3(.18,0,0),.012,m.bronze)
 for dx in [-.17,.17]:h._pipe(rail+Vector3(dx,0,0),rail+Vector3(dx,0,.043),.011,m.bronze)
 _towel(h,m,rail+Vector3(0,0,-.044))
 h._box(Vector3(1.687,1.30,4.13),Vector3(.048,.108,.080),m.kitchen_white,.008)
 var rocker=Node3D.new();rocker.name="KitchenSwitchRocker";rocker.position=Vector3(1.719,1.30,4.13)
 h.add_child(rocker)
 h._box(Vector3.ZERO,Vector3(.024,.056,.046),m.plastic,.006,Vector3.ZERO,rocker)
 h.register_switch("kitchen",rocker,Vector3(1.739,1.30,4.13))
 # Old fuse conduit disappearing into ceiling, not a floating wire.
 h._pipe(Vector3(1.681,1.355,4.13),Vector3(1.681,2.52,4.13),.010,m.iron)

static func _towel(h:Node3D,m:Dictionary,p:Vector3)->void:
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(10):
  for j in range(8):
   for o in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
    var u=(i+o.x)/10.;var v=(j+o.y)/8.
    st.set_uv(Vector2(u,v))
    st.add_vertex(Vector3(lerpf(-.13,.13,u),-.34*v+.012*sin(u*TAU*3.)*v,.035*sin(u*TAU*3.)-.015*v))
 st.generate_normals();st.generate_tangents()
 h._piece(st.commit(),m.kitchen_towel,p)
 for i in range(11):
  var u=float(i)/10.
  h._pipe(p+Vector3(lerpf(-.13,.13,u),-.34+.012*sin(u*TAU*3.),.035*sin(u*TAU*3.)-.015),p+Vector3(lerpf(-.13,.13,u),-.354+.012*sin(u*TAU*3.),.035*sin(u*TAU*3.)-.015),.0025,m.linen_edge)

static func _details(h:Node3D,m:Dictionary)->void:
 var p=Vector3(4.75,.91,4.17)
 # A board with a bread loaf and a non-functional domestic kettle.
 h._box(p+Vector3(-.04,.018,-.015),Vector3(.34,.036,.39),m.wood_light,.024)
 for i in range(3):
  h._box(p+Vector3(-.04+i*.037,.038,-.015),Vector3(.003,.002,.22),m.wood_dark,.001)
 h._ellipsoid(p+Vector3(-.057,.095,.012),Vector3(.24,.13,.30),m.pottery,Vector3(0,.12,0))
 for i in range(3):
  h._box(p+Vector3(-.057,.159,-.075+i*.078),Vector3(.122,.008,.017),m.wood_light,.004,Vector3(0,.46,0))
 var k=Vector3(4.74,.91,3.40)
 _pot(h,m,k,.108,.16,m.kitchen_red)
 h._cyl(k+Vector3(0,.164,0),.094,.022,m.kitchen_red,Vector3.ZERO,.075)
 h._ellipsoid(k+Vector3(0,.190,0),Vector3(.058,.034,.058),m.dark)
 # Arch handle made of connected curved tubes with comfortable grip.
 var prev=k+Vector3(-.095,.116,0)
 for i in range(1,13):
  var a=PI-float(i)*PI/12.
  var q=k+Vector3(.114*cos(a),.116+.143*sin(a),0)
  h._pipe(prev,q,.012 if i<4 or i>10 else .018,m.dark if i>=4 and i<=10 else m.kitchen_steel);prev=q
 var start=k+Vector3(.070,.075,.086)
 var middle=k+Vector3(.07,.12,.153)
 var end=k+Vector3(.07,.20,.201)
 h._pipe(start,middle,.037,m.kitchen_red);h._pipe(middle,end,.027,m.kitchen_red)
 h._torus(end,.027,.006,m.kitchen_steel,Quaternion(Vector3.UP,(end-middle).normalized()).get_euler())
 # Glass-like jars and enamel mugs with actual hollow rims.
 for i in range(2):
  _jar(h,m,Vector3(3.04+i*.19,.91,5.40),.074,.18,m.kitchen_white if i==0 else m.kitchen_green)
 # small wall calendar, printed directly onto supported physical page.
 var paper=Vector3(1.681,1.84,4.40)
 h._box(paper,Vector3(.025,.43,.30),m.paper,.007)
 h._box(paper+Vector3(.018,.165,0),Vector3(.014,.078,.28),m.kitchen_red,.003)
 for j in range(5):
  for i in range(7):
   h._box(paper+Vector3(.016,.09-j*.042,-.112+i*.037),Vector3(.005,.007,.023),m.wood_dark,.001)
 h._pipe(paper+Vector3(-.003,.214,-.13),paper+Vector3(-.003,.214,.13),.008,m.bronze)
 # Wall pan hooks and hardware.
 for dx in [-.14,.14]:
  h._box(Vector3(3.44+dx,1.48,5.61),Vector3(.033,.073,.04),m.kitchen_steel,.007)
  h._cyl(Vector3(3.44+dx,1.382,5.548),.092,.039,m.kitchen_steel_dark,Vector3(PI*.5,0,0))
  h._torus(Vector3(3.44+dx,1.382,5.516),.086,.008,m.kitchen_steel,Vector3(PI*.5,0,0))
  h._pipe(Vector3(3.44+dx,1.47,5.548),Vector3(3.44+dx,1.55,5.54),.014,m.dark)
 # Pendant enamel shade; lathed open bottom, visible bulb & cord.
 var lamp=Vector3(3.40,2.36,3.85)
 h._cyl(lamp+Vector3(0,.252,0),.065,.050,m.kitchen_white)
 h._pipe(lamp+Vector3(0,.24,0),lamp+Vector3(0,.06,0),.012,m.dark)
 h._piece(_lathe([Vector2(.035,.06),Vector2(.075,.025),Vector2(.205,-.085),Vector2(.21,-.105),Vector2(.20,-.111),Vector2(.191,-.090),Vector2(.068,.018),Vector2(.029,.053)]),m.kitchen_green,lamp)
 h._torus(lamp+Vector3(0,-.104,0),.204,.008,m.kitchen_white)
 h._ellipsoid(lamp+Vector3(0,-.055,0),Vector3(.081,.113,.081),m.kitchen_diffuser)

# Revolved profile with wall thickness, real internal bowl and rim.
static func _lathe(profile:Array,segments:int=22)->ArrayMesh:
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(segments):
  for j in range(profile.size()-1):
   for off in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
    var u=(i+off.x)/float(segments)
    var a=u*TAU
    var q:Vector2=profile[j+int(off.y)]
    st.set_uv(Vector2(u,(j+off.y)/float(profile.size()-1)))
    st.add_vertex(Vector3(cos(a)*q.x,q.y,sin(a)*q.x))
 st.generate_normals();st.generate_tangents()
 return st.commit()

static func _plate(h:Node3D,m:Dictionary,p:Vector3,r:float,mat:Material,rot:Vector3=Vector3.ZERO)->void:
 var profile=[Vector2(0.,0.),Vector2(r*.56,0.),Vector2(r*.82,.013),Vector2(r,.040),Vector2(r,.047),Vector2(r*.79,.032),Vector2(r*.62,.018),Vector2(0.,.018)]
 h._piece(_lathe(profile),mat,p,rot)
 h._torus(p+Vector3(0,.044,0).rotated(Vector3.BACK,rot.z),r*.92,.0035,m.kitchen_blue,rot)

static func _cup(h:Node3D,m:Dictionary,p:Vector3,r:float,ht:float,mat:Material)->void:
 var profile=[Vector2(0.,0.),Vector2(r*.70,0.),Vector2(r*.85,.010),Vector2(r,ht-.008),Vector2(r,ht),Vector2(r*.88,ht),Vector2(r*.76,.019),Vector2(0.,.019)]
 h._piece(_lathe(profile),mat,p)
 h._torus(p+Vector3(0,ht,0),r*.93,.004,m.kitchen_white)
 h._torus(p+Vector3(r*.96,ht*.52,0),ht*.32,.009,mat,Vector3(PI*.5,0,0))

static func _pot(h:Node3D,m:Dictionary,p:Vector3,r:float,ht:float,mat:Material)->void:
 h._piece(_lathe([Vector2(0.,0.),Vector2(r*.78,0.),Vector2(r,.024),Vector2(r,ht),Vector2(r*.93,ht),Vector2(r*.87,.019),Vector2(0.,.019)]),mat,p)
 h._torus(p+Vector3(0,ht,0),r*.97,.005,m.kitchen_steel)
 for side in [-1.,1.]:
  h._torus(p+Vector3(side*(r+.025),ht*.69,0),.032,.010,m.dark,Vector3(0,0,PI*.5))

static func _jar(h:Node3D,m:Dictionary,p:Vector3,r:float,ht:float,mat:Material)->void:
 h._piece(_lathe([Vector2(0.,0.),Vector2(r*.83,0.),Vector2(r,.014),Vector2(r,ht-.022),Vector2(r*.86,ht-.006),Vector2(r*.80,ht-.006),Vector2(0.,ht-.006)]),mat,p)
 h._cyl(p+Vector3(0,ht-.005,0),r*.92,.025,m.bronze)
 h._torus(p+Vector3(0,ht+.007,0),r*.88,.005,m.gold)
 # Printed stripe around the curved surface rather than a floating plane.
 h._cyl(p+Vector3(0,ht*.54,0),r+.0015,.035,m.paper)

static func _lighting(h:Node3D,m:Dictionary)->void:
 var window=OmniLight3D.new()
 window.name="KitchenWindowLight";window.position=Vector3(3.82,1.73,2.52)
 window.omni_range=3.45;window.omni_attenuation=1.5
 window.light_cull_mask=8;window.shadow_enabled=false
 h.add_child(window)
 var practical=OmniLight3D.new()
 practical.name="KitchenCeilingLight";practical.position=Vector3(3.40,2.16,3.85)
 practical.omni_range=3.38;practical.omni_attenuation=1.3
 practical.light_cull_mask=8;practical.shadow_enabled=false
 h.add_child(practical)

const LIGHT_PALETTE={
 "night":["9fb5cf",.14,.92],
 "day":["e2eff5",.59,.05],
 "dawn":["cbe4ef",.56,.12],
 "evening":["c7d7e8",.38,.48]
}
static func set_phase(h:Node3D,phase:String)->void:
 set_phase_mix(h,phase,phase,0.)
static func set_phase_mix(h:Node3D,a:String,b:String,t:float)->void:
 var w=h.get_node_or_null("KitchenWindowLight") as OmniLight3D
 var p=h.get_node_or_null("KitchenCeilingLight") as OmniLight3D
 if w==null or p==null:return
 var aa:Array=LIGHT_PALETTE.get(a,LIGHT_PALETTE.evening)
 var bb:Array=LIGHT_PALETTE.get(b,LIGHT_PALETTE.evening)
 p.light_color=Color("ffe7c9")
 w.light_color=Color(aa[0]).lerp(Color(bb[0]),t)
 w.light_energy=lerpf(float(aa[1]),float(bb[1]),t)
 p.light_energy=lerpf(float(aa[2]),float(bb[2]),t)
 p.visible=h.light_is_on("kitchen")
 h.mats.kitchen_diffuser.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED if p.visible else BaseMaterial3D.SHADING_MODE_PER_PIXEL
 h.mats.kitchen_diffuser.emission_energy_multiplier=.09 if p.visible else 0.
