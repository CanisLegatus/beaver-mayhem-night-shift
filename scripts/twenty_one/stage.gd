extends Node3D
const NightJoinery=preload("res://scripts/nightshift/art/minigames_ui/joinery.gd")
const Craft=preload("res://scripts/visual/interior_craft.gd")
const Rules=preload("res://scripts/twenty_one/rules.gd")
const PrintedCard=preload("res://scripts/cards/spatial/card_visual_3d.gd")
const FELT_Y:=1.11
var camera:Camera3D
const Seated=preload("res://scripts/nightshift/art/minigames_ui/seated_opponent.gd")
const ClubSeat=preload("res://scripts/nightshift/art/minigames_ui/club_seat.gd")
var dealer_model:Node3D
var player_cards:Array[Node3D]=[]
var dealer_cards:Array[Node3D]=[]
var art:Dictionary={}
var _lights:Array[OmniLight3D]=[]
var _t:=0.0
var _chips:Node3D

func _mat(color:String,metal:=0.0,emit:=0.0)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.albedo_color=Color(color);m.metallic=metal;m.roughness=.42 if metal>0 else .76
 if emit>0:
  m.emission_enabled=true;m.emission=Color(color);m.emission_energy_multiplier=emit
 return m

func _mesh(parent:Node3D,mesh:Mesh,p:Vector3,mat:Material)->MeshInstance3D:
 var n:=MeshInstance3D.new()
 n.mesh=mesh;n.material_override=mat
 parent.add_child(n);n.position=p
 return n

func _box(parent:Node3D,p:Vector3,dim:Vector3,mat:Material)->MeshInstance3D:
 var m:=NightJoinery.block(dim)
 return _mesh(parent,m,p,mat)

func _cyl(parent:Node3D,p:Vector3,h:float,r:float,mat:Material,upper:=-1.0)->MeshInstance3D:
 var m:=CylinderMesh.new()
 m.height=h;m.bottom_radius=r;m.top_radius=r if upper<0 else upper
 m.radial_segments=24;m.rings=0
 return _mesh(parent,m,p,mat)

func _label(parent:Node3D,value:String,p:Vector3,scale_px:float,ink:Color,flat:=true)->Label3D:
 var n:=Label3D.new()
 n.text=value;n.font_size=54;n.pixel_size=scale_px;n.outline_size=0;n.modulate=ink
 n.no_depth_test=false
 parent.add_child(n);n.position=p
 if flat:n.rotation_degrees.x=-90
 return n

func setup()->void:
 art.wood=NightJoinery.finish(&"old_wood",Color("#8c8388"))
 art.burl=NightJoinery.finish(&"lacquered_wood",Color("#e4c3a9"))
 art.gold=NightJoinery.finish(&"brass",Color.WHITE)
 art.felt=preload("res://scripts/nightshift/art/minigames_ui/felt.gd").material()
 art.shadow=_mat("#181527")
 art.velvet=NightJoinery.finish(&"fabric",Color("#c88580"),.91)
 art.cream=_mat("#f6e6c8")
 art.back=_mat("#343062")
 art.milk=_mat("#e3d9bf",0,.1)
 art.lamp=_mat("#ffca7f",0,1.7)
 var env:=WorldEnvironment.new()
 env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR
 env.environment.background_color=Color("#18283d")
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.environment.ambient_light_color=Color("#9db2c9")
 env.environment.ambient_light_energy=.52
 add_child(env)
 _salon()
 _table()
 _seat()
 _lamp(Vector3(0,3.3,.6),Color("#ffd095"),3.4,5.0)
 _lamp(Vector3(-2.2,1.85,-2.0),Color("#d69781"),1.25,4.2)
 _lamp(Vector3(2.4,1.75,-1.6),Color("#80a3f2"),1.2,3.9)
 camera=Camera3D.new()
 camera.fov=45;camera.near=.05
 add_child(camera);camera.position=Vector3(0,2.48,2.28)
 camera.look_at(Vector3(0,1.19,-.48))
 camera.current=true

func _salon()->void:
 _box(self,Vector3(0,-.05,0),Vector3(9,.1,9),art.shadow)
 for i in range(-11,12):
  var w:=_mat("#492c2e" if i%2==0 else "#563338")
  _box(self,Vector3(i*.36,.003,0),Vector3(.35,.022,7),w)
 _box(self,Vector3(0,1.65,-3.02),Vector3(8.9,3.3,.16),art.shadow)
 for x in [-3.8,3.8]:
  _box(self,Vector3(x,1.65,-.1),Vector3(.16,3.3,6),art.wood)
 _box(self,Vector3(0,.58,-2.90),Vector3(8.0,1.1,.08),art.wood)
 Craft.mount(self,"club_honours")
 _box(self,Vector3(0,1.07,-2.84),Vector3(7.9,.055,.085),art.gold)
 _box(self,Vector3(0,2.78,-2.87),Vector3(2.13,.63,.075),art.wood)
 _box(self,Vector3(0,2.80,-2.815),Vector3(1.98,.52,.055),art.felt)
 _label(self,"САЛОН  ·  XXI",Vector3(0,2.80,-2.78),.0027,Color("#ffdd99"),false)
 for x in [-2.55,2.55]:
  Craft.mount(self,"keepers_cabinet",Vector3(x,0,-2.62),Vector3(.65,1.02,1.2))
  Craft.mount(self,"reading_lamp",Vector3(x,.91,-2.62))
 Craft.mount(self,"salon_chandelier",Vector3(0,2.95,-.3))

