extends RefCounted
## Real visual-only exterior for the two apartment windows. Existing room
## layout, colliders, clocks and sound are untouched. Actual houses have
## recessed window bays and three-dimensional sides, not a billboard.
const ROOT="res://assets/nightshift/art/apartment_exterior/"
const PLASTER_COLOR=preload(ROOT+"plaster_color.png")
const PLASTER_NORMAL=preload(ROOT+"plaster_normal.png")
const PLASTER_ORM=preload(ROOT+"plaster_orm.png")
const CAR_COLOR=preload(ROOT+"saloon_color.png")
const CAR_NORMAL=preload(ROOT+"saloon_normal.png")
const CAR_ORM=preload(ROOT+"saloon_orm.png")
const HOUSE_NUMBER=preload(ROOT+"house_number_12.png")
const CAR_MESH=preload(ROOT+"courtyard_saloon.res")
const PLANTS_WEST=preload(ROOT+"courtyard_plants_west.res")
const PLANTS_EAST=preload(ROOT+"courtyard_plants_east.res")
const PLANT_SHADER=preload("res://scripts/nightshift/art/minigames_ui/foliage.gdshader")
const AO_SHADER=preload("res://scripts/nightshift/art/lighting/contact_shadow.gdshader")
const CANOPY=preload("res://assets/nightshift/art/minigames_ui/canopy_paint.png")
const SOIL=preload("res://assets/nightshift/art/materials/soil_color.png")

static func _pbr(name:String,albedo:Texture2D,normal:Texture2D,orm:Texture2D,tint:Color,repeat:bool,vertex:=false)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.resource_name=name;m.albedo_color=tint;m.albedo_texture=albedo
 m.normal_enabled=true;m.normal_texture=normal;m.normal_scale=.25
 m.roughness=1.;m.roughness_texture=orm;m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
 m.metallic=1.;m.metallic_texture=orm;m.metallic_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_BLUE
 m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 m.texture_repeat=repeat
 m.vertex_color_use_as_albedo=vertex;m.vertex_color_is_srgb=true
 # Ambient occlusion is softly painted in the texture and real recesses;
 # keep just the three material samples on mobile.
 return m
static func _plaster(h:Node,name:String,tint:String)->StandardMaterial3D:
 return _pbr("NS apartment exterior "+name,PLASTER_COLOR,PLASTER_NORMAL,PLASTER_ORM,Color(tint),true)
static func prepare(h:Node)->void:
 # Distinct material identities preserved for the layer audit in the shell.
 h.mats.apartment_facade=_plaster(h,"own plaster","e7e1d4")
 h.mats.apartment_band=_plaster(h,"own stone band","c1b6a2")
 h.mats.base_plaster=_plaster(h,"foundation concrete","a7afa8")
 h.mats.face_ochre=_plaster(h,"warm apricot facade","f1c79a")
 h.mats.face_cream=_plaster(h,"cream facade","eee6cd")
 h.mats.face_sage=_plaster(h,"sage facade","b8c5ae")
 h.mats.ext_curb=_plaster(h,"curb","d1c9b8")
 h.mats.ext_frame=_plaster(h,"painted architectural casing","f0e7d5")
 h.mats.ext_base_brick=h._textured("brick","bc9f8d",Vector2(1.5,4.),.88)
 h.mats.ext_roof=h._textured("steel","91867a",Vector2(1.,4.),.76,.18)
 h.mats.ext_bench=h._textured("old_wood","b09676",Vector2(1.,2.8),.67)
 h.mats.ext_soil=h._textured("soil","88725e",Vector2(1.,4.),.98)
 h.mats.ext_walk_strip=h._textured("concrete","c8c0ab",Vector2(1.5,24.),.91)
 h.mats.street_asphalt=h._textured("asphalt","b8bdb8",Vector2(3.0,28.),.92)
 h.mats.street_bark=h._textured("old_wood","826b4c",Vector2(1.,2.),.93)
 h.mats.street_rail=h._textured("steel","52605b",Vector2(1.,1.),.73,.30)
 h.mats.street_glass=h._mat("526e79",.36,.18)
 h.mats.ext_sash=h._mat("ded8c4",.76)
 h.mats.ext_dark=h._mat("353e40",.85)
 h.mats.house_number=h._mat("ffffff",.72)
 h.mats.house_number.albedo_texture=HOUSE_NUMBER
 h.mats.ext_drain=h._textured("steel","82756a",Vector2(1.,2.),.76,.29)
 h.mats.house_lit.albedo_color=Color("beb59f")

