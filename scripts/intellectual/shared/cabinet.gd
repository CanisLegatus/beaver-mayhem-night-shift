extends Node3D
## Physical collection, canonical item ownership stays in Store. This class
## does not instantiate gameplay state or replace missing inventory.
const Paint=preload("res://scripts/nightshift/art/materials/paint.gd")
const Registry=preload("res://scripts/intellectual/shared/registry.gd")
const Store=preload("res://scripts/intellectual/shared/store.gd")
const CABINET=preload("res://assets/intellectual/shared/intellectual_cabinet.glb")
const TARGET_PREFIX:="int_slot_"
const ANCHOR_PREFIX:="cabinet:"
const WIDTH:=.955
const HEIGHT:=1.108
const DEPTH:=.195
const PICK_RADIUS:=.068
var _store:Dictionary={}
var _location:=""
var _model:Node3D
var _cases:Dictionary={}
var _markers:Dictionary={}

func setup(store:Dictionary,location:String)->void:
	_store=store;_location=location
	if not is_instance_valid(_model):
		_model=CABINET.instantiate() as Node3D
		_model.name="PhysicalIntellectualCollection"
		add_child(_model)
		_finish(_model)
		for row:Dictionary in Registry.rows():
			var id:String=row.id
			var box:=_model.find_child("Case_"+id,true,false) as Node3D
			var mark:=_model.find_child("Target_"+id,true,false) as Node3D
			if box==null or mark==null:
				push_error("Missing modeled cabinet item: "+id)
				continue
			_cases[id]=box;_markers[id]=mark
	refresh()

func _game(key:String)->String:
	if key.begins_with(TARGET_PREFIX):return key.trim_prefix(TARGET_PREFIX)
	if key.begins_with(ANCHOR_PREFIX):return key.trim_prefix(ANCHOR_PREFIX)
	return key

func instance_for(key:String)->String:
	var game:=_game(key)
	if Registry.row(game).is_empty():return ""
	var record:=Store.at(_store,_location,ANCHOR_PREFIX+game)
	if record.is_empty() or String(record.get("game",""))!=game:return ""
	return String(record.id)

func refresh()->void:
	for game:String in _cases:
		var box:Node3D=_cases[game]
		box.visible=not instance_for(game).is_empty()

func targets()->Dictionary:
	var out:Dictionary={}
	for id:String in _markers:
		var marker:Node3D=_markers[id]
		out[TARGET_PREFIX+id]=[marker.global_position,PICK_RADIUS]
	return out

func anchor_for(key:String)->String:
	var id:=_game(key)
	return ANCHOR_PREFIX+id if not Registry.row(id).is_empty() else ""


# Keep printed sleeves, the 21 identifying colours, case nodes and their targets intact.
func _finish(cab:Node3D)->void:
	var types:Dictionary={"Aged oiled timber, end grain":&"old_wood","Hand-rubbed cabinet walnut":&"lacquered_wood","Patinated brass corners":&"brass","Blackened steel mount":&"steel","Dusty olive felt lining":&"fabric","Dark case backing, rubbed":&"leather"}
	for part:MeshInstance3D in cab.find_children("*","MeshInstance3D",true,false):
		if not part.mesh:continue
		for i in part.mesh.get_surface_count():
			var source:=part.mesh.surface_get_material(i)
			if source and types.has(source.resource_name):
				part.set_surface_override_material(i,Paint.get_material(types[source.resource_name],1))
