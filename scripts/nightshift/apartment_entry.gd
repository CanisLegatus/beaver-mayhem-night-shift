extends RefCounted
## Compact late-Soviet entry: authored wood joinery, modest wallpaper,
## actual thresholds, contact shadows and one continuous navigable envelope.
## All opaque parts submit to the bedroom's existing material batches.
const DOOR_CENTER=Vector3(-.84,1.08,5.46)

static func build(h:Node3D)->void:
 var m:Dictionary=h.mats
 m.entry_plaster=h.mats.wall
 m.entry_dado=h._facade_paint("95a497")
 m.entry_tile=[]
 for c in ["bca78b","c7b59a","9a9d8b","a4ad97"]:
  m.entry_tile.append(h._textured("concrete",c,Vector2(.86,.86),.92))
 m.entry_coat=h._cloth("607568",Vector2(2.,2.))
 m.entry_sleeve=h._cloth("4a5e54",Vector2(2.,2.))
 m.entry_scarf=h._cloth("a06b49",Vector2(2.,2.))
 m.entry_leather=h._textured("leather","674b38",Vector2.ONE,.8)
 m.entry_mirror=h._mat("879ca0",.24,.73)
 m.entry_enamel=h._mat("d3c4a6",.80)
 m.entrance_upholstery=_upholstered_door()
 m.entrance_outer=h._textured("desk_chestnut","725846",Vector2(1.2,1.6),.84)
 m.entrance_frame=h._mat("524639",.72,.16)
 m.entrance_lock=h._mat("999080",.55,.55)
 m.entrance_seam=h._mat("583b31",.93)
 m.landing_wall=h._facade_paint("d0cbbb")
 m.landing_dado=h._facade_paint("7f9691")
 m.landing_concrete=h._textured("concrete","b6ae9c",Vector2(1.4,1.6),.93)
 m.landing_trim=h._mat("746e61",.89)
 m.landing_rail=h._mat("455d57",.74,.35)
 m.landing_bulb=h._mat("d9d3ba",.78)
 m.landing_bulb.emission_enabled=true
 m.landing_bulb.emission=Color("f3d9a1")
 m.landing_bulb.emission_energy_multiplier=.14
 for mm in [m.landing_wall,m.landing_dado,m.landing_concrete,m.landing_trim,m.landing_rail,m.landing_bulb]:h.landing_materials.append(mm)
 m.entry_diffuser=m.diffuser.duplicate()
 m.entry_rug=h._cloth("68564b",Vector2(4.,4.))
 m.entry_fiber=h._cloth("b39a73",Vector2.ONE)
 # Floor base under both zones; planks terminate without open cracks.
 h._box(Vector3(.745,-.075,3.795),Vector3(1.59,.15,3.57),m.wood_dark,.004)
 h._box(Vector3(-.94,-.075,4.85),Vector3(1.82,.15,1.66),m.wood_dark,.004)
 # Corridor runner planks, distinct worn linoleum squares in the vestibule.
 for i in range(10):
  var z:float=2.025+float(i)*.203
  for j in range(3):
   var x:float=.208+float(j)*.526
   h._box(Vector3(x,.007,z+.10),Vector3(.52,.022,.197),m.floor[(i*3+j)%m.floor.size()],.004)
 for iz in range(4):
  for ix in range(8):
   var x:float=-1.85+float(ix)*.4225+.21125
   var z:float=4.05+float(iz)*.40+.20
   h._box(Vector3(x,.008,z),Vector3(.416,.022,.394),m.entry_tile[(ix+iz*3)%4],.003)
 # Continuous ceiling slabs; no gap at the junction.
 h._box(Vector3(.745,2.645,3.045),Vector3(1.59,.12,2.03),m.ceiling,.007)
 h._box(Vector3(-.16,2.645,4.85),Vector3(3.38,.12,1.60),m.ceiling,.007)
 # Partition begins behind bedroom wall: open passage, never a hidden collider.
 _long_wall(h,-.10,3.02,2.02,1.)
 _wide_wall(h,-.99,3.985,1.78,1.)
 _long_wall(h,-1.91,4.85,1.73,1.)
 # Real steel-reinforced timber entrance in south wall, not a floating icon.
 _wide_wall(h,-1.64,5.71,.56,-1.)
 _wide_wall(h,.645,5.71,1.89,-1.)
 h._partition_wall(Vector3(DOOR_CENTER.x,2.42,5.71),Vector3(.98,.44,.12),Vector3.FORWARD,m.entry_plaster)
 # Wallpaper facing the corridor, never on a facade nor a window reveal.
 h._inner_skin(Vector3(.025,1.32,1.95),Vector3(.13,2.64,.16),Vector3.BACK,m.entry_plaster)
 h._inner_skin(Vector3(1.285,1.32,1.95),Vector3(.49,2.64,.16),Vector3.BACK,m.entry_plaster)
 h._inner_skin(Vector3(.56,2.42,1.95),Vector3(.94,.44,.16),Vector3.BACK,m.entry_plaster)
 # Corridor-facing finish on the shared kitchen partition is on the entry
 # light layer; the kitchen owns solid wall/collision on its other side.
 for span in [Vector2(2.44,.82),Vector2(4.75,1.80)]:
  h._box(Vector3(1.523,1.32,span.x),Vector3(.012,2.64,span.y),m.entry_plaster,.002)
  h._box(Vector3(1.511,.52,span.x),Vector3(.013,1.02,span.y-.012),m.entry_dado,.003)
  h._box(Vector3(1.494,1.045,span.x),Vector3(.039,.047,span.y),m.wood_light,.008)
  h._box(Vector3(1.494,.075,span.x),Vector3(.055,.142,span.y),m.wood_dark,.008)
  h._box(Vector3(1.496,2.565,span.x),Vector3(.052,.073,span.y),m.trim,.008)
 h._box(Vector3(1.523,2.38,3.35),Vector3(.012,.52,1.0),m.entry_plaster,.002)
 for z in [2.85,3.85]:
  h._box(Vector3(1.482,1.06,z),Vector3(.047,2.18,.104),m.wood_dark,.010)
 h._box(Vector3(1.476,2.13,3.35),Vector3(.045,.095,1.115),m.wood_light,.012)
 # Hall ends at shared kitchen wall x1.59; kitchen owns that partition.
 # Wide wardrobe mirror wall and furniture are deliberately shallow.
 _mirror(h)
 _coat_rack(h)
 _shoe_bench(h)
 _key_shelf(h)
 _rugs(h)
 _fixtures(h)
 _entrance_door(h)
 _contact(h)
 