static func own_reveals(h:Node)->void:
 # Outside-only drip edges and a genuine recessed opening. Identity of
 # apartment_facade/band ensures exterior layer 2, never wallpaper.
 for x:float in [-.91,.91]:
  h._box(Vector3(x,1.52,-2.085),Vector3(.115,1.38,.093),h.mats.apartment_band,.012)
 h._box(Vector3(0,2.218,-2.086),Vector3(1.96,.135,.12),h.mats.apartment_band,.014)
 h._box(Vector3(0,.84,-2.120),Vector3(1.95,.104,.32),h.mats.apartment_band,.015)
 h._box(Vector3(0,.789,-2.253),Vector3(1.90,.036,.065),h.mats.apartment_band,.008)
 for x:float in [3.82-.73,3.82+.73]:
  h._box(Vector3(x,1.59,1.856),Vector3(.12,1.24,.088),h.mats.apartment_band,.012)
 h._box(Vector3(3.82,2.21,1.852),Vector3(1.59,.12,.10),h.mats.apartment_band,.014)
 h._box(Vector3(3.82,1.01,1.782),Vector3(1.59,.10,.27),h.mats.apartment_band,.012)
 h._box(Vector3(3.82,.961,1.658),Vector3(1.54,.034,.052),h.mats.apartment_band,.007)

static func _panel(h:Node,p:Vector3,dim:Vector3,m:Material,bevel:=.018)->void:
 if minf(dim.x,minf(dim.y,dim.z))<=.002:return
 h._box(p,dim,m,bevel)
