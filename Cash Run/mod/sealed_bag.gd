extends Item

# Keep the stock mesh and hand physics, without the editable wallet, opening
# animation, or deposit/withdraw RPCs of the ordinary DuffelBag script.
const CASH := 2500
var _sealed_amount := CASH
var cash: int:
	get:
		return _sealed_amount
	set(_value):
		pass

@onready var bag_mesh: MeshInstance3D = $duffel_bag/duffle_bag/Skeleton3D/duffel_bag
var swapping_to: Arm

func _ready() -> void:
	# Each peer has the same round rules. No writable wallet or transfer RPC.
	var mode = Globals.gamemode
	if is_instance_valid(mode) and mode.has_method("can_take") and "payout" in mode:
		_sealed_amount = mode.payout
	super()
	add_to_group("cash_run_bag")
	# The separate InteractionPoint is the only pickup path. Keep the item's
	# collision mask for floors and walls, but exclude its body from free-hand
	# grab areas so a player cannot drag the bag by a second physics joint.
	collision_layer = 0
	interaction_point.title = "SEALED CASH  /  %dP" % cash
	interaction_point.update()
	$duffel_bag/duffle_bag/Skeleton3D/cash_label.hide()
	bag_mesh.set("blend_shapes/opened_zipper", 0.0)

func _on_attached() -> void:
	axis_lock_linear_x = false
	axis_lock_linear_z = false
	bag_mesh.set("blend_shapes/handles_up", 0.0)

func _on_detached() -> void:
	bag_mesh.set("blend_shapes/handles_up", 1.0)
	var mode = Globals.gamemode
	if is_instance_valid(mode) and mode.has_method("inside") and not mode.inside(mode.home, global_position):
		# A stolen bag may fall to the floor, but cannot be pushed down the
		# corridor or kicked away from the point where the carrier dropped it.
		axis_lock_linear_x = true
		axis_lock_linear_z = true

# These signals are wired by the original scene. Never initiate an arm action.
func _on_mount_item(_main: Arm, _off: Arm) -> void:
	pass

func _on_do_primary_action(_main: Arm, _off: Arm) -> void:
	pass

func _on_release_primary_action(_main: Arm, _off: Arm) -> void:
	pass

func _on_inspect_timer_timeout() -> void:
	progress = 0.0

func _on_log_timer_timeout() -> void:
	pass

func RPC_authenticate_grab(remote_id: int, target_arm_path: String):
	if not Network.is_host or is_attached or not can_pick_up or is_instance_valid(pin):
		return
	var arm := get_node_or_null(target_arm_path) as Arm
	if not arm or not is_instance_valid(arm.human) or arm.human.id != remote_id or arm.attached_item:
		return
	if arm.human.hips.global_position.distance_to(global_position) > 2.75:
		return
	var mode = Globals.gamemode
	if is_instance_valid(mode) and mode.has_method("can_take") and mode.can_take(self, arm.human):
		super(remote_id, target_arm_path)

func RPC_reattach(remote_id: int, new_anchor_path: String, new_anchor_master_path: String, quick: bool = true):
	# Only a hand swap within the same live carry may skip pickup validation.
	# Ordinary drops retain native physics authority but no permission to grab.
	if not is_attached or not is_instance_valid(anchor_master) or not anchor_master is Arm:
		return
	var arm := get_node_or_null(new_anchor_master_path) as Arm
	if not arm or arm.human != anchor_master.human or arm.hand != get_node_or_null(new_anchor_path):
		return
	if Network.get_authority(self) != remote_id or arm.human.id != remote_id:
		return
	swapping_to = arm
	await super(remote_id, new_anchor_path, new_anchor_master_path, quick)
	swapping_to = null

func RPC_attach(remote_id: int, new_anchor_path: String, new_anchor_master_path: String, quick: bool = false):
	# Accept hand carries only. A loose bag is picked up via the host above.
	var arm := get_node_or_null(new_anchor_master_path) as Arm
	if not arm or arm.hand != get_node_or_null(new_anchor_path):
		return
	if not Network.is_member_host(remote_id) and not (quick and arm == swapping_to and arm.human.id == remote_id):
		return
	super(remote_id, new_anchor_path, new_anchor_master_path, quick)

func RPC_take_damage(_remote_id: int, _amount: float, _impact_position: Vector3 = Vector3.ZERO, _impact_normal: Vector3 = Vector3.ZERO, _is_fire_damage: bool = false):
	pass