static func _long_wall(h:Node3D,x:float,z:float,length:float,sign_:float)->void:
 var m:Dictionary=h.mats
 h._partition_wall(Vector3(x,1.32,z),Vector3(.12,2.64,length),Vector3(sign_,0,0),m.entry_plaster)
 h._box(Vector3(x+sign_*.064,.52,z),Vector3(.018,1.02,length-.012),m.entry_dado,.005)
 h._box(Vector3(x+sign_*.085,1.045,z),Vector3(.043,.047,length),m.wood_light,.008)
 h._box(Vector3(x+sign_*.088,.075,z),Vector3(.055,.142,length),m.wood_dark,.008)
 h._box(Vector3(x+sign_*.082,2.565,z),Vector3(.052,.073,length),m.trim,.008)

static func _wide_wall(h:Node3D,x:float,z:float,length:float,sign_:float)->void:
 var m:Dictionary=h.mats
 h._partition_wall(Vector3(x,1.32,z),Vector3(length,2.64,.12),Vector3(0,0,sign_),m.entry_plaster)
 h._box(Vector3(x,.52,z+sign_*.064),Vector3(length-.012,1.02,.018),m.entry_dado,.005)
 h._box(Vector3(x,1.045,z+sign_*.085),Vector3(length,.047,.043),m.wood_light,.008)
 h._box(Vector3(x,.075,z+sign_*.088),Vector3(length,.142,.055),m.wood_dark,.008)
 h._box(Vector3(x,2.565,z+sign_*.082),Vector3(length,.073,.052),m.trim,.008)

static func _mirror(h:Node3D)->void:
 var m:Dictionary=h.mats
 # Old varnished frame, narrow bevelled glass, side mounting tabs.
 var p=Vector3(-1.07,1.65,4.079)
 h._box(p,Vector3(.75,1.03,.045),m.wood_dark,.033)
 h._box(p+Vector3(0,0,.026),Vector3(.66,.95,.025),m.gold,.012)
 h._box(p+Vector3(0,0,.043),Vector3(.605,.885,.013),m.entry_mirror,.022)
 for x in [-.363,.363]:
  for y in [-.48,.48]:
   h._cyl(p+Vector3(x,y,.030),.011,.010,m.bronze,Vector3(PI*.5,0,0))
 # Small ledge below for hairbrush, comb and a ceramic dish.
 h._box(Vector3(-1.07,.988,4.16),Vector3(.70,.055,.20),m.wood,.012)
 for x in [-1.34,-.81]:
  h._box(Vector3(x,.93,4.12),Vector3(.035,.12,.13),m.wood_dark,.008,Vector3(.36,0,0))
 h._cyl(Vector3(-1.20,1.029,4.16),.075,.029,m.cream_enamel,Vector3.ZERO,.088)
 h._torus(Vector3(-1.20,1.049,4.16),.079,.007,m.cream_enamel)
 h._box(Vector3(-.91,1.026,4.18),Vector3(.18,.024,.048),m.bronze,.008,Vector3(0,.29,0))
 for i in range(8):
  h._box(Vector3(-.98+float(i)*.018,1.025,4.143+float(i)*.005),Vector3(.009,.015,.045),m.bronze,.002)

