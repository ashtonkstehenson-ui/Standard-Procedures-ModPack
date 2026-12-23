extends Node3D
## A local display in the security office. It has no ownership of a player's
## view or input and never replaces their first-person camera.
var _views: Array = []
var _current := -1
var _view := SubViewport.new()
var _camera := Camera3D.new()
var _tag := Label3D.new()
var _next_frame := 0.0
const SCREEN_LAYER := 1 << 16

func setup(list: Array) -> void:
	_views = list
	position = Vector3(-12.18,28.08,-12.36)
	rotation.y = PI*.5
	_view.name = "SecurityFeed"
	_view.size = Vector2i(384,216)
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.world_3d = get_world_3d()
	add_child(_view)
	_camera.cull_mask &= ~SCREEN_LAYER
	_camera.fov = 76
	_view.add_child(_camera)
	_camera.current = true
	var mesh := QuadMesh.new()
	mesh.size = Vector2(1.02,.574)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = _view.get_texture()
	mat.albedo_color = Color(.84,1,.94)
	mat.disable_receive_shadows = true
	mesh.material = mat
	var screen := MeshInstance3D.new()
	screen.layers = SCREEN_LAYER
	screen.mesh = mesh
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(screen)
	_tag.layers = SCREEN_LAYER
	_tag.font_size = 25
	_tag.pixel_size = .0018
	_tag.position = Vector3(0,-.24,.009)
	add_child(_tag)
	get_parent()._interaction(self,global_position+Vector3.RIGHT*.18,"CAMERA • NEXT FEED",_select)
	_next()

func _select(h: Human,alt: bool) -> void:
	if not h or not h.authority or not h.alive: return
	_next(-1 if alt else 1)

func _next(step: int=1) -> void:
	_current = posmod(_current+step,_views.size())
	var c: Dictionary = _views[_current]
	_camera.global_position = get_parent()._v(c.at)
	_camera.look_at(get_parent()._v(c.target))
	_tag.text = "●  LIVE     /     "+str(c.name).to_upper()+"     /     %02d" % (_current+1)
	_next_frame = 0

func _process(dt: float) -> void:
	_next_frame -= dt
	if _next_frame>0: return
	_next_frame = .25
	var player_cam := get_viewport().get_camera_3d()
	if not player_cam or player_cam.global_position.distance_squared_to(global_position)>36: return
	if player_cam.is_position_behind(global_position): return
	_next_frame = .12
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE

