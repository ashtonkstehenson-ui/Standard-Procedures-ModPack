extends Node
var file:FileAccess
var mode
var h:Human
var uid:int
var out:String
func frames(n:int):
	for i in n: await get_tree().process_frame
func logit(s):
	file.store_line(str(s))
	file.flush()
func shot(tag:String):
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join(tag+".png"))
func _ready():
	if not OS.get_user_data_dir().ends_with("Field Kit QA"):get_tree().quit(2);return
	out=OS.get_environment("FK_OUT")
	file=FileAccess.open(out.path_join("result.txt"),FileAccess.WRITE)
	get_window().unfocusable=true
	AudioServer.set_bus_mute(0,true)
	await frames(10)
	await run()
	logit("FINISHED")
	get_tree().quit()
func run():
	var fk=get_node("/root/FieldKit")
	var shop=fk.Shop.new()
	var parent=Control.new()
	add_child(parent)
	parent.hide()
	parent.add_child(shop)
	shop.setup(fk,parent)
	shop._stock=fk.stock()
	shop._page="Weapons"
	await frames(5)
	var vp=shop._viewport
	var ids=[]
	if not "parts" in OS.get_cmdline_user_args():
		ids.append("claw")
		for item in fk.Catalog.WEAPONS.values():ids.append(item.mag)
	for item in fk.Catalog.KIT:
		if item[0] not in fk.Catalog.WEAPONS and item[0] not in fk.Catalog.MELEE:ids.append(item[0])
	for key in ids:
		shop.selected_id=key
		shop._show_model()
		logit(key)
		await frames(3)
		var dims=Vector2i(192,92) if key=="claw" else Vector2i(92,92)
		shop._pivot.rotation_degrees=Vector3(20,-25,0) if key=="claw" else Vector3(10,-24,0)
		if key=="nvg":shop._pivot.rotation_degrees=Vector3(14,-61,0)
		shop._draw_pose()
		await frames(3)
		vp.size=dims*4
		var span=(Transform3D(shop._pivot.basis.orthonormalized(),Vector3.ZERO)*AABB(-shop._extents*0.5,shop._extents)).size
		shop._camera.size=1.08*shop._pivot.scale.x*maxf(span.y,span.x*float(dims.y)/float(dims.x))
		vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		await frames(8)
		await RenderingServer.frame_post_draw
		var img=vp.get_texture().get_image()
		img.resize(dims.x,dims.y,Image.INTERPOLATE_LANCZOS)
		img.save_png(out.path_join(key+".png"))
		logit(str(img.get_used_rect()))
		vp.size=Vector2i(1336,420)
		shop._camera.size=1.0
		await frames(2)