static func _coat_rack(h:Node3D)->void:
 var m:Dictionary=h.mats
 # Coat rack perpendicular to mirror; horizontal dowels and shelf brackets.
 for i in range(5):
  h._box(Vector3(-1.831,1.65,4.35+float(i)*.215),Vector3(.075,1.03,.16),m.wood,.013)
 h._box(Vector3(-1.75,2.10,4.79),Vector3(.28,.071,1.13),m.wood_light,.018)
 h._box(Vector3(-1.69,1.99,4.79),Vector3(.07,.12,1.07),m.wood_dark,.012)
 for z in [4.39,4.79,5.19]:
  h._pipe(Vector3(-1.75,1.80,z),Vector3(-1.60,1.80,z),.024,m.bronze)
  h._pipe(Vector3(-1.60,1.80,z),Vector3(-1.57,1.89,z),.023,m.bronze)
  h._ellipsoid(Vector3(-1.57,1.90,z),Vector3(.053,.065,.053),m.gold)
 # Soft-tailored coat: lofted shell with unequal broad folds, tapered hem.
 var cx=-1.68
 var cz=4.77
 var loft=SurfaceTool.new()
 loft.begin(Mesh.PRIMITIVE_TRIANGLES)
 var rings:Array[Vector3]=[Vector3(1.79,.070,.145),Vector3(1.68,.112,.265),Vector3(1.40,.126,.220),Vector3(1.075,.135,.238),Vector3(.78,.145,.250)]
 var n=24
 for r in range(rings.size()-1):
  for k in range(n):
   for sample in [Vector2i(r,k),Vector2i(r+1,k),Vector2i(r+1,k+1),Vector2i(r,k),Vector2i(r+1,k+1),Vector2i(r,k+1)]:
    var rr:Vector3=rings[sample.x]
    var t:float=float(sample.y)*TAU/n
    var fold:float=1.+.065*sin(t*5.+sample.x*.61)+.045*cos(t*9.-sample.x*.43)
    loft.set_uv(Vector2(float(sample.y)/n,float(sample.x)/(rings.size()-1)))
    loft.add_vertex(Vector3(cx+rr.y*cos(t)*fold,rr.x+.016*sin(t*4.) if sample.x==rings.size()-1 else rr.x,cz+rr.z*sin(t)*fold))
 loft.generate_normals()
 loft.generate_tangents()
 h._piece(loft.commit(),m.entry_coat,Vector3.ZERO)
 for side in [-1.,1.]:
  h._ellipsoid(Vector3(-1.65,1.44,cz+side*.272),Vector3(.19,.62,.20),m.entry_sleeve,Vector3(side*.10,0,.05))
  h._box(Vector3(-1.638,1.14,cz+side*.292),Vector3(.16,.10,.15),m.entry_sleeve,.026)
 # Lapels, collar, seam and buttons are real separate shapes on coat chest.
 for side in [-1.,1.]:
  h._box(Vector3(-1.545,1.58,cz+side*.113),Vector3(.027,.27,.078),m.entry_sleeve,.010,Vector3(side*.35,0,0))
 h._box(Vector3(-1.525,1.23,cz),Vector3(.018,.58,.021),m.entry_sleeve,.005)
 for y in [1.50,1.39,1.28,1.17]:
  h._cyl(Vector3(-1.506,y,cz+.028),.017,.012,m.bronze,Vector3(0,0,PI*.5))
 # Knit scarf draped over unobstructed hook, above shoe rack.
 for i in range(2):
  h._box(Vector3(-1.65+.03*i,1.67-.12*i,5.23+.065*i),Vector3(.085,.44,.14),m.entry_scarf,.029,Vector3(.13,0,.11))
 h._box(Vector3(-1.67,1.81,5.25),Vector3(.09,.13,.23),m.entry_scarf,.036)
 # Soft cap on the shelf: curved felt body with projecting bill.
 h._ellipsoid(Vector3(-1.72,2.194,4.45),Vector3(.23,.18,.28),m.entry_sleeve)
 h._ellipsoid(Vector3(-1.58,2.148,4.45),Vector3(.20,.045,.22),m.entry_sleeve)
 # Shallow obstacles do not choke the 1.5 m clear walking aisle.
 h._floor_proxy(Vector3(-1.72,1.48,4.78),Vector3(.35,.91,1.04))

static func _shoe_bench(h:Node3D)->void:
 var m:Dictionary=h.mats
 # Shoe cabinet with routed panels and open shelf; silhouette and feet.
 var p=Vector3(-1.58,.36,4.77)
 # True hollow cabinet: back, two sides, upper partition and open shoe shelf.
 h._box(p+Vector3(-.193,0,0),Vector3(.055,.64,1.10),m.wood_dark,.012)
 for z in [-.522,.522]:
  h._box(p+Vector3(0,0,z),Vector3(.43,.64,.055),m.wood,.016)
 h._box(p+Vector3(0,.34,0),Vector3(.48,.066,1.16),m.wood_dark,.019)
 h._box(p+Vector3(0,-.012,0),Vector3(.43,.052,1.03),m.wood_dark,.013)
 h._box(p+Vector3(0,-.235,0),Vector3(.47,.055,1.10),m.wood_light,.014)
 for z in [-.28,.28]:
  var q=p+Vector3(.224,.13,z)
  h._box(q,Vector3(.035,.30,.49),m.wood_dark,.012)
  h._box(q+Vector3(.023,0,0),Vector3(.025,.25,.42),m.wood,.009)
  h._pipe(q+Vector3(.047,.065,-.09),q+Vector3(.047,.065,.09),.017,m.gold)
 for z in [-.46,.46]:
  for x in [-.14,.14]:
   h._cyl(Vector3(p.x+x,.055,p.z+z),.034,.11,m.wood_dark,Vector3.ZERO,.042)
 # Two shoes with moulded heel, toe, inset sole and curvature.
 for i in range(2):
  var q=Vector3(-1.53,.187,4.52+float(i)*.18)
  h._ellipsoid(q,Vector3(.29,.060,.16),m.rubber)
  h._ellipsoid(q+Vector3(.035,.05,0),Vector3(.245,.12,.151),m.entry_leather)
  h._ellipsoid(q+Vector3(-.072,.075,0),Vector3(.13,.135,.15),m.entry_leather)
  h._ellipsoid(q+Vector3(-.071,.133,0),Vector3(.09,.020,.10),m.dark)
  for j in range(3):
   h._pipe(q+Vector3(-.015+float(j)*.028,.105,-.027),q+Vector3(.005+float(j)*.028,.113,.027),.005,m.rug_cream)
 # A light folded cloth rests on the top, no floating loose prop.
 h._box(Vector3(-1.59,.754,5.10),Vector3(.31,.044,.23),m.entry_scarf,.025)
 h._box(Vector3(-1.58,.780,5.12),Vector3(.29,.026,.20),m.entry_fiber,.012)
 h._floor_proxy(p,Vector3(.49,.74,1.16))

