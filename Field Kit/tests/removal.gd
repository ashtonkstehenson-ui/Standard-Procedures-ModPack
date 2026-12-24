extends "premium.gd"
## Run in the same isolated Field Kit QA profile as premium.gd, with -- regent.
const PARTS := ["dot","prism","laser","vertical","angled","wrap","pad","cheek","well","brake","can","light"]

func purchase(_key: String) -> bool:
	await funds(200)
	kit.order("kit_trooper", "")
	await frames(10)
	if not expect_receipt("Trooper issued", true): return false
	var path: String = kit.targets()[0].path
	var gun := get_node(path) as Weapon
	var mag := gun.find_attachment("magazine")
	var native_crosshair := gun.crosshair.top_level
	var f = gun.get_node("Fittings")
	var spec: Dictionary = kit.Catalog.WEAPONS.kestrel
	await click(kit.desk.armory)
	await click(shop.page_buttons["Sights"])
	await click(shop._rows[0].button)
	if not check(kit.balance() == 0 and shop.selected_id == "dot" and shop.remove_button.is_visible_in_tree() and not shop.remove_button.disabled and shop.order_button.disabled and "No refund" in shop.order_button.text, "bundled optic removable with empty wallet"): return false
	await click(shop.remove_button)
	if not expect_receipt("Reflex dot removed", true): return false
	if not check(not gun.has_node("FK_dot") and not f.optic and gun.has_node("FK_vertical") and is_equal_approx(gun.recoil, spec.recoil * 0.78) and is_equal_approx(gun.bullet_spread, spec.spread) and kit.balance() == 0 and not shop.remove_button.visible, "grip survives removal, no credit"): return false
	if not check(kit.kit_count() == 1 and mag == gun.find_attachment("magazine") and gun.bullets_left == 1, "kit limit and loaded ammunition unchanged"): return false
	await funds(400)
	shop.inspect("prism")
	await click(shop.order_button)
	if not expect_receipt("Prism sight fitted", true): return false
	var paid: int = 400 - kit.listings.prism.price
	if not check(kit.balance() == paid and f.optic.precision, "replacement charged once"): return false
	kit.RPC_fk_order(uid, "prism", path, mode.current_round, kit.order_serial, true)
	kit.RPC_fk_order(uid, "prism", path, mode.current_round - 1, kit.order_serial + 1, true)
	kit.RPC_fk_order(uid, "dot", path, mode.current_round, kit.order_serial + 1, true)
	kit.RPC_fk_order(uid, "prism", path + "/..", mode.current_round, kit.order_serial + 2, true)
	kit.order_serial += 2
	if not check(gun.has_node("FK_prism") and kit.balance() == paid, "replay, stale round, wrong part and unowned path denied"): return false
	await click(shop.remove_button)
	if not expect_receipt("Prism sight removed", true): return false
	if not check(kit.balance() == paid and not gun.has_node("FK_prism"), "no refund for paid sight"): return false
	await click(shop.order_button)
	if not expect_receipt("Prism sight fitted", true): return false
	if not check(kit.balance() == paid - kit.listings.prism.price and f.optic.precision, "new sight costs full price again"): return false
	shop.inspect("vertical")
	await click(shop.remove_button)
	if not expect_receipt("Vertical grip removed", true): return false
	if not check(not gun.has_node("FittedWrist") and is_equal_approx(gun.recoil, spec.recoil * 0.92) and f.optic.precision, "restored offhand without losing remaining optic"): return false
	shop.inspect("light")
	await click(shop.order_button)
	if not expect_receipt("Weapon flashlight fitted", true): return false
	f.light_mode = 1
	shop.inspect("laser")
	if not check(not shop.remove_button.visible and shop.order_button.disabled, "wrong item cannot evict rail"): return false
	await click(shop.page_buttons["Night"])
	shop.inspect("light")
	await click(shop.remove_button)
	if not expect_receipt("Weapon flashlight removed", true): return false
	if not check(f.light_mode == 0 and not f.lamp and not gun.has_node("FK_light") and kit.reason("laser", path).is_empty(), "Night tab releases shared rail and resets lamp mode"): return false
	var rev: int = gun.get_meta("fk_revision")
	var name_key := str(gun.name)
	var host_id := Network.get_host_member_id()
	kit.RPC_fk_parts(host_id + 1, name_key, [], mode.current_round, rev + 1)
	kit.RPC_fk_parts(host_id, name_key, [], mode.current_round - 1, rev + 1)
	kit.RPC_fk_parts(host_id, name_key, [], mode.current_round, rev - 1)
	kit.RPC_fk_parts(host_id, name_key, ["dot","prism"], mode.current_round, rev + 1)
	if not check(gun.has_node("FK_prism") and gun.get_meta("fk_revision") == rev, "spoofed, stale and conflicting snapshots ignored"): return false
	kit.RPC_fk_parts(host_id, name_key, ["dot","laser"], mode.current_round, rev + 2)
	if not check(gun.has_node("FK_dot") and not f.optic.precision and f.laser != null and not gun.has_node("FK_prism"), "authoritative replacement snapshot"): return false
	kit.RPC_fk_parts(host_id, name_key, [], mode.current_round, rev + 4)
	if not check(gun.get_meta("fk_slots").is_empty() and not f.laser and not f.spot and not f.optic and is_equal_approx(gun.recoil, spec.recoil) and is_equal_approx(gun.bullet_spread, spec.spread), "empty join snapshot restores gun"): return false
	kit._mount(gun, "wrap")
	mode.round_timer.stop()
	kit.order_serial += 1
	kit.RPC_fk_order(uid, "wrap", path, mode.current_round, kit.order_serial, true)
	if not check(gun.has_node("FK_wrap"), "removal after buying period refused"): return false
	mode.round_timer.start(120.0)
	if not matrix(): return false
	shop.inspect("wrap")
	await click(shop.remove_button)
	if not expect_receipt("Grip tape removed", true): return false
	shop.close()
	Input.action_press("show_buy_menu")
	await frames(3)
	Input.action_release("show_buy_menu")
	await frames(15)
	mode._on_skip_button_hold_pressed()
	await frames(110)
	var h: Human = Globals.get_human_by_id(uid)
	h.inventory.access_hotbar_slot(0, false)
	await frames(70)
	if not check(gun.anchor_master == h.armR_manager and gun.visible, "stripped gun equips from hotbar"): return false
	Input.action_press("increment_movement_mode")
	await frames(3)
	Input.action_release("increment_movement_mode")
	await frames(65)
	if not check(gun.offhand_point_occupied and gun.crosshair.top_level == native_crosshair and not f.optic, "native hand and crosshair restored when aiming"): return false
	var left: int = mag.bullets_left
	gun.hold_primary_action.emit(h.armR_manager, h.armL_manager)
	await frames(360) # Allow the shot effects to expire before unloading.
	return check(mag.bullets_left == left - 1 and gun.bullets_left == 1, "stripped gun fires and chambers the next round")

