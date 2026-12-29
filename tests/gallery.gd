extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	seed(60102)
	var t=load("res://table.tscn").instantiate()
	root.add_child(t)
	var r=t.net
	r.set_process(false)
	r.save_prefix="user://gallery-"+str(Time.get_ticks_usec())+"-"
	for id in [1,7,9]:
		t.choose_game(id)
		t.start_solo(false)
		var g=r.g
		match id:
			1:
				for j in 40:
					r.play_bot()
					if g.turn==0 and not g.combo.is_empty():break
				t.hint_cards()
			7:t.arrange_hint()
			9:
				for j in 80:
					r.play_bot()
					if g.turn==0 and g.phase==1 and g.discards.size()>15:break
				t.tile_hint()
		await create_timer(1.1).timeout
		await RenderingServer.frame_post_draw
		var name={1:"guandan",7:"thirteen",9:"mahjong"}[id]
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../build/"+name+".png"))
		t.leave()
		DirAccess.remove_absolute(r.path_for(id))
	quit()
