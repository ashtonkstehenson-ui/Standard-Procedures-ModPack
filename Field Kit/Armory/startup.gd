extends Node
## Applied only to the combined game process. Keep the saved master value as
## the baseline so unrelated settings saves never halve it a second time.
var baseline := 1.0
var settings
var master := 0
var adjusted := false

func _ready():
	master = AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(master,linear_to_db(0.0))
	while not is_instance_valid(Globals.main) or not Globals.main.is_node_ready():
		await get_tree().process_frame
	var main = Globals.main
	settings = main.settings
	baseline = clampf(SaveSystem.settings_masteraudio,0.0,1.0)
	# Main initializes the sliders on the first frame after loading settings.
	await get_tree().process_frame
	_apply_limit()
	settings.masteraudio_slider.value_changed.connect(_on_volume)
	Signalbuffer.update_settings.connect(_apply_limit)
	# Wait for native effects to finish warming up. The game's own quick
	# transition also switches the title track and clears the boot overlay.
	var boot = main.get_node_or_null("boot_canvas")
	while is_instance_valid(boot) and not boot.done and not boot.can_skip:
		await get_tree().process_frame
	if is_instance_valid(boot) and not boot.done:
		boot.end(true)
	print("[ModPack] Main menu ready. Startup volume ",roundi(baseline*50.0),"%")

func _apply_limit():
	if adjusted or not is_instance_valid(settings):return
	var value := baseline * 0.5
	settings.masteraudio_slider.set_value_no_signal(value)
	settings.master_volume_label.text = "Master Volume - %d%%" % roundi(value*100.0)
	AudioServer.set_bus_volume_db(master,linear_to_db(value))

func _on_volume(value:float):
	# Native settings re-initialization restores the saved baseline immediately
	# before emitting update_settings. Preserve that path without re-halving.
	if not is_equal_approx(value,baseline) or settings.is_visible_in_tree():
		adjusted = true
