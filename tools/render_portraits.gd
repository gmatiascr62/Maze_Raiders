extends SceneTree
## Dibuja los retratos provisionales con el mismo código que los personajes.
## Uso (necesita pantalla): godot --path . -s tools/render_portraits.gd
## Max, Flash y Zorro salen del arte de referencia (tools/generate_art.py).

const FROM_ART: Array[StringName] = [&"max", &"flash", &"zorro"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for stats in CharacterDatabase.get_all():
		if FROM_ART.has(stats.id) or ResourceLoader.exists(CharacterView.SHEET_PATH % stats.id):
			continue
		var viewport := SubViewport.new()
		viewport.size = Vector2i(160, 160)
		viewport.transparent_bg = true
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		var background := Panel.new()
		var circle := StyleBoxFlat.new()
		circle.bg_color = stats.clothes.lerp(Color("cfe8ff"), 0.72)
		circle.set_corner_radius_all(78)
		background.add_theme_stylebox_override("panel", circle)
		background.position = Vector2(2, 2)
		background.size = Vector2(156, 156)
		background.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		viewport.add_child(background)
		var p := Participant.new()
		p.stats = stats
		p.facing = Vector2(0.25, 0.97)
		var view := CharacterView.new()
		view.setup(p, Color.WHITE, false)
		view.portrait_mode = true
		view.scale = Vector2.ONE * 2.05
		view.position = Vector2(78, 92)
		background.add_child(view)
		for i in 30:
			await process_frame
		await RenderingServer.frame_post_draw
		viewport.get_texture().get_image().save_png("res://assets/characters/%s_portrait.png" % stats.id)
		viewport.queue_free()
	quit()
