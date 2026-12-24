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
var scope: PikeScope
var sight: RifleSight
var base_stats := {}
var original_wrist: Node3D
var original_offhand: bool
var original_tip: Vector3
var original_flash: String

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
	if key == "pike": scope = PikeScope.new(gun,model)
	else: sight = RifleSight.new(gun,model)
	travel={"claw":0.0,"regent":0.027,"vector":0.065,"falcon":0.08,"warden":0.070,"atlas":0.070,"pike":0.09,"jackal":0.06,"swift":0.065,"bison":0.064,"sable":0.0,"rook":0.027,"hush":0.037,"kestrel":0.060,"lynx":0.045,"argus":0.08}[key]
	set_process(true)

# Rebuild just the attachment multipliers from the stock or Field Kit
# profile. Keep handling, shot history, chamber and animation bindings live.
func _apply_stats(id:String):
	match id:
		"vertical","angled":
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
		"brake":gun.recoil*=0.82
		"can":
			gun.bullet_velocity*=0.92
			gun.recoil*=0.90
		"laser":gun.bullet_spread*=0.88

func install(id:String,model:Node3D):
	if base_stats.is_empty():
		for key in ["recoil","bullet_spread","grip_strength","mag_insert_speed","bullet_velocity"]:
			base_stats[key]=gun.get(key)
	_apply_stats(id)
	if sight: sight.fit(model)
	if scope:
		var body := model.get_node("Body") as MeshInstance3D
		scope.pieces[body] = body.position
	match id:
		"vertical","angled":
			original_wrist=gun.offhand_point
			original_offhand=gun.use_offhand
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
		"dot","prism":
			var mark=AimMark.new()
			mark.name="AimMark"
			mark.precision=id=="prism"
			# This is a post-camera projection. Drawing the previous physics
			# sample makes the mark trail the aperture by a whole frame.
			if sight: mark.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			mark.hide()
			add_child(mark)
			optic=mark
			set_process(true)
		"brake","can":
			# Keep the native shot origin, flash and crosshair on the outlet.
			original_tip=gun.muzzle_point.position
			original_flash=gun.muzzle_flash_effect
			gun.muzzle_point.position=model.transform*model.get_node("Tip").position
			if id=="can":
				Sounds.apply(gun,gun.get_meta("fk_model",gun.id),true)
				gun.muzzle_light.hide()
				set_process(true)
		"light":
			lamp=model.get_node("Light")
			set_process(true)
		"laser":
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

func uninstall(id:String,model:Node3D,remaining:Array):
	for aiming in [scope,sight]:
		if aiming:
			aiming.clear()
			aiming.pieces.erase(model.get_node("Body"))
	match id:
		"vertical","angled":
			pump_grip=null
			var mounted=gun.offhand_point
			gun.offhand_point=original_wrist
			gun.use_offhand=original_offhand
			if is_instance_valid(mounted) and mounted.name=="FittedWrist":mounted.free()
		"dot","prism":
			if is_instance_valid(optic):optic.free()
			optic=null
		"brake","can":
			gun.muzzle_point.position=original_tip
			gun.muzzle_flash_effect=original_flash
		"light":
			lamp=null
			light_mode=LightMode.AUTO
		"laser":
			laser=null
			spot=null
	model.free()
	for key in base_stats:gun.set(key,base_stats[key])
	for part in remaining:_apply_stats(part)

func _process(_delta:float):
	if handling: handling.update_aim()
	var held:bool=is_instance_valid(gun.anchor_master) and gun.anchor_master is Arm and gun.is_visible_in_tree()
	if scope: scope.track(gun,_delta,held)
	if sight and optic: sight.track(gun,_delta,held)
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

# The Hunter rig eases the player's eye toward the stock. A few centimetres
# of lag can move the entire magnified image past the edge of the screen.
# Correct only the local first-person meshes. The barrel, hands, zoom marker,
# attachment mounts, collisions and player camera stay on their original rig.
class PikeScope extends RefCounted:
	var lens: MeshInstance3D
	var image: Camera3D
	var camera_mount: Marker3D
	var pieces := {}
	var blend := 0.0

	func _init(w: Weapon, model: Node3D):
		lens = w.get_node("ScopeViewport")
		camera_mount = lens.get_node("CameraPosition")
		image = lens.get_node("SubViewport").get_camera_3d()
		for part in [model, lens, w.get_node("scope_back")]:
			pieces[part] = part.position
		w.detached.connect(clear)

	func clear():
		if blend == 0.0: return
		blend = 0.0
		for part in pieces:
			if is_instance_valid(part): part.position = pieces[part]

	func track(w: Weapon, delta: float, held: bool):
		var carrier: Human = w.anchor_master.human if held else null
		if not (is_instance_valid(carrier) and carrier.alive and Network.is_authority(w)
				and is_instance_valid(carrier.player) and not carrier.is_ragdoll
				and carrier.input_movement_state == 2 and carrier.blindfire_dir.is_zero_approx()
				and carrier.player.input_thirdperson_state == 0 and is_instance_valid(image)):
			clear()
			return
		var view := carrier.player.camera as Camera3D
		if not is_instance_valid(view) or not view.is_current():
			clear()
			return
		var eye := view.global_transform
		var glass := w.global_transform * Transform3D(lens.basis, pieces[lens])
		var rel := eye.affine_inverse() * glass.origin
		var relief := glass.origin.distance_to(w.zoom_point.global_position)
		if rel.length() > 0.38 or (blend == 0.0 and -rel.z < view.near):
			clear()
			return
		blend = minf(1.0, blend + delta * 6.0)
		# Keep a little natural movement and kick, including during cycling.
		var rest := Vector3(0, 0, -relief)
		var goal := rest + ((rel - rest) * 0.10).limit_length(0.007)
		var shift := w.global_basis.inverse() * (eye.basis * (goal - rel)) * blend
		for part in pieces:
			# A fitted grip may have its own rotated mounting frame.
			var mount := part.get_parent() as Node3D
			part.position = pieces[part] + (shift if mount == w else mount.basis.inverse() * shift)

		# CameraPosition is a child of the moving eyepiece. Sample the
		# original objective position, and show the same next-shot center
		# as the barrel instead of filtering the sight picture behind input.
		var pose := glass * camera_mount.transform
		var ray := w.crosshair_raycast
		var direction := (ray.global_basis * ray.target_position).normalized()
		pose.basis = Basis.looking_at(direction, pose.basis.y)
		image.global_transform = pose

