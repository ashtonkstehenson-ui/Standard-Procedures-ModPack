extends Control

const Rules = preload("match_rules.gd")
const INK := Color("203448")
const PALE := Color("eee8d7")
const PAPER := Color("fffdf6")
const GREY := Color("526372")
const RED := Color("9f342d")
const GREEN := Color("30634c")
const GOLD := Color("ffcc67")
const SHEET := Vector2(1176, 654)
const PRESETS := ["Classic", "Stock", "Field Kit", "Sidearms", "Close quarters", "Marksmen", "Heavy hitters", "Reverse", "Marathon"]
const SLOTS := "user://mp_host_presets.cfg"
var owner_mod
var lobby
var trigger: Button
var page: Control
var caption := ""
var draft := {}
var player_tab := false
var limits := {}
var stage_summary: Label
var status: Label
var apply_btn: Button
var save_btn: Button
var list: ScrollContainer
var catalogue: ScrollContainer
var amount: Label
var kit_buttons := {}
var fields := {}

func setup(manager, menu) -> void:
	owner_mod = manager
	lobby = menu
	name = "MatchRules"
	hide()
	lobby.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 80
	mouse_filter = MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.03, 0.06, 0.91)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	trigger = _button(lobby.get_node("lobby_settings_panel"), "MATCH RULES   [F6]", 294, 9, 202, 34, open, GOLD, INK)
	trigger.hide()
	resized.connect(_fit)

func _can_open() -> bool:
	return lobby.is_visible_in_tree() and Network.is_host and is_instance_valid(lobby.selected_gamemode) and Globals.gamemode_references.find(lobby.selected_gamemode) > 0

func _process(_delta: float) -> void:
	var allowed := _can_open()
	trigger.visible = allowed and not visible
	if visible and (not allowed or lobby.selected_gamemode.name != caption):
		hide()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if visible and event.keycode in [KEY_ESCAPE, KEY_F6]:
			hide()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_F6 and _can_open():
			open()
			get_viewport().set_input_as_handled()

func open() -> void:
	if not _can_open(): return
	get_viewport().gui_release_focus()
	caption = lobby.selected_gamemode.name
	draft = owner_mod.get_rules(caption)
	player_tab = false
	show()
	_build()

func _fit() -> void:
	if is_instance_valid(page):
		var zoom := minf(1.0, minf((size.x - 18.0) / SHEET.x, (size.y - 18.0) / SHEET.y))
		page.scale = Vector2.ONE * zoom
		page.position = ((size - SHEET * zoom) * 0.5).floor()

func _place(parent, c: Control, x, y, w, h):
	parent.add_child(c)
	c.position = Vector2(x, y)
	c.size = Vector2(w, h)
	return c

func _box(parent, x, y, w, h, color: Color) -> ColorRect:
	var c := ColorRect.new()
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.color = color
	return _place(parent,c,x,y,w,h)

func _label(parent, title: String, x, y, w, h, sz := 18, color := INK, centered := false) -> Label:
	var c := Label.new()
	c.add_theme_font_size_override("font_size",sz)
	c.add_theme_color_override("font_color",color)
	c.add_theme_constant_override("outline_size",0)
	c.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	c.text = title
	c.clip_text = true
	return _place(parent,c,x,y,w,h)