static func house(h:Node,p:Vector3,w:float,floors:int,facade:Material,id:int)->void:
 var height:=2.58*float(floors)
 var depth:=2.65
 # The broad front skin is split around genuine recesses. The old model
 # was a single monolithic box with all windows placed in front of it.
 _panel(h,p+Vector3(0,height*.5+0.20,-depth+.10),Vector3(w,height+.4,.20),facade,.029)
 for s:float in [-1.,1.]:
  _panel(h,p+Vector3(s*(w*.5-.105),height*.5+.20,-depth*.5),Vector3(.21,height+.4,depth),facade,.026)
 if id==0:
  for side:float in [-1.,1.]:
   var bx:=side*(w+1.40)*.25
   _panel(h,p+Vector3(bx,.31,-.02),Vector3((w-1.40)*.5,.62,.27),h.mats.ext_base_brick,.024)
   _panel(h,p+Vector3(bx,.65,.065),Vector3((w-1.40)*.5,.105,.35),h.mats.base_plaster,.013)
 else:
  _panel(h,p+Vector3(0,.31,-.02),Vector3(w+.056,.62,.27),h.mats.ext_base_brick,.024)
  _panel(h,p+Vector3(0,.65,.065),Vector3(w+.12,.105,.35),h.mats.base_plaster,.013)
 var bay:float=(w-.92)/5.
 for floor in range(floors):
  var y:=1.60+floor*2.58
  var bottom:=y-.675;var top:=y+.675
  var fbottom:=0.66 if floor==0 else .66+floor*2.58
  var ftop:=.66+(floor+1)*2.58
  if id==0 and floor==0:
   for side:float in [-1.,1.]:
    _panel(h,p+Vector3(side*(w+1.40)*.25,(fbottom+bottom)*.5,-.06),Vector3((w-1.40)*.5,bottom-fbottom,.24),facade,.016)
  else:_panel(h,p+Vector3(0,(fbottom+bottom)*.5,-.06),Vector3(w,bottom-fbottom,.24),facade,.016)
  _panel(h,p+Vector3(0,(top+ftop)*.5,-.06),Vector3(w,ftop-top,.24),facade,.016)
  var cursor:=-w*.5
  for col in 5:
   var x:float=(float(col)-2.)*bay
   var left:=x-.445;var right:=x+.445
   if col==2 and floor==0 and id==0:
    # Main entrance opening is slightly wider than an ordinary window;
    # continue the genuine floor pier on both sides.
    left=x-.66;right=x+.66
   _panel(h,p+Vector3((cursor+left)*.5,y,-.06),Vector3(left-cursor,1.35,.24),facade,.016)
   cursor=right
   if col==2 and floor==0 and id==0:continue
   var win:=p+Vector3(x,y,0.)
   window(h,win,id*37+floor*11+col)
   if (col==1 or col==3) and floor>0 and (id==0 or (floor+id)%2==0):
    balcony(h,win,id*31+floor*9+col)
  _panel(h,p+Vector3((cursor+w*.5)*.5,y,-.06),Vector3(w*.5-cursor,1.35,.24),facade,.016)
  # Stepped horizontal bands and projecting sill course read from both
  # windows even at oblique angles. Small trim uses cheap far panels.
  if id==0 and floor==0:
   for side:float in [-1.,1.]:
    _panel(h,p+Vector3(side*(w+1.40)*.25,y-.96,.04),Vector3((w-1.40)*.5,.105,.28),h.mats.ext_frame,.012)
  else:_panel(h,p+Vector3(0,y-.96,.04),Vector3(w+.08,.105,.28),h.mats.ext_frame,.012)
 for x in [-w*.5+.12,w*.5-.12]:
  _panel(h,p+Vector3(x,height*.53,.045),Vector3(.22,height-.42,.25),h.mats.ext_frame,.019)
 # Continuous cornice, slightly sloped roof plates/gutters and chimney caps.
 _panel(h,p+Vector3(0,height+.49,.025),Vector3(w+.22,.19,.38),h.mats.ext_frame,.021)
 _panel(h,p+Vector3(0,height+.64,-.10),Vector3(w+.30,.12,.31),h.mats.base_plaster,.017)
 h._box(p+Vector3(0,height+.72,-.70),Vector3(w+.32,.105,1.54),h.mats.ext_roof,.025,Vector3(.105,0,0))
 h._box(p+Vector3(0,height+.72,-2.10),Vector3(w+.32,.105,1.54),h.mats.ext_roof,.025,Vector3(-.105,0,0))
 h._pipe(p+Vector3(-w*.5-.08,height+.65,.10),p+Vector3(w*.5+.08,height+.65,.10),.063,h.mats.ext_drain)
 for i in 3:
  var x:=(-1.+i)*w*.29
  _panel(h,p+Vector3(x,height+.94,-1.30),Vector3(.36,.46,.49),h.mats.ext_base_brick,.026)
  _panel(h,p+Vector3(x,height+1.18,-1.30),Vector3(.46,.095,.60),h.mats.base_plaster,.018)
 # Downpipe bends from gutter to small foot at ground, authentic service
 # hardware rather than ornamental panels.
 var dx:=w*.5-.28
 h._pipe(p+Vector3(dx,height+.61,.11),p+Vector3(dx,height+.39,.23),.041,h.mats.ext_drain)
 h._pipe(p+Vector3(dx,height+.39,.23),p+Vector3(dx,.26,.23),.037,h.mats.ext_drain)
 h._pipe(p+Vector3(dx,.26,.23),p+Vector3(dx-.08,.13,.37),.038,h.mats.ext_drain)
 for i in floors+1:
  _panel(h,p+Vector3(dx,.54+i*height/float(floors+1),.23),Vector3(.10,.044,.088),h.mats.ext_dark,.009)
 if id==0:entrance(h,p)

