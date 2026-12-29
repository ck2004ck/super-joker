extends SceneTree
func _initialize():
	run.call_deferred()

func shot(name):
	if DisplayServer.get_name()=="headless":return
	await create_timer(0.26).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../build/test103-"+name+".png"))

func run():
	var t=load("res://table.tscn").instantiate()
	root.add_child(t)
	var r=t.net
	r.set_process(false)
	r.save_prefix="user://ui103-"+str(Time.get_ticks_usec())+"-"
	t.cfg.english=false
	t.apply_cfg()
	t.go("games")
	await shot("games")
	for id in range(12):
		t.choose_game(id)
		if id==9:
			assert(t.panel.get_children().filter(func(b):return b.has_meta("region")).size()==10)
			t.turn_regions(2)
			assert(t.panel.get_children().filter(func(b):return b.has_meta("region")).size()==4)
			t.region_rows("广东")
			assert(t.region_offset==0 and t.panel.get_children().filter(func(b):return b.has_meta("region")).size()==4)
			t.region_rows("南京")
			assert(t.panel.get_children().filter(func(b):return b.has_meta("region")).size()==2)
			t.region_rows("")
			await shot("regions")
			r.region=1
			t.open_game()
		assert(t.page=="solo")
		if id>=10:
			t.chess_ui.settings.shared=true
			t.go("solo")
			await shot("solo")
		t.solo_size=t.Catalog.MAX[id]
		t.start_solo(false)
		assert(r.g.phase!=0)
		if id in [0,1,4,9,10,11]:await shot(str(id))
		if id>=10:
			var m=r.g.legal_moves[0]
			var src=t.chess_ui.center(t.current,m%100)
			var dst=t.chess_ui.center(t.current,int(m/100)%100)
			t.chess_ui.tap(t,t.current,src,true)
			t.chess_ui.tap(t,t.current,dst,false)
			assert(r.g.turn==1)
			t.cmd("undo")
			assert(r.g.turn==0)
		if id==0:
			while r.g.phase==1:r.apply(r.g.turn,"call",0)
		t.guide.open_panel()
		assert(r.solo_paused)
		if id==0:
			assert(t.guide.best_cards.size()==5)
			await shot("guide")
		for lang in [true,false]:
			t.en=lang
			for k in 3:t.guide.select(k)
		t.back_out()
		assert(not r.solo_paused)
		assert(r.resume_game(id))
		if id>=10:
			t.cmd("resign")
			assert(t.current.phase==5)
			t.chess_ui.seek(t,0)
			t.cmd("start")
			assert(t.current.phase==1 and t.current.first_side==1)
		t.leave()
		DirAccess.remove_absolute(r.path_for(id))
	print("PASS 12 UI, both languages, tabs, checkpoints, board tap/undo/replay")
	quit()