func _button(parent, title: String, x, y, w, h, action: Callable, bg := INK, fg := PAPER, sz := 18) -> Button:
	var c := Button.new()
	c.focus_mode = FOCUS_NONE
	c.flat = false
	c.clip_text = true
	c.mouse_filter = MOUSE_FILTER_PASS
	c.add_theme_font_size_override("font_size",sz)
	c.add_theme_constant_override("outline_size",0)
	for state in ["normal","hover","pressed","disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = {"normal":bg,"hover":GOLD,"pressed":RED,"disabled":Color("dbd9ce")}[state]
		c.add_theme_stylebox_override(state,style)
		c.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color", {"normal":fg,"hover":INK,"pressed":PAPER,"disabled":GREY}[state])
	c.text = title
	c.pressed.connect(action)
	return _place(parent,c,x,y,w,h)

func _bar(x, y, w, title: String) -> void:
	_box(page,x,y,w,34,INK)
	_label(page,title,x+12,y,w-20,34,18,PAPER)

func _build(note := "") -> void:
	if is_instance_valid(page):
		page.hide()
		page.queue_free()
	fields.clear()
	kit_buttons.clear()
	limits.clear()
	page = _place(self,Control.new(),0,0,SHEET.x,SHEET.y)
	_fit()
	_box(page,0,0,1176,654,PALE)
	_box(page,0,0,1176,64,INK)
	_box(page,0,64,1176,4,GOLD)
	_label(page,"MATCH RULES",22,3,320,28,18,GOLD)
	_label(page,caption,22,24,540,34,28,PAPER)
	if caption in Rules.CUSTOM:
		var title := "WEAPON ORDER" if caption=="GUN GAME" else "OBJECTIVE"
		_button(page,title,752,14,196,36,_tab.bind(false),PAPER if player_tab else GOLD,INK)
		_button(page,"PLAYER RULES",956,14,198,36,_tab.bind(true),GOLD if player_tab else PAPER,INK)
	else:
		_label(page,"HOST SETTINGS   /   NEXT MATCH",816,14,338,36,18,GOLD,true)
	_box(page,0,588,1176,66,INK)
	_button(page,"Defaults",20,603,115,36,_defaults,PALE,INK)
	save_btn = _button(page,"Save preset",145,603,131,36,_store,PALE,INK)
	_button(page,"Load preset",286,603,132,36,_load_slot,PALE,INK)
	status = _label(page,note,432,601,449,40,17,GOLD,true)
	_button(page,"Cancel",889,603,108,36,hide,GREY)
	apply_btn = _button(page,"APPLY",1007,603,147,36,_apply,GOLD,INK,20)
	if player_tab or caption not in Rules.CUSTOM:
		_players()
	elif caption == "GUN GAME":
		_guns()
	else:
		_objectives()
	_update()

func _tab(to_players: bool) -> void:
	player_tab = to_players
	_build()

func _defaults() -> void:
	draft = Rules.defaults(caption)
	_build("Defaults restored. Apply to confirm.")

func _apply() -> void:
	if not _can_open() or lobby.selected_gamemode.name != caption: return
	if caption == "GUN GAME" and not Rules.valid_order(draft.order): return
	owner_mod.set_rules(caption,draft)
	hide()

func _store() -> void:
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(SLOTS) and cfg.load(SLOTS) != OK:
		status.text = "Cannot read presets."
		return
	cfg.set_value("matches",caption,draft.duplicate(true))
	status.text = "Preset saved for " + caption if cfg.save(SLOTS)==OK else "Save failed."

func _load_slot() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SLOTS) != OK or not cfg.has_section_key("matches",caption):
		status.text = "No saved preset for " + caption
		return
	draft = Rules.normalize(caption,cfg.get_value("matches",caption))
	_build("Loaded. Apply to confirm.")

func _counter(key: String, title: String, x, y, w, choices: Array, suffix := "", names := {}) -> void:
	_label(page,title,x+10,y+1,w-206,34,19)
	limits[key] = [choices, suffix, names]
	_button(page,"-",x+w-197,y,35,36,_step.bind(key,-1),INK,PAPER,23)
	fields[key] = _button(page,"",x+w-160,y,113,36,_step.bind(key,1),PAPER,INK,18)
	_button(page,"+",x+w-45,y,35,36,_step.bind(key,1),INK,PAPER,23)

func _step(key: String, step: int) -> void:
	var values: Array = limits[key][0]
	var current = draft[key]
	if current is float: current = int(current)
	var index := values.find(current)
	var next := index + step
	# Toggle discrete options. Clamp long ranges on the +/- buttons.
	if values.size() > 6:
		next = clampi(next,0,values.size()-1)
	else:
		next = wrapi(next,0,values.size())
	_set(key,values[next])

func _set(key: String,value) -> void:
	draft[key] = value
	status.text = ""
	_update()

func _update() -> void:
	for key in fields:
		var n = draft[key]
		if n is float: n = int(n)
		fields[key].text = limits[key][2].get(n,str(n)+limits[key][1])
	if caption != "GUN GAME": return
	var valid := Rules.valid_order(draft.order)
	apply_btn.disabled = not valid
	save_btn.disabled = not valid
	if not valid: status.text = "Add at least one weapon."
	if player_tab: return
	amount.text = "%02d / 25" % draft.order.size()
	for id in kit_buttons:
		kit_buttons[id].disabled = draft.order.size() >= 25
	stage_summary.text = "%d stages   /   %d kills\nLast weapon   %s" % [draft.length,draft.length*draft.kills,Rules.TITLES[draft.order[(draft.length-1)%draft.order.size()]]] if valid else "Empty order\nAdd a weapon to start."

