extends RefCounted

# Page switches hide buttons in their original FlowContainer. Native child
# indices, signal order, controller focus and saved selections are preserved.
const SLOTS=["accessory","top","pants"]
const OPTIONS=["ACCESSORY","TOPS","PANTS"]
const PAGES=[
	[["Stock","Street","Night","Silly"],["Stock","Street","Night","Silly"],["Stock","Street","Night","Silly"]],
	[["Stock","Field","Rescue","Silly"],["Stock","Field","Rescue","Silly"],["Stock","Field","Rescue","Silly"]]
]
# Index order here is accessory, top, pants. These are quick selections only.
const SETS=[
	[["Dockside",3,18,7],["Clubhouse",4,19,9],["Pit crew",8,24,7],["Velodrome",5,20,11],["The boss",6,31,10],["Snow day",7,33,7],["Arcade",8,46,15],["Motor club",4,36,19],["Bubble Trouble",9,54,21],["Drain Brain",10,55,22],["Sushi Special",11,56,23],["Whirlybird",12,54,21]],
	[["Patrol",9,13,3],["Sandstorm",10,16,4],["Avalanche",26,37,5],["River unit",15,19,3],["City detail",22,29,6],["Rescue",19,31,7],["Black ice",18,35,8],["Night watch",23,25,8],["Duck Patrol",27,39,9],["Rush Hour",28,40,10],["Deep Space",29,41,11]]
]
var rows={}
var menu
var selected_style
var idle_style
var hover_style
var preset_buttons={}
var busy=false

func panel(color,edge):
	var bg=StyleBoxFlat.new()
	bg.bg_color=Color(color)
	bg.border_color=Color(edge)
	bg.border_width_bottom=2
	return bg

func caption(word):
	var label=Label.new()
	label.text=word
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color",Color("d6d2c6"))
	return label

func control(word):
	var button=Button.new()
	button.text=word
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("normal",idle_style)
	button.add_theme_stylebox_override("pressed",selected_style)
	button.add_theme_stylebox_override("hover_pressed",selected_style)
	button.add_theme_stylebox_override("hover",hover_style)
	button.add_theme_color_override("font_color",Color("d4d4d4"))
	button.add_theme_color_override("font_hover_color",Color.WHITE)
	button.add_theme_color_override("font_pressed_color",Color.WHITE)
	button.add_theme_color_override("font_hover_pressed_color",Color.WHITE)
	return button

func install(customize,counts):
	menu=customize
	selected_style=panel("46423a","f5bb55")
	idle_style=panel("171819","44454a")
	hover_style=panel("353538","ddd9c9")
	for tab in menu.Tabs.get_children():
		rows[tab.team]={}
		var stack=tab.get_node("options_clothing")
		stack.alignment=BoxContainer.ALIGNMENT_BEGIN
		stack.add_theme_constant_override("separation",4)
		for slot in [1,2,0]:
			var flow=tab[SLOTS[slot]+"_flow_container"]
			var cell=flow.get_parent().get_parent()
			cell.custom_minimum_size.y=[107,151,115][slot]
			var old=stack.get_child(cell.get_index()-1)
			old.hide()
			var bar=HBoxContainer.new()
			bar.name="Browse"+SLOTS[slot].capitalize()
			stack.add_child(bar)
			stack.move_child(bar,cell.get_index())
			bar.add_theme_constant_override("separation",4)
			var label=caption(OPTIONS[slot])
			label.custom_minimum_size.x=104
			bar.add_child(label)
			var pages=[]
			var group=ButtonGroup.new()
			var n=counts[tab.team][slot]
			rows[tab.team][slot]={"flow":flow,"size":n,"pages":pages,"cell":cell}
			for i in 4:
				var btn=control(PAGES[tab.team-1][slot][i])
				btn.custom_minimum_size=Vector2(60,25)
				btn.toggle_mode=true
				btn.button_group=group
				btn.tooltip_text="Show %d - %d"%[i*n+1,flow.get_child_count() if i==3 else (i+1)*n]
				btn.pressed.connect(show_page.bind(tab.team,slot,i))
				bar.add_child(btn)
				pages.append(btn)
			var dye=caption("  FABRIC" if slot!=0 else "  FINISH")
			bar.add_child(dye)
			for b in flow.get_children():
				var item=tab.get_cosmetic_reference(slot,b.index)
				b.tooltip_text=item.name+"\n"+item.description
				if item.has_meta("ds_dye"):
					var chip=ColorRect.new()
					chip.color=Color(item.get_meta("ds_dye"))
					chip.mouse_filter=Control.MOUSE_FILTER_IGNORE
					chip.position=Vector2(2,26)
					chip.size=Vector2(28,4)
					b.add_child(chip)
				b.pressed.connect(after_pick.bind(tab,slot,b.index))
			for k in range(1,5):
				var swatch=tab[SLOTS[slot]+"_pattern"+str(k)]
				swatch.tooltip_text="Cycle fabric or finish %d"%k
			var desc=cell.get_node("Description")
			desc.max_lines_visible=2
			desc.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			desc.add_theme_color_override("font_color",Color("b7b7b7"))
			show_page(tab.team,slot,mini(3,int(tab.get_selected_cosmetic(slot).index/n)))
		add_sets(tab)
		# Top selection fires after spawning the garment, before the native
		# picker copies the linked top's swatches into the pants buttons.
		_remember_trousers(-1,tab)
		tab.top_cosmetic_selected.connect(_remember_trousers.bind(tab))
		for k in range(1,5):
			tab["top_pattern%d"%k].pattern_selected.connect(_sync_trousers.bind(tab).unbind(2))
		tab.skincolor_slider.value_changed.connect(_sync_trousers.bind(tab).unbind(1))
		lock_state(tab)
	menu.Tabs.tab_changed.connect(frame_hat)
	menu.rotation_slider.value_changed.connect(frame_hat)
	frame_hat()

