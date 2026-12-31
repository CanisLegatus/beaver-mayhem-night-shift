extends RefCounted
## Compact pre-baked exterior props. Original playable hulls/grip positions
## remain authoritative; these are detailed visual surfaces only.
const ContactAO=preload("res://scripts/nightshift/art/lighting/contact_shadow.gd")
const ASSETS="res://assets/nightshift/art/props/exterior/"
const SKIP=preload(ASSETS+"depot_skip.res")
const REFUSE:Array[ArrayMesh]=[
 preload(ASSETS+"refuse_0.res"),preload(ASSETS+"refuse_1.res"),preload(ASSETS+"refuse_2.res")]
const SKIP_COLOR=preload(ASSETS+"skip_color.png")
const SKIP_NORMAL=preload(ASSETS+"skip_normal.png")
const SKIP_ORM=preload(ASSETS+"skip_orm.png")
const REFUSE_COLOR=preload(ASSETS+"refuse_color.png")
const REFUSE_NORMAL=preload(ASSETS+"refuse_normal.png")
const REFUSE_ORM=preload(ASSETS+"refuse_orm.png")

static func _pbr(label:String,albedo:Texture2D,normal:Texture2D,orm:Texture2D,vertex_paint:bool)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.resource_name=label
 m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 m.texture_repeat=false
 m.albedo_texture=albedo
 m.vertex_color_use_as_albedo=vertex_paint
 m.vertex_color_is_srgb=true
 m.normal_enabled=true;m.normal_texture=normal;m.normal_scale=.28
 m.roughness=1.;m.roughness_texture=orm;m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
 m.metallic=1.;m.metallic_texture=orm;m.metallic_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_BLUE
 # Broad AO is already painted into the pigment atlas; avoid another AO
 # sample in the mobile shader. The packed red channel remains authored.
 m.metallic_specular=.42
 return m

static func skip(parent:Node3D)->MeshInstance3D:
 var n:=MeshInstance3D.new();n.name="NSExteriorOpenSkip"
 n.mesh=SKIP;n.position=Vector3(3.94,0.,-13.30)
 n.material_override=_pbr("NS/depots/hand-painted skip",SKIP_COLOR,SKIP_NORMAL,SKIP_ORM,true)
 # Collision remains original exact batched waste-yard triangles.
 n.set_meta("guard_walk_collider",true)
 parent.add_child(n)
 # Reuse the pre-existing diffuse contact mesh and shader, scaled to the
 # physical skip base. Its original steel runners remain the colliders.
 ContactAO.attach_sack(n)
 var shade:=n.get_node("NSSackContactAO") as MeshInstance3D
 shade.scale=Vector3(3.12,1.,1.70)
 shade.position.y=.044
 shade.name="NSDepotSkipContactAO"
 return n

static func sack_material()->StandardMaterial3D:
 var m:=_pbr("NS/refuse/hand-painted polyethylene",REFUSE_COLOR,REFUSE_NORMAL,REFUSE_ORM,false)
 m.metallic=0.;m.normal_scale=.29;m.metallic_specular=.52
 m.roughness=.73;m.albedo_color=Color("#d7e0df")
 m.emission_enabled=true;m.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
 m.emission_texture=m.albedo_texture;m.emission=Color("#52677b")
 m.emission_energy_multiplier=0.
 return m