func _players() -> void:
	_bar(22,88,1132,"PLAYER RULES   /   BOTH SIDES")
	var rows := [
		["damage","Wound damage",Rules.PERCENT,"%",{},"Scales player blood loss and body damage after a hit."],
		["jump","Jump strength",Rules.PERCENT,"%",{},"Changes the lift and forward push of a charged jump."],
		["protection","Spawn shield",range(-1,11)," s",{-1:"Default",0:"Off"},"Starts on spawn, including during setup. Does not restart at round start."]
	]
	if draft.has("setup"):
		if caption in Rules.BUY_MODES:
			var durations := [0]+range(5,61,5)+[75,90,105,120,150,180,210,240,270,300]
			# Presets from 1.10 could also use 65, 70, 80 and similar values.
			if draft.setup not in durations:
				durations.append(draft.setup)
				durations.sort()
			rows.push_front(["setup","Buy time",durations," s",{0:"Map"},"Time to pick a kit and shop for attachments. Default 60 seconds. Choose up to 5 minutes."])
		else:
			rows.push_front(["setup","Setup time",[0]+range(5,121,5)," s",{0:"Default"},"Length of the pre-round phase. Gun Game uses it as a countdown."])
	if draft.has("night"):
		rows.append(["night","Lighting",[false,true],"",{false:"Map",true:"Night"},"Dim daylight for both teams. Buy goggles or a light in Armory > Night."])
	if caption == "GUN GAME":
		rows.append(["minutes","Match clock",Rules.CLOCK," min",{0:"Lobby"},"Override the lobby timer for longer rosters, up to 90 minutes."])
	_rows(rows)
	_label(page,"Settings apply to this mode only. Use Save preset to keep a copy after restarting the game.",32,526,1112,40,19,GREY)

func _objectives() -> void:
	_bar(22,88,1132,"OBJECTIVE RULES   /   " + caption)
	var rows := []
	var hint := ""
	match caption:
		"DEFUSAL":
			rows = [
				["plant","Plant time", range(1,9)," s",{},"How long an attacker must hold Y at either bomb site."],
				["disarm","Defuse time",range(1,11)," s",{},"How long a defender must hold Y at the active site."],
				["fuse","Bomb fuse",range(10,91,5)," s",{},"The fuse replaces the round clock once the bomb is planted."]]
			hint = "A planted bomb stays live even when no attackers remain."
		"CASH RUN":
			rows = [
				["fixed_bag","SMOG carry",[false,true],"",{false:"In zone",true:"Locked"},"Limit defenders to the guard zone or prevent them from carrying the bag."],
				["bag_return","Bag return",range(5,61,5)," s",{},"Time a dropped bag can lie unattended before returning home."]]
			hint = "The bag stays sealed. Zelenomash must carry the entire bag into extraction."
		"BANK RAID":
			rows = [
				["case_target","Active case",[0,1,2],"",{0:"Either",1:"A only",2:"B only"},"On Sperm Bank, A is the security room and B is the vault."],
				["case_return","Case return",range(5,61,5)," s",{},"Time an unattended case can stay away from its starting point."]]
			hint = "With either case active, extracting one is enough to win."
	rows.append(["payout","Round payout",range(500,5001,500)," P",{},"Earnings for the winning side. Set the match target in the lobby."])
	_rows(rows)
	_label(page,hint,32,526,1112,40,19,GREY)

func _rows(rows: Array) -> void:
	for i in rows.size():
		var row: Array = rows[i]
		var y := 132+78*i
		_box(page,22,y,1132,72,Color("f8f4e9"))
		_counter(row[0],row[1],26,y+18,408,row[2],row[3],row[4])
		_label(page,row[5],454,y+1,690,70,18,GREY)

func _scroll(x: int, y: int, w: int, h: int) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	_box(page,x,y,w,h,PAPER)
	_place(page,scroll,x,y,w,h)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation",2)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)
	return scroll