static func _key_shelf(h:Node3D)->void:
 var m:Dictionary=h.mats
 # Corridor telephone-era key peg strip, mounted on side wall.
 var p=Vector3(-.027,1.52,3.17)
 h._box(p,Vector3(.036,.235,.65),m.wood_dark,.015)
 for z in [-.21,0.,.21]:
  h._pipe(p+Vector3(.008,0,z),p+Vector3(.083,0,z),.018,m.bronze)
  h._pipe(p+Vector3(.083,0,z),p+Vector3(.092,.04,z),.014,m.gold)
 for z in [-.21,.21]:
  h._torus(p+Vector3(.078,-.059,z),.032,.006,m.iron,Vector3(0,0,PI*.5))
  h._box(p+Vector3(.079,-.139,z),Vector3(.012,.115,.033),m.gold,.004)
  h._box(p+Vector3(.078,-.180,z+.021),Vector3(.014,.030,.041),m.gold,.003)
 # Enamel period switch with physical rocker: decorative, no new state.
 var z=3.70
 h._box(Vector3(-.019,1.27,z),Vector3(.052,.14,.12),m.entry_enamel,.015)
 var rocker=Node3D.new();rocker.position=Vector3(.014,1.27,z);h.add_child(rocker)
 h._box(Vector3.ZERO,Vector3(.028,.070,.066),m.trim,.010,Vector3.ZERO,rocker)
 h.register_switch("entry",rocker,rocker.position)

static func _rugs(h:Node3D)->void:
 var m:Dictionary=h.mats
 # Flat textile runners with woven border and thick fringed ends.
 h._box(Vector3(.84,.040,3.04),Vector3(.78,.023,1.57),m.entry_rug,.008)
 for x in [.50,1.18]:
  h._box(Vector3(x,.054,3.04),Vector3(.022,.003,1.48),m.entry_fiber,.001)
 for z in [2.34,3.74]:
  h._box(Vector3(.84,.054,z),Vector3(.66,.003,.022),m.entry_fiber,.001)
 for z in [2.236,3.844]:
  for i in range(16):
   h._pipe(Vector3(.47+float(i)*.047,.042,z),Vector3(.48+float(i)*.047,.032,z+signf(z-3.04)*(.04+.012*sin(i*1.7))),.004,m.entry_fiber)
 # Solid rubber-backed coir entrance mat; it actually touches the tile.
 h._box(Vector3(-.84,.038,5.25),Vector3(.99,.026,.50),m.rubber,.008)
 h._box(Vector3(-.84,.054,5.25),Vector3(.94,.010,.45),m.entry_fiber,.007)
 for i in range(9):
  h._box(Vector3(-.84,.061,5.065+float(i)*.046),Vector3(.86,.005,.012),m.entry_rug,.002)