static func window(h:Node,p:Vector3,seed:int)->void:
 # 20cm deep plaster return on all sides. Glass lies behind the outer
 # face; one can see the thickness and casts of the inset trim.
 var lit:=posmod(seed,7)==0 or posmod(seed,11)==0
 var panel:Material=h.mats.house_lit if lit else h.mats.street_glass
 h._far_panel(p+Vector3(0,0,-.165),Vector3(.88,1.34,.046),h.mats.ext_dark)
 for x in [-.42,.42]:
  _panel(h,p+Vector3(x,0,-.074),Vector3(.054,1.35,.19),h.mats.ext_frame,.007)
 for y in [-.64,.64]:
  _panel(h,p+Vector3(0,y,-.074),Vector3(.86,.06,.19),h.mats.ext_frame,.007)
 h._far_panel(p+Vector3(0,0,-.119),Vector3(.743,1.20,.033),panel)
 # Painted sash, lying within the recessed niche, and recognizable rail
 # and mullion profiles. No layer of floating white outlines.
 for x in [-.371,.371]:
  _panel(h,p+Vector3(x,0,-.078),Vector3(.074,1.25,.057),h.mats.ext_sash,.007)
 for y in [-.595,.595]:
  _panel(h,p+Vector3(0,y,-.078),Vector3(.81,.075,.057),h.mats.ext_sash,.007)
 h._far_panel(p+Vector3(0,0,-.078),Vector3(.042,1.20,.070),h.mats.ext_sash)
 h._far_panel(p+Vector3(0,.28,-.078),Vector3(.744,.042,.065),h.mats.ext_sash)
 _panel(h,p+Vector3(0,-.704,.113),Vector3(1.04,.115,.41),h.mats.ext_frame,.017)
 _panel(h,p+Vector3(0,-.75,.269),Vector3(.98,.034,.052),h.mats.base_plaster,.005)
 _panel(h,p+Vector3(0,.699,.044),Vector3(1.0,.078,.18),h.mats.ext_frame,.010)
 # Several windows have linen panels or a tiny pot. At night lit
 # windows retain the existing shared time-of-day emission material.
 if posmod(seed,3)==0 and not lit:
  var side:= -1. if posmod(seed,2)==0 else 1.
  h._far_panel(p+Vector3(side*.243,.025,-.091),Vector3(.23,1.03,.012),h.mats.fabric)
 if posmod(seed,5)==0:
  _panel(h,p+Vector3(.26,-.53,.125),Vector3(.23,.18,.19),h.mats.pottery,.011)
  h._ellipsoid(p+Vector3(.26,-.37,.125),Vector3(.24,.22,.21),h.mats.street_leaf[2])

static func balcony(h:Node,p:Vector3,seed:int)->void:
 _panel(h,p+Vector3(0,-.76,.40),Vector3(1.17,.16,.81),h.mats.base_plaster,.024)
 _panel(h,p+Vector3(0,-.827,.70),Vector3(1.07,.08,.23),h.mats.ext_frame,.014)
 for x in [-.52,.52]:
  for z in [.07,.76]:h._pipe(p+Vector3(x,-.68,z),p+Vector3(x,-.073,z),.023,h.mats.street_rail)
  h._pipe(p+Vector3(x,-.073,.07),p+Vector3(x,-.073,.76),.026,h.mats.street_rail)
 for i in 7:
  var x:float=-.46+i*.153
  h._pipe(p+Vector3(x,-.67,.76),p+Vector3(x,-.085,.76),.017,h.mats.street_rail)
 h._pipe(p+Vector3(-.57,-.073,.76),p+Vector3(.57,-.073,.76),.029,h.mats.street_rail)
 h._pipe(p+Vector3(-.55,-.63,.76),p+Vector3(.55,-.63,.76),.020,h.mats.street_rail)
 if posmod(seed,2)==0:
  _panel(h,p+Vector3(.30,-.46,.60),Vector3(.33,.25,.24),h.mats.pottery,.023)
  h._ellipsoid(p+Vector3(.30,-.26,.60),Vector3(.31,.28,.25),h.mats.street_leaf[1])