func _table()->void:
 Craft.mount(self,"card_salon")
 for p in [[1.076,1.90,1.20,art.wood],[1.103,1.80,1.10,art.felt]]:
  var t:=_cyl(self,Vector3(0,p[0],0),.025,1.0,p[3]);t.scale=Vector3(p[1],1,p[2])
 _label(self,"О Ч К О",Vector3(0,FELT_Y+.012,.04),.00155,Color("#a87868"))
 for at in [Vector3(-1.36,FELT_Y+.008,-.18),Vector3(1.36,FELT_Y+.008,-.18)]:
  var tray:=_cyl(self,at,.012,.155,art.gold)
  tray.scale.z=.8
 _chips=Node3D.new();add_child(_chips)
 _box(self,Vector3(-1.06,FELT_Y+.036,-.71),Vector3(.30,.05,.42),art.back)
 _box(self,Vector3(-1.06,FELT_Y+.067,-.71),Vector3(.28,.012,.40),art.gold)
 var closed_pack:=MeshInstance3D.new();closed_pack.name="SalonPrintedStock"
 closed_pack.mesh=PrintedCard._mesh(52);closed_pack.scale=Vector3.ONE*.285
 add_child(closed_pack);closed_pack.position=Vector3(-1.06,FELT_Y+.074,-.71)

func _seat()->void:
 ClubSeat.mount(self,Vector3(0,.01,-1.80),Vector3(.82,1.40,1.47))
 set_dealer(0)

func set_dealer(which:int)->void:
 var row:Dictionary=Rules.DEALERS[which]
 if is_instance_valid(dealer_model):
  remove_child(dealer_model)
  dealer_model.queue_free()
 dealer_model=Seated.mount(self,int(row.portrait),Vector3(0,.035,-1.64),FELT_Y)

func _lamp(p:Vector3,tint:Color,energy:float,reach:float)->void:
 var n:=OmniLight3D.new()
 add_child(n);n.position=p
 n.light_color=tint;n.omni_range=reach;n.light_energy=energy
 n.set_meta("strength",energy)
 _lights.append(n)

func set_bank(chips:int)->void:
 for c in _chips.get_children():_chips.remove_child(c);c.queue_free()
 if chips<=0:return
 var count:=clampi(3+floori(chips/12.0),3,12)
 var red:=_mat("#ac3957")
 for i in range(count):
  var x:=1.30 if i%2==0 else 1.47
  var y:=FELT_Y+.02+floori(i/2.0)*.025
  _cyl(_chips,Vector3(x,y,.10),.025,.064,red if i%2==0 else art.gold)
  _cyl(_chips,Vector3(x,y+.013,.10),.003,.039,art.milk)

func clear_cards()->void:
 for row in [player_cards,dealer_cards]:
  for card:Node3D in row:
   card.hide();card.queue_free()
  row.clear()

func deal(value:int,to_dealer:bool,covered:bool)->void:
 var row:=dealer_cards if to_dealer else player_cards
 var index:=row.size()
 var item:=_make_card(value,covered)
 row.append(item)
 item.position=Vector3(-1.06,FELT_Y+.086,-.71)
 item.rotation.y=.13
 var target:=Vector3(-.63+index*.263,FELT_Y+.0065+index*.0015,-.66 if to_dealer else .23)
 var tw:=create_tween()
 tw.tween_property(item,"position",target+Vector3(0,.15,0),.12)
 tw.parallel().tween_property(item,"rotation:y",-.09+index*.027,.23)
 tw.tween_property(item,"position",target,.12)

func reveal(value:int,index:int)->void:
 if index<0 or index>=dealer_cards.size():return
 var card:=dealer_cards[index]
 var tw:=create_tween()
 tw.tween_property(card,"scale:x",.015,.11)
 tw.tween_callback(func():
  for n in card.get_children():card.remove_child(n);n.queue_free()
  _paint_card(card,value,false))
 tw.tween_property(card,"scale:x",1.0,.12)

func _make_card(value:int,covered:bool)->Node3D:
 var item:=Node3D.new();add_child(item)
 _paint_card(item,value,covered)
 return item

func _paint_card(item:Node3D,value:int,covered:bool)->void:
 # Same physical printing used by the guard desk and card tables,
 # mapped from the 36-card salon deck's suit and rank order.
 const SUIT_TO_PRINT:=[2,3,1,0]
 var rank:int=value%9+6
 var face_id:int=SUIT_TO_PRINT[value/9]*13+(0 if rank==14 else rank-1)
 var face:=MeshInstance3D.new();face.name="SalonPrintedCard"
 face.mesh=PrintedCard._mesh(52 if covered else face_id)
 face.scale=Vector3.ONE*.285
 item.add_child(face)


func _process(dt:float)->void:
 _t+=dt
 for i in range(_lights.size()):
  var n:=_lights[i];n.light_energy=float(n.get_meta("strength"))*(1.0+.018*sin(_t*4.1+i*2))