# Different base rigs have off-centre aim poses. Move the local artwork
# as one rifle, sighting through both rims at the game's own impact marker.
# No hand targets, collision bodies, ballistic rays or camera settings move.
class RifleSight extends RefCounted:
	var pieces := {}
	var eye: Vector3
	var hand_depth: float
	var reticle: Node3D
	var reticle_top: bool
	var reticle_mode: Node.PhysicsInterpolationMode
	var ammo: MeshInstance3D
	var ammo_rest: Transform3D
	var blend := 0.0
	var correction := Transform3D.IDENTITY

	func _init(w: Weapon, model: Node3D):
		reticle = w.crosshair
		reticle_top = reticle.top_level
		reticle_mode = reticle.physics_interpolation_mode
		# Resting first-person receiver depths for each underlying arm rig.
		match w.get_meta("fk_base",""):
			"pm","aps": hand_depth = 0.43
			"aks","kedr","izh": hand_depth = 0.14
			"mp": hand_depth = 0.15
			"bubenka": hand_depth = 0.17
			"akms","toz": hand_depth = 0.11
			_: hand_depth = 0.16
		pieces[model] = model.transform
		w.detached.connect(clear)
		w.tree_exiting.connect(clear)

	func fit(mount: Node3D):
		var body := mount.get_node("Body") as Node3D
		pieces[body] = body.transform
		var rear := mount.get_node_or_null("Eye") as Marker3D
		if rear: eye = mount.transform * rear.position

	func clear():
		if blend == 0.0: return
		blend = 0.0
		if is_instance_valid(reticle):
			reticle.top_level = reticle_top
			reticle.physics_interpolation_mode = reticle_mode
		for part in pieces:
			if is_instance_valid(part):
				part.top_level = false
				part.transform = pieces[part]
				part.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
		if is_instance_valid(ammo):
			ammo.top_level = false
			ammo.transform = ammo_rest
			ammo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
		ammo = null

	func track(w: Weapon, delta: float, held: bool):
		var h: Human = w.anchor_master.human if held else null
		if not (is_instance_valid(h) and h.alive and not h.is_arrested and not h.is_ragdoll
				and Network.is_authority(w) and is_instance_valid(h.player)
				and (not w.use_offhand or w.offhand_point_occupied)
				and h.player.input_thirdperson_state == 0 and h.blindfire_dir.is_zero_approx()
				and not h.armR_manager.is_occupied_with_action and not h.armL_manager.is_occupied_with_action):
			clear()
			return
		var cam := h.player.camera as Camera3D
		if not is_instance_valid(cam) or not cam.is_current():
			clear()
			return
		var aiming := h.input_movement_state == 2
		if aiming:
			var target := w.crosshair.global_position
			var view := cam.get_camera_transform()
			var ahead := (target - view.origin).normalized()
			# The Regent can kick the aim mark above the viewport for two
			# ticks. Keep tracking it through recoil instead of replaying the
			# raise animation as the dot returns. Never track behind the eye.
			var limit := 0.55 if blend >= 1.0 else 0.8
			if ahead.dot(-view.basis.z) < limit or ahead.dot(w.global_basis.y) < limit:
				clear()
				return
			# Fixed eye relief in camera space avoids the stock pumping
			# toward the eye. Retain real aim movement and recoil.
			var right := ahead.cross(view.basis.y).normalized()
			var frame := Basis(right, ahead, right.cross(ahead))
			var depth := maxf(0.14, hand_depth + eye.y)
			var point := view.origin + ahead * (depth / ahead.dot(-view.basis.z))
			var desired := Transform3D(frame,point - frame * eye)
			correction = w.global_transform.affine_inverse() * desired
		if not aiming and blend <= delta * 9.0:
			clear()
			return
		blend = move_toward(blend, 1.0 if aiming else 0.0, delta * 9.0)
		var offset := Transform3D.IDENTITY.interpolate_with(correction,blend)
		# Keep the four native spread ticks in the same rendered frame
		# as the coloured mark. The game still positions and sizes them.
		reticle.top_level = true
		reticle.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		for part in pieces:
			var parent := part.get_parent() as Node3D
			var base := Transform3D.IDENTITY if parent == w else parent.transform
			# Apply this after the camera has already interpolated. Another
			# physics tick of latency would leave the rim behind the reticle.
			part.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			part.top_level = true
			part.global_transform = w.global_transform * offset * base * pieces[part]
		# The removable magazine has a separate physics body. Its mesh
		# was built in the same frame as FieldKitModel (see ammo.gd).
		var mag := w.find_attachment("magazine") as Item
		if is_instance_valid(ammo) and ammo.get_parent() != mag:
			ammo.top_level = false
			ammo.transform = ammo_rest
			ammo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
			ammo = null
		if mag and not is_instance_valid(ammo):
			ammo = mag.get_node_or_null("FieldKitAmmo") as MeshInstance3D
			if ammo:
				ammo_rest = ammo.transform
				ammo.top_level = true
				ammo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		if is_instance_valid(ammo): ammo.global_transform = w.global_transform * offset