static func entrance(h:Node,p:Vector3)->void:
 # Actual inset panelled two-leaf door and porch, masonry plinth and awning.
 var q:=p+Vector3(0,.96,-.13)
 _panel(h,q,Vector3(1.31,1.94,.10),h.mats.ext_dark,.020)
 for s:float in [-1.,1.]:
  _panel(h,q+Vector3(s*.31,0,.056),Vector3(.59,1.83,.083),h.mats.green,.019)
  _panel(h,q+Vector3(s*.31,.22,.11),Vector3(.39,.89,.032),h.mats.ext_bench,.011)
  _panel(h,q+Vector3(s*.31,-.49,.11),Vector3(.39,.39,.032),h.mats.ext_bench,.011)
  h._pipe(q+Vector3(s*.055,-.05,.14),q+Vector3(s*.055,.12,.14),.023,h.mats.street_rail)
  _panel(h,p+Vector3(s*.69,1.04,.075),Vector3(.14,1.98,.25),h.mats.ext_frame,.015)
 _panel(h,p+Vector3(0,2.025,.075),Vector3(1.50,.17,.27),h.mats.ext_frame,.017)
 _panel(h,p+Vector3(0,2.18,-.06),Vector3(1.32,.16,.24),h.mats.face_ochre,.013)
 _panel(h,p+Vector3(0,2.10,.40),Vector3(1.85,.13,.93),h.mats.base_plaster,.026)
 for x in [-.78,.78]:h._pipe(p+Vector3(x,1.53,.17),p+Vector3(x,2.08,.69),.022,h.mats.street_rail)
 for i in 2:
  _panel(h,p+Vector3(0,.045+i*.08,.42-i*.16),Vector3(1.72,.085,.75-i*.16),h.mats.base_plaster,.016)
 _panel(h,p+Vector3(-.96,1.57,.14),Vector3(.18,.25,.028),h.mats.blue_enamel,.009)
 var printed:=QuadMesh.new();printed.size=Vector2(.16,.23)
 h._piece(printed,h.mats.house_number,p+Vector3(-.96,1.57,.156))

static func trunk(h:Node,p:Vector3,height:float,seed:int)->void:
 # Tapered layered bark and diverging actual branches. Canopy is separate
 # baked one-batch leaf geometry. Nothing moves on the CPU.
 var top:=p+Vector3(.06,height*.79,-.08)
 h._pipe(p,p+Vector3(.021,height*.46,-.006),.094,h.mats.street_bark)
 h._pipe(p+Vector3(.021,height*.46,-.006),top,.061,h.mats.street_bark)
 for i in range(5):
  var a:=float(i)*TAU/5.+float(seed)*.57
  var start:=p+Vector3(.02,height*.42,0)
  var tip:=p+Vector3(cos(a)*height*.18,height*(.64+.03*i),sin(a)*height*.17)
  h._pipe(start,tip,.037,h.mats.street_bark)
  h._pipe(tip,tip+Vector3(cos(a)*.09,height*.14,sin(a)*.09),.019,h.mats.street_bark)
 for i in range(4):
  var a:=float(i)*TAU/4.+float(seed)
  h._pipe(p+Vector3(0,.19,0),p+Vector3(.23*cos(a),.018,.23*sin(a)),.044,h.mats.street_bark)

static func vegetation(h:Node)->void:
 var m:=ShaderMaterial.new();m.shader=PLANT_SHADER
 m.set_shader_parameter("canopy_paint",CANOPY);m.set_shader_parameter("soil_paint",SOIL)
 for pair in [[PLANTS_WEST,"CourtyardWestFoliage"],[PLANTS_EAST,"CourtyardEastFoliage"]]:
  var n:=MeshInstance3D.new();n.mesh=pair[0];n.name=pair[1];n.material_override=m;n.layers=2
  n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  h.add_child(n)

static func car(h:Node,p:Vector3)->void:
 var n:=MeshInstance3D.new();n.name="CourtyardSaloonPhysicalModel";n.mesh=CAR_MESH
 n.position=p;n.layers=2
 n.material_override=_pbr("NS vintage courtyard saloon",CAR_COLOR,CAR_NORMAL,CAR_ORM,Color.WHITE,false,true)
 h.add_child(n)