func profile(gun: Weapon) -> Array:
	return [gun.recoil, gun.grip_strength, gun.bullet_velocity, gun.bullet_spread, gun.mag_insert_speed,
		gun.use_offhand, gun.offhand_point, gun.muzzle_point.position, gun.muzzle_flash_effect, gun.bullets_left]

func matrix() -> bool:
	var count := 0
	for key in kit.Catalog.WEAPONS.keys() + kit.Catalog.SUPPORTED:
		var id: String = "fk_" + key if key in kit.Catalog.WEAPONS else key
		var w := Globals.spawn_object(id, uid, Vector3(0,3,0), Vector3.ZERO) as Weapon
		if not check(w != null, "weapon " + key): return false
		var base := profile(w)
		for part in PARTS:
			if not kit.Catalog.compatible(part, key): continue
			kit._mount(w, part)
			var fit = w.get_node("Fittings")
			if key == "regent": fit.handling.fast_shots = 3
			if not kit._unmount(w, part) or profile(w) != base or w.has_node("FK_" + part) or w.has_node("FittedWrist") or fit.has_node("AimMark"):
				return check(false, "restore failed " + key + " / " + part)
			if key == "regent" and fit.handling.fast_shots != 3:
				return check(false, "Regent rapid-fire history changed")
			for aiming in [fit.sight,fit.scope]:
				if aiming:
					for piece in aiming.pieces:
						if not is_instance_valid(piece): return check(false, "orphaned sight mount " + key)
			count += 1
		Globals.remove_object(w)
	return check(count > 250, "%d install/remove pairs restored stats, report, hand, muzzle, sights and shot history" % count)