# Keep the taller joke props in frame without changing the gameplay camera.
func frame_hat(_value=0):
	var tab=menu.Tabs.get_current_tab_control()
	var ref=tab.get_cosmetic_reference(0,tab.get_selected_cosmetic(0).index)
	var tall=ref.has_meta("ds_tall")
	menu.camera_direction=menu.camera_direction.normalized()*(13.65 if tall else 12.0)
	menu.ViewportCamera.v_offset=0.097 if tall else 0.0

func show_page(team,slot,page):
	var row=rows[team][slot]
	for b in row.flow.get_children():
		b.visible=b.index>=row.size*page and (page==3 or b.index<row.size*(page+1))
	row.pages[page].button_pressed=true

func _remember_trousers(_index,tab):
	var dyes=[]
	for k in range(1,5):
		dyes.append(tab["pants_pattern%d"%k].selected)
	rows[tab.team][2].trouser_dyes=dyes

func _sync_trousers(tab):
	var row=rows[tab.team][2]
	var top=tab.get_cosmetic_reference(1,tab.get_selected_cosmetic(1).index)
	var linked=top.forced_pants_resource!=null
	# A replaced top is queued for deletion and can still mirror its colors
	# during the click that unlocks pants. Repair that transition as well.
	if not linked and not row.get("linked",false): return
	for k in range(1,5):
		var swatch=tab["pants_pattern%d"%k]
		# Apply Changes reads these four buttons for each team. Restore both
		# the index and chip without emitting another pattern_selected signal.
		if swatch.patterns.is_empty():
			if swatch.selected!=-1: swatch.reset_selected()
		else:
			var dye=clampi(row.trouser_dyes[k-1],0,swatch.patterns.size()-1)
			swatch.on_pattern_selected(dye,swatch.patterns[dye])
	if tab!=menu.Tabs.get_current_tab_control(): return
	# Linked bottoms draw the top's colors on the actual preview layer, even
	# after a skin-color change refreshes all garments from the widgets.
	var source="top" if linked else "pants"
	for layer in menu.human.visual_layer_manager.get_layers_of_type(CosmeticReference.TYPES.PANTS):
		if layer.is_queued_for_deletion(): continue
		var changed=false
		for k in range(1,5):
			var prop="pattern%d_index"%k
			var value=maxi(0,tab["%s_pattern%d"%[source,k]].selected)
			if layer[prop]!=value:
				layer[prop]=value
				changed=true
		if changed: layer.update_materials()

func lock_state(tab):
	var top=tab.get_cosmetic_reference(1,tab.get_selected_cosmetic(1).index)
	var locked=top.forced_pants_resource!=null
	rows[tab.team][2].linked=locked
	for b in rows[tab.team][2].pages: b.disabled=locked
	# A linked outfit is dyed from the top row. Keep the independent chip
	# controls in the layout for saving without showing unrelated colors.
	for k in range(1,5):
		tab["pants_pattern%d"%k].modulate.a=0.0 if locked else 1.0
	var cell=rows[tab.team][2].cell
	if locked:
		cell.get_node("Title").text="Matching pants"
		cell.get_node("Description").text="Part of "+top.name
	else:
		var current=tab.get_cosmetic_reference(2,tab.get_selected_cosmetic(2).index)
		cell.get_node("Title").text=current.name
		cell.get_node("Description").text=current.description

func after_pick(tab,slot,idx):
	show_page(tab.team,slot,mini(3,int(idx/rows[tab.team][slot].size)))
	if slot==1:
		_sync_trousers(tab)
		lock_state(tab)
	if slot==0: frame_hat()

func add_sets(tab):
	var box=VBoxContainer.new()
	box.name="DoubleStitch"
	box.position=Vector2(1064,80)
	box.size=Vector2(184,420)
	box.add_theme_constant_override("separation",7)
	tab.add_child(box)
	tab.move_child(box,0)
	var title=caption("DOUBLE STITCH")
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color",Color("f1bc64"))
	box.add_child(title)
	var tag=caption("Quick outfits")
	tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tag)
	var buttons=[]
	preset_buttons[tab.team]=buttons
	for outfit in SETS[tab.team-1]:
		var button=control(outfit[0])
		button.custom_minimum_size=Vector2(184,32)
		var parts=[]
		for s in [1,2,0]:
			var piece=tab.get_cosmetic_reference(s,outfit[s+1])
			if s==2 and tab.get_cosmetic_reference(1,outfit[2]).forced_pants_resource!=null: continue
			parts.append(piece.name)
		button.tooltip_text="\n".join(parts)
		button.pressed.connect(try_outfit.bind(tab,outfit))
		box.add_child(button)
		buttons.append(button)

func try_outfit(tab,outfit):
	if busy or tab!=menu.Tabs.get_current_tab_control(): return
	busy=true
	var top=tab.get_cosmetic_reference(1,outfit[2])
	for s in [1,2,0]:
		if s==2 and top.forced_pants_resource!=null: continue
		var b=tab.find_cosmetic_selector(s,outfit[s+1])
		tab._on_item_selected(b)
		after_pick(tab,s,b.index)
	tab.get_node("equip_sfx").play()
	busy=false

