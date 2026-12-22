extends Node
## All fitting state lives on the physical weapon, including after a drop.
const Sounds = preload("sounds.gd")
const Handling = preload("handling.gd")
var handling: Handling
var gun:Weapon
var bolt:Node3D
var cover:Node3D
var travel:=0.0
var pump_grip:Node3D
var pump_rest:=0.0
var wrist_rest:=0.0
var optic:Node2D
var lamp:SpotLight3D
# Mode belongs to the rail, including through drop, recovery and hand swaps.
enum LightMode { AUTO, ON, OFF }
var light_mode := LightMode.AUTO
var night
var laser:RayCast3D
var spot:MeshInstance3D

class AimMark extends Node2D:
	var precision:=false
	func _draw():
		var edge=Color(0.09,0.04,0.03,0.85)
		if precision:
			var arms=PackedVector2Array([Vector2(-6,4),Vector2.ZERO,Vector2(6,4)])
			draw_polyline(arms,edge,4.8,true)
			draw_polyline(arms,Color("ffac46"),2.5,true)
			draw_line(Vector2(0,7),Vector2(0,11),Color("ffac46"),1.5,true)
		else:
			draw_circle(Vector2.ZERO,3.8,edge,true,-1.0,true)
			draw_circle(Vector2.ZERO,2.65,Color("ff4131"),true,-1.0,true)
			draw_circle(Vector2.ZERO,1.0,Color("ffdfb0"),true,-1.0,true)

func setup(w:Weapon) -> void:
	gun=w
	process_priority=80
	set_process(false)

func configure_model(model:Node3D,key:String):
	bolt=model.get_node_or_null("ChargingHandle")
	cover=model.get_node_or_null("FeedCover")
	handling=Handling.new()
	handling.setup(gun,key,gun.recoil)
	travel={"claw":0.0,"regent":0.027,"vector":0.065,"falcon":0.08,"warden":0.070,"atlas":0.070,"pike":0.09,"jackal":0.06,"swift":0.065,"bison":0.064,"sable":0.0,"rook":0.027,"hush":0.037,"kestrel":0.060,"lynx":0.045,"argus":0.08}[key]
	set_process(true)

func install(id:String,model:Node3D):
	match id:
		"vertical","angled":
			var hand=model.get_node("Support") as Marker3D
			# Keep the stock marker for animation tracks. In particular the pump
			# shotgun rig rewrites that node's pose on every physics frame.
			var mount=Marker3D.new()
			mount.name="FittedWrist"
			mount.transform=model.transform*hand.transform
			gun.add_child(mount)
			gun.offhand_point=mount
			gun.use_offhand=true
			if gun.get_meta("fk_base",gun.id)=="izh":
				pump_grip=model
				pump_rest=model.position.y
				wrist_rest=gun.offhand_point.position.y
				if not is_instance_valid(bolt):travel=0.1117
				set_process(true)
			gun.recoil*=0.78 if id=="vertical" else 0.90
			if id=="angled":gun.bullet_spread*=0.85
		"wrap":
			gun.grip_strength*=1.12
			gun.recoil*=0.94
		"cheek":
			gun.bullet_spread*=0.9
			gun.recoil*=0.85
		"pad":gun.recoil*=0.88
		"well":gun.mag_insert_speed*=0.70
		"dot","prism":
			gun.bullet_spread*=0.80 if id=="dot" else 0.68
			gun.recoil*=0.95 if id=="dot" else 0.92
			var mark=AimMark.new()
			mark.name="AimMark"
			mark.precision=id=="prism"
			mark.hide()
			add_child(mark)
			optic=mark
			set_process(true)
		"brake","can":
			# Keep the native shot origin, flash and crosshair on the outlet.
			gun.muzzle_point.position=model.transform*model.get_node("Tip").position
			if id=="brake":
				gun.recoil*=0.82
			else:
				Sounds.apply(gun,gun.get_meta("fk_model",gun.id),true)
				gun.muzzle_light.hide()
				gun.bullet_velocity*=0.92
				gun.recoil*=0.90
				set_process(true)
		"light":
			lamp=model.get_node("Light")
			set_process(true)
		"laser":
			gun.bullet_spread*=0.88
			laser=RayCast3D.new()
			laser.name="AimLaser"
			model.get_node("Emitter").add_child(laser)
			laser.target_position=Vector3.UP*45
			laser.collision_mask=gun.crosshair_raycast.collision_mask
			laser.add_exception(gun)
			laser.enabled=false
			spot=MeshInstance3D.new()
			var mesh=SphereMesh.new()
			mesh.radius=0.012
			mesh.height=0.024
			mesh.radial_segments=8
			mesh.rings=4
			var surface=StandardMaterial3D.new()
			surface.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			surface.albedo_color=Color("ff3022")
			surface.emission_enabled=true
			surface.emission=Color(2,0.08,0.04)
			mesh.material=surface
			spot.mesh=mesh
			spot.name="LaserPoint"
			spot.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			spot.hide()
			model.add_child(spot)
			set_process(true)

func _process(_delta:float):
	if handling: handling.update_aim()
	var held:bool=is_instance_valid(gun.anchor_master) and gun.anchor_master is Arm and gun.is_visible_in_tree()
	if is_instance_valid(cover):
		cover.rotation.x=-1.30*clampf(float(gun.anim_slide_manager.get("parameters/cover/blend_position")),0.0,1.0)
	if is_instance_valid(bolt) or is_instance_valid(pump_grip):
		var blend=gun.anim_slide_manager.get(gun.slide_anim_parameter_path)
		if blend is float:
			var shift=-travel*clampf(blend,0.0,1.0)
			if is_instance_valid(bolt):bolt.position.y=shift
			if is_instance_valid(pump_grip):
				pump_grip.position.y=pump_rest+shift
				gun.offhand_point.position.y=wrist_rest+shift
	if gun.has_node("FK_can") or gun.id == "fk_claw":gun.muzzle_light.visible=false
	if lamp:
		var carrier: Human = gun.anchor_master.human if held else null
		var usable := is_instance_valid(carrier) and carrier.alive and not carrier.is_arrested and gun.is_attached
		var raised := false
		if usable and light_mode == LightMode.AUTO:
			raised = carrier.input_movement_state == 2 if carrier.id == Network.steam_id else is_instance_valid(night) and night.aiming.has(carrier.id)
		lamp.visible = usable and (light_mode == LightMode.ON or raised)
	if laser:
		laser.enabled=held
		spot.visible=held and laser.is_colliding()
		if spot.visible:
			spot.global_position=laser.get_collision_point()+laser.get_collision_normal()*0.006
	if optic:
		var cam=get_viewport().get_camera_3d()
		optic.visible=held and gun.crosshair.is_visible_in_tree() and Network.is_authority(gun) and is_instance_valid(cam) and not Globals.hud_hidden and not cam.is_position_behind(gun.crosshair.global_position)
		if optic.visible:
			optic.global_position=cam.unproject_position(gun.crosshair.global_position)
