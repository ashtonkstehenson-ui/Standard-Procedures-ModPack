extends Melee
# Borrow the game's one-handed mouse movement. Nothing can activate a hit.
static var sugar: ArrayMesh

func _ready() -> void:
	super()
	minimum_speed=INF
	hurtcast.enabled=false
	hurtcast.collision_mask=0
	collision_layer=0
	collision_mask=1
	$baton.hide()
	interaction_point.title="LOLLIPOP"
	update_interaction_point()
	if not sugar:
		sugar=load(get_script().resource_path.get_base_dir().path_join("sweets.gd")).new().build()
	var candy=MeshInstance3D.new()
	candy.name="RainbowSwirl"
	candy.mesh=sugar
	candy.rotation.x=PI/2
	add_child(candy)
	var box=BoxShape3D.new()
	box.size=Vector3(0.222,0.035,0.222)
	$CollisionShape3D.shape=box
	$CollisionShape3D.transform=Transform3D(Basis.IDENTITY,Vector3(0,0,0.265))
	attached.connect(_gripped)
	detached.connect(_loose)

func _gripped():
	collision_layer=0
	collision_mask=0

func _loose():
	collision_layer=0
	collision_mask=1

func hurtcast_body_entered(_body:Node3D, _point:Vector3, _normal:Vector3):
	pass