static func _fixtures(h:Node3D)->void:
 var m:Dictionary=h.mats
 # Shallow milkglass pendants, practical sources integrated into every phase.
 for p in [Vector3(.80,2.49,2.99),Vector3(-.36,2.49,4.86)]:
  h._cyl(p+Vector3(0,.04,0),.145,.07,m.bronze)
  h._ellipsoid(p-Vector3(0,.06,0),Vector3(.34,.18,.34),m.entry_diffuser)
  h._torus(p+Vector3(0,.013,0),.16,.016,m.gold)
  var l=OmniLight3D.new()
  l.name="EntryPractical"+str(h.entry_lights.size())
  l.position=p-Vector3(0,.18,0);l.omni_range=2.85;l.omni_attenuation=1.6
  l.light_color=Color("ffe5c7");l.light_cull_mask=4;l.shadow_enabled=false
  h.add_child(l);h.entry_lights.append(l)

static func _upholstered_door()->ShaderMaterial:
 # Brown Soviet faux-leather with broad padded diamonds and dark piping.
 # The upholstery is a separate thick rounded mesh; the stitch grid is
 # inexpensive painterly material detail rather than dozens of draw calls.
 var shader=Shader.new()
 shader.code="""shader_type spatial;
 void fragment(){
 vec2 p=(UV-vec2(.5))*vec2(4.0,7.0);
 vec2 q=fract(vec2(p.x+p.y,p.y-p.x))-.5;
 float e=.5-max(abs(q.x),abs(q.y));
 float stitch=1.-smoothstep(.012,.038,e);
 float pad=smoothstep(.015,.26,e);
 float grain=.009*sin(UV.x*190.)*sin(UV.y*147.);
 vec3 leather=mix(vec3(.18,.075,.043),vec3(.29,.145,.092),pad);
 ALBEDO=mix(leather,vec3(.095,.036,.022),stitch*.68)+grain;
 ROUGHNESS=.84;
 }"""
 var m=ShaderMaterial.new();m.shader=shader;return m

static func _landing(h:Node3D)->void:
 var m:Dictionary=h.mats
 # Actual enclosed landing beyond the door, not a shallow wallpaper box.
 # Worn concrete floor, pale lime plaster, painted lower wall, rail and
 # a few stair treads visible through the narrow opening.
 var x:float=-.52
 var z:float=6.36
 h._box(Vector3(x,-.075,z),Vector3(2.70,.15,1.56),m.landing_concrete,.008)
 h._floor_proxy(Vector3(x,-.075,z),Vector3(2.70,.15,1.56))
 h._box(Vector3(x,2.645,z),Vector3(2.70,.12,1.56),m.landing_wall,.006)
 h._box(Vector3(x,1.32,7.14),Vector3(2.70,2.64,.12),m.landing_wall,.007)
 h._floor_proxy(Vector3(x,1.32,7.14),Vector3(2.70,2.64,.12))
 h._box(Vector3(x,.52,7.074),Vector3(2.68,1.04,.018),m.landing_dado,.003)
 h._box(Vector3(x,.065,7.06),Vector3(2.68,.12,.038),m.landing_trim,.004)
 for sx in [-1.87,.83]:
  var side=1. if sx<0. else -1.
  h._box(Vector3(sx,1.32,z),Vector3(.12,2.64,1.56),m.landing_wall,.006)
  h._floor_proxy(Vector3(sx,1.32,z),Vector3(.12,2.64,1.56))
  h._box(Vector3(sx+side*.066,.52,z),Vector3(.016,1.04,1.54),m.landing_dado,.003)
  h._box(Vector3(sx+side*.08,.065,z),Vector3(.04,.12,1.54),m.landing_trim,.005)
 for i in range(4):
  var top:float=.155*float(i+1)
  var p=Vector3(.41,top*.5,6.12+float(i)*.255)
  h._box(p,Vector3(.80,top,.26),m.landing_concrete,.012)
  h._floor_proxy(p,Vector3(.80,top,.26))
  h._box(Vector3(.41,top-.012,p.z-.116),Vector3(.81,.032,.038),m.landing_trim,.006)
 for i in range(3):
  var p=Vector3(-.005,.20+float(i)*.225,6.12+float(i)*.365)
  h._pipe(p,p+Vector3(0,.70,0),.021,m.landing_rail)
 h._pipe(Vector3(-.005,.90,6.12),Vector3(-.005,1.35,6.85),.032,m.landing_rail)
 # Dim common-area bulkhead and its real local light, independent of home.
 var lamp=Vector3(-.42,2.47,6.57)
 h._cyl(lamp+Vector3(0,.07,0),.142,.075,m.landing_trim)
 h._ellipsoid(lamp,Vector3(.27,.13,.27),m.landing_bulb)
 var light=OmniLight3D.new()
 light.name="StairwellPractical";light.position=lamp-Vector3.UP*.15
 light.light_color=Color("e5d5ad");light.light_energy=.24
 light.omni_range=3.0;light.omni_attenuation=1.35;light.light_cull_mask=16;light.shadow_enabled=false
 h.add_child(light)
 # Painted conduit and simple landing switch plate, no gameplay on stairs.
 h._pipe(Vector3(-1.796,2.47,6.55),Vector3(-1.796,1.36,6.55),.012,m.landing_trim)
 h._box(Vector3(-1.793,1.31,6.55),Vector3(.036,.105,.08),m.landing_trim,.009)

