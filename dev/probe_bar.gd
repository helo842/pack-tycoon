# Sonda de la barra de arriba (NO es una prueba): guarda la barra con y sin
# Mascotas en user://shots/_probe_bar_*.png para mirar donde cabe cada boton.
#   xvfb-run $G --path . res://dev/ProbeBar.tscn
extends Node

const MAIN_SCENE := preload("res://scenes/Main.tscn")


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots/")
	var vp := SubViewport.new()
	vp.size = Vector2i(1920, 1080)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	Game.hard_reset()
	Game.money = 99999999
	Game.rebirth_coins = 999
	var main := MAIN_SCENE.instantiate() as MainRoot
	vp.add_child(main)
	for i in 5:
		await get_tree().process_frame
	main.show_game()
	await get_tree().create_timer(0.5).timeout
	await _shot(vp, "sin")
	Game.asc_skills["hyper"] = true
	Game.ascensions = 1
	for c in main._screen_host.get_children():
		if c.has_method("_refresh_top"):
			c._refresh_top()
	await get_tree().create_timer(0.3).timeout
	await _shot(vp, "con")
	for c in main._screen_host.get_children():
		if c.has_method("_open_leaderboard"):
			Game.records["first_rebirth"] = 1834.0
			Game.records["money"] = 412500000
			c._open_leaderboard()
			await get_tree().create_timer(0.6).timeout
			await _shot(vp, "panel")
			c._leaderboard._set_tab(2)
			await get_tree().create_timer(0.3).timeout
			await _shot(vp, "panel_dinero")
	Game.hard_reset()
	get_tree().quit()


func _shot(vp: SubViewport, name: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png("user://shots/_probe_bar_%s.png" % name)