static func bench(h:Node,p:Vector3)->void:
 for dx in [-.55,.55]:
  # Shaped cast-metal supports and armrests; horizontal seat slats are
  # actually separated, with beveled wooden surfaces.
  h._pipe(p+Vector3(dx,.04,-.22),p+Vector3(dx,.45,-.08),.043,h.mats.street_rail)
  h._pipe(p+Vector3(dx,.04,.22),p+Vector3(dx,.45,.10),.043,h.mats.street_rail)
  h._pipe(p+Vector3(dx,.45,.10),p+Vector3(dx,.84,.21),.034,h.mats.street_rail)
  h._pipe(p+Vector3(dx,.57,-.15),p+Vector3(dx,.64,-.07),.026,h.mats.street_rail)
  h._pipe(p+Vector3(dx,.64,-.07),p+Vector3(dx,.64,.14),.026,h.mats.street_rail)
  _panel(h,p+Vector3(dx,.04,-.22),Vector3(.19,.084,.14),h.mats.street_rail,.016)
  _panel(h,p+Vector3(dx,.04,.22),Vector3(.19,.084,.14),h.mats.street_rail,.016)
 for j in 4:
  _panel(h,p+Vector3(0,.49,-.19+j*.105),Vector3(1.36,.048,.090),h.mats.ext_bench,.012)
 for j in 3:
  h._box(p+Vector3(0,.64+j*.093,.18+j*.016),Vector3(1.36,.075,.045),h.mats.ext_bench,.011,Vector3(.13,0,0))

static func lantern(h:Node,p:Vector3,height:float)->void:
 h._cyl(p+Vector3(0,.115,0),.142,.23,h.mats.base_plaster,Vector3.ZERO,.111)
 h._cyl(p+Vector3(0,.29,0),.095,.38,h.mats.street_rail,Vector3.ZERO,.066)
 h._cyl(p+Vector3(0,height*.50,0),.061,height-.14,h.mats.street_rail,Vector3.ZERO,.043)
 var points:=[Vector3(0,height-.15,0),Vector3(.07,height-.022,0),Vector3(.21,height+.067,0),Vector3(.42,height+.067,0),Vector3(.62,height-.014,0)]
 for i in points.size()-1:h._pipe(p+points[i],p+points[i+1],.031 if i<2 else .025,h.mats.street_rail)
 h._ellipsoid(p+Vector3(.73,height-.033,0),Vector3(.43,.13,.22),h.mats.street_rail)
 h._ellipsoid(p+Vector3(.735,height-.087,0),Vector3(.35,.063,.17),h.mats.street_lit)
 h._pipe(p+Vector3(.58,height-.025,0),p+Vector3(.57,height-.12,0),.020,h.mats.ext_drain)
 var practical:=OmniLight3D.new()
 practical.position=p+Vector3(.74,height-.17,0)
 practical.omni_range=4.8;practical.omni_attenuation=1.4
 practical.light_color=Color("ffc58c");practical.light_cull_mask=2;practical.shadow_enabled=false
 h.add_child(practical);h.street_lights.append(practical)

static func contact(h:Node)->void:
 # One shared alpha attenuation batch, no shadowmap, no viewport capture.
 var mat:=ShaderMaterial.new();mat.shader=AO_SHADER;mat.render_priority=1
 for row in [
  Vector4(-2.70,-9.27,3.85,1.62),Vector4(1.40,-4.50,1.60,.65),Vector4(-4.30,-11.10,1.60,.62),
  Vector4(-2.8,-4.60,.72,.72),Vector4(2.8,-4.60,.72,.72)]:
  var at:=Vector3(row.x,-1.975 if row.y>-10. else -1.917,row.y)
  var plane:=PlaneMesh.new();plane.size=Vector2(row.z,row.w)
  h._piece(plane,mat,at)
 for side in [-1.,1.]:
  for i in 3:
   var plane:=PlaneMesh.new();plane.size=Vector2(.94,.90)
   h._piece(plane,mat,Vector3(side*(3.75+i*2.85),-1.833,-5.30-.10*i))