static func _entrance_door(h:Node3D)->void:
 var m:Dictionary=h.mats
 var x:float=DOOR_CENTER.x
 # Robust painted frame and interior trim, unlike the light bedroom leaves.
 for dx in [-.50,.50]:
  h._box(Vector3(x+dx,1.09,5.58),Vector3(.115,2.17,.23),m.entrance_frame,.012)
  h._box(Vector3(x+dx,1.09,5.455),Vector3(.132,2.17,.055),m.wood_dark,.010)
 h._box(Vector3(x,2.17,5.58),Vector3(1.13,.14,.23),m.entrance_frame,.012)
 h._box(Vector3(x,.028,5.60),Vector3(1.04,.049,.26),m.wood_dark,.007)
 h._box(Vector3(x,.056,5.60),Vector3(.96,.016,.112),m.entrance_lock,.004)
 for dx in [-.38,-.16,.16,.38]:
  h._cyl(Vector3(x+dx,.066,5.60),.009,.006,m.bronze)
 _landing(h)
 h.door_pivot=Node3D.new()
 h.door_pivot.name="EntranceDoorHinge"
 h.door_pivot.position=Vector3(x-.43,0,5.54)
 h.add_child(h.door_pivot)
 var d:Node3D=h.door_pivot
 h._box(Vector3(.43,1.06,0),Vector3(.86,2.10,.087),m.entrance_frame,.02,Vector3.ZERO,d)
 # Interior dark padded leatherette, metal upholstery studs on the welt.
 h._box(Vector3(.43,1.06,-.060),Vector3(.79,2.00,.051),m.entrance_seam,.031,Vector3.ZERO,d)
 h._box(Vector3(.43,1.06,-.092),Vector3(.70,1.91,.042),m.entrance_upholstery,.020,Vector3.ZERO,d)
 for sx in [.069,.791]:
  for y in [.16,.55,.94,1.33,1.72,1.97]:
   h._cyl(Vector3(sx,y,-.101),.012,.013,m.gold,Vector3(PI*.5,0,0),-1.,d)
 for y in [.10,2.02]:
  for sx in [.22,.43,.65]:
   h._cyl(Vector3(sx,y,-.102),.012,.013,m.gold,Vector3(PI*.5,0,0),-1.,d)
 # Outside flat painted surface, distinct from the soft upholstery.
 h._box(Vector3(.43,1.06,.051),Vector3(.79,2.0,.030),m.entrance_outer,.015,Vector3.ZERO,d)
 # Real handle, rim lock and cylinder on both accessible sides.
 for face in [-1.,1.]:
  var at:float=-.116 if face<0. else .080
  h._box(Vector3(.735,1.10,at),Vector3(.117,.235,.040),m.entrance_lock,.013,Vector3.ZERO,d)
  h._cyl(Vector3(.735,1.12,at+face*.042),.028,.065,m.bronze,Vector3(PI*.5,0,0),-1.,d)
  h._box(Vector3(.654,1.12,at+face*.078),Vector3(.18,.039,.037),m.bronze,.012,Vector3.ZERO,d)
  h._cyl(Vector3(.735,1.015,at+face*.028),.025,.016,m.gold,Vector3(PI*.5,0,0),-1.,d)
  h._box(Vector3(.735,1.015,at+face*.038),Vector3(.009,.027,.014),m.dark,.003,Vector3.ZERO,d)
  # Optical peephole: brass flange and tiny dark glass lens, no floating dot.
  h._cyl(Vector3(.43,1.61,at),.026,.028,m.bronze,Vector3(PI*.5,0,0),-1.,d)
  h._cyl(Vector3(.43,1.61,at+face*.020),.014,.016,m.dark,Vector3(PI*.5,0,0),-1.,d)
 h._box(Vector3(.718,1.36,-.122),Vector3(.118,.108,.056),m.entrance_lock,.008,Vector3.ZERO,d)
 h._cyl(Vector3(.718,1.36,-.158),.026,.028,m.bronze,Vector3(PI*.5,0,0),-1.,d)
 h._box(Vector3(.718,1.36,-.182),Vector3(.065,.027,.018),m.bronze,.007,Vector3(0,0,.2),d)
 for y in [.33,1.74]:
  h._cyl(Vector3(.008,y,.010),.022,.18,m.entrance_lock,Vector3.ZERO,-1.,d)
 # The collision proxy is carried by the hinge. During departure the FPS
 # controller is locked, but the physical door still really rotates.
 var collider=AnimatableBody3D.new()
 collider.name="EntranceLeafCollision"
 collider.collision_layer=h.LAYER;collider.collision_mask=0;collider.sync_to_physics=false
 collider.position=Vector3(.43,1.06,0)
 var shape=CollisionShape3D.new();var cube=BoxShape3D.new();cube.size=Vector3(.88,2.14,.12)
 shape.shape=cube;collider.add_child(shape);d.add_child(collider)