func _guns() -> void:
	for i in PRESETS.size():
		_button(page,PRESETS[i],21+i*127,82,120,35,_preset.bind(i),INK,PAPER,16)
	_bar(21,134,350,"01   /   WEAPON ORDER")
	amount = _label(page,"",270,134,90,34,17,GOLD,true)
	_bar(387,134,308,"02   /   ADD WEAPONS")
	_bar(711,134,444,"03   /   SCORING")
	list = _scroll(21,168,350,338)
	catalogue = _scroll(387,168,308,338)
	var box = catalogue.get_child(0)
	for id in Rules.TITLES:
		var row := Control.new()
		row.custom_minimum_size = Vector2(266,32)
		box.add_child(row)
		var btn := _button(row,"+   " + Rules.TITLES[id],0,0,201,32,_append.bind(id),Color("edf0e9"),INK,18)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		kit_buttons[id] = btn
		var extra: bool = id.begins_with("fk_")
		_label(row,"KIT" if extra else "STOCK",203,0,66,32,16,GREEN if extra else GREY,true)
	_button(page,"Shuffle",21,521,167,34,_shuffle)
	_button(page,"Clear order",195,521,176,34,_clear,RED)
	_label(page,"Full order? Remove a gun first.",387,521,308,34,16,GREY,true)
	_box(page,711,168,444,302,Color("f8f4e9"))
	_counter("length","Stages to win",711,179,444,range(1,101))
	for i in 5:
		var n: int = [5,10,25,50,100][i]
		_button(page,str(n),722+85*i,221,81,29,_set.bind("length",n),GREY)
	_counter("kills","Kills per stage",711,261,444,range(1,6))
	_counter("respawn","Respawn delay",711,312,444,range(1,11)," s")
	_counter("resupply","Replace lost gun",711,363,444,range(1,11)," s")
	_counter("demote","On death",711,414,444,[false,true],"",{false:"Keep",true:"Lose stage"})
	_box(page,711,474,444,62,GREEN)
	stage_summary = _label(page,"",719,475,428,60,19,PAPER,true)
	_label(page,"Order repeats. Set time in Player Rules.",711,535,444,32,17,GREY,true)
	_label(page,"Pick an order above or clear it to build your own. Weapons can repeat.",21,556,673,28,16,GREY,true)
	_refresh()

func _refresh(scroll_to_end := false) -> void:
	var box = list.get_child(0)
	for old in box.get_children():
		box.remove_child(old)
		old.queue_free()
	for i in draft.order.size():
		var row := Control.new()
		row.custom_minimum_size = Vector2(314,32)
		box.add_child(row)
		_box(row,0,0,318,32,Color("edf0e9") if i%2 == 0 else PAPER)
		_label(row,"%02d" % (i+1),3,0,33,32,16,RED,true)
		_label(row,Rules.TITLES[draft.order[i]],42,0,143,32,18)
		_button(row,"Up",186,0,41,32,_move.bind(i,-1),GREY,PAPER,16).disabled = i == 0
		_button(row,"Dn",230,0,41,32,_move.bind(i,1),GREY,PAPER,16).disabled = i == draft.order.size()-1
		_button(row,"X",274,0,41,32,_remove.bind(i),RED)
	if draft.order.is_empty():
		var empty := Label.new()
		empty.text = "  Choose weapons from the list."
		empty.add_theme_color_override("font_color",GREY)
		empty.add_theme_font_size_override("font_size",17)
		box.add_child(empty)
	status.text = ""
	_update()
	if scroll_to_end:
		list.set_deferred("scroll_vertical",10000)

func _preset(i: int) -> void:
	var all := Rules.TITLES.keys()
	match i:
		1: all = all.filter(func(id): return not id.begins_with("fk_"))
		2: all = all.filter(func(id): return id.begins_with("fk_"))
		3: all = all.slice(0,5)+["pb"]
		4: all = all.slice(5,10)+["fk_bison","fk_sable","toz","fk_hush"]
		5: all = ["fk_falcon","svds","fk_argus","fk_pike","fk_regent"]
		6: all = ["fk_regent","fk_jackal","fk_warden","fk_atlas","fk_pike","fk_sable"]
		7: all.reverse()
	draft.order = all
	draft.length = 50 if i==8 else all.size()
	list.scroll_vertical = 0
	catalogue.scroll_vertical = 0
	_refresh()
	status.text = PRESETS[i] + " selected"

func _append(id: String) -> void:
	var n: int = draft.order.size()
	if n >= 25: return
	draft.order.append(id)
	if draft.length == maxi(1,n): draft.length = n+1
	_refresh(true)

func _remove(i: int) -> void:
	if draft.length == draft.order.size(): draft.length = maxi(1,draft.length-1)
	draft.order.remove_at(i)
	_refresh()

func _move(i: int, direction: int) -> void:
	var pos := i+direction
	if pos < 0 or pos >= draft.order.size(): return
	var moved = draft.order.pop_at(i)
	draft.order.insert(pos,moved)
	_refresh()

func _clear() -> void:
	draft.order = []
	draft.length = 1
	_refresh()

func _shuffle() -> void:
	draft.order.shuffle()
	_refresh()
