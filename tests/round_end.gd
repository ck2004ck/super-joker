extends SceneTree

func _initialize():
	run.call_deferred()

func shot(t,id):
	if DisplayServer.get_name()=="headless":return
	await create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	var path=ProjectSettings.globalize_path("res://../build/round-end-%02d.png"%id)
	assert(root.get_texture().get_image().save_png(path)==OK)

func run():
	seed(661)
	var t=load("res://table.tscn").instantiate()
	root.add_child(t)
	var r=t.net
	r.set_process(false)
	r.save_prefix="user://round-test-%s-"%Time.get_ticks_usec()
	t.cfg.merge({"motion":true,"eco":false,"english":false,"scale":2,"render":0,"season":0},true)
	t.apply_cfg()
	for id in t.Catalog.OPEN:
		t.choose_game(id)
		if id==9:
			r.region=1
			t.open_game()
		t.start_solo(false)
		var steps=0
		while r.g.phase!=5:
			if id==0:r.apply(r.g.turn,"call",0)
			elif id>=10 and steps<6:r.play_bot()
			elif id==10:t.cmd("resign")
			elif id==11:r.apply(1,"resign",0)
			elif id in [2,3] and r.g.phase==2:r.apply(r.g.turn,"bid",3)
			else:r.play_bot()
			steps+=1
			assert(steps<800)
		var v=t.current
		if id==0:
			assert(not t.recap.visible)
			t.recap.reopen(t)
		assert(t.recap.visible and t.recap.stats.size()==3)
		assert(v.seats[0].delta==v.seats[0].chips-1000)
		if id in r.SCORED:
			var tally=v.seats[0].ledger
			assert(tally.count==1 and tally.won-tally.lost==v.seats[0].delta)
			r.publish(false)
			assert(t.current.seats[0].ledger==tally)
		if id==10:assert(t.recap.mood==-1)
		if id==11:assert(t.recap.mood==1)
		await shot(t,id)
		if id==8:
			var push=v.duplicate(true)
			push.seats[0].delta=0
			t.recap.describe(t,push)
			assert(t.recap.mood==0 and t.recap.heading=="本局平局")
		if id==0:
			var net=v.seats[0].delta
			r.g.seats[0].chips=0
			r.publish(false)
			t.cmd("ready")
			assert(t.current.seats[0].chips==0 and t.current.seats[0].delta==net)
			r.g.seats[0].chips=1000+net
			r.publish(false)
		t.back_out()
		assert(not t.recap.visible)
		t.en=true
		t.recap.reopen(t)
		assert(t.recap.visible)
		t.en=false
		t.cmd("start")
		assert(r.g.hand==2 and not t.recap.visible)
		assert(r.discard_progress())
		t.leave()
		print("PASS recap: ",id)
	t.choose_game(2)
	t.start_solo(false)
	for j in 3:r.apply(r.g.turn,"bid",0)
	assert(t.recap.visible and t.recap.heading=="本局流局")
	assert(r.discard_progress())
	t.leave()
	t.choose_game(10)
	t.chess_ui.settings.shared=true
	t.start_solo(false)
	t.cmd("draw")
	assert(t.recap.visible and t.recap.heading=="本局平局")
	t.cmd("start")
	t.cmd("resign")
	assert(t.recap.heading=="黑方获胜")
	assert(r.discard_progress())
	t.leave()
	print("PASS no free rebuy, push, no bids, shared draw and shared victory")
	quit()