static func _contact(h:Node3D)->void:
 # Shared contact shader keeps the shoe cabinet seated without costly shadows.
 var sh=Shader.new()
 sh.code="""shader_type spatial;
 render_mode unshaded,cull_disabled,depth_draw_never,blend_mix;
 void fragment(){
 vec2 d=(UV-vec2(.5))*2.;
 float e=1.-smoothstep(.07,1.,mix(length(d),max(abs(d.x),abs(d.y)),.35));
 ALBEDO=vec3(.11,.085,.064);
 ALPHA=e*.22+pow(e,3.)*.085;
 }"""
 var m=ShaderMaterial.new();m.shader=sh
 for q in [Vector4(-1.58,4.77,.68,1.32),Vector4(-.84,5.22,1.14,.67)]:
  var pl=PlaneMesh.new();pl.size=Vector2(q.z,q.w)
  h._piece(pl,m,Vector3(q.x,.031,q.y))

const LIGHT_POWER={"day":.20,"dawn":.36,"night":.78,"evening":.53}
static func set_phase(h:Node3D,phase:String)->void:
 set_phase_mix(h,phase,phase,0.)
static func set_phase_mix(h:Node3D,a:String,b:String,t:float)->void:
 var power:=lerpf(float(LIGHT_POWER.get(a,.53)),float(LIGHT_POWER.get(b,.53)),t)
 h.mats.entry_diffuser.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED if h.light_is_on("entry") else BaseMaterial3D.SHADING_MODE_PER_PIXEL
 h.mats.entry_diffuser.emission_energy_multiplier=.09 if h.light_is_on("entry") else 0.
 for l in h.entry_lights:l.light_energy=power if h.light_is_on("entry") else 0.
