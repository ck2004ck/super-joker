extends SceneTree

func _initialize():
	run.call_deferred()

func shot(t,label,time=1.0):
	if DisplayServer.get_name()=="headless":return
	t.anim=time
	t.queue_redraw()
	await RenderingServer.frame_post_draw
	var file=ProjectSettings.globalize_path("res://../build/xiangqi-"+label+".png")
	assert(root.get_texture().get_image().save_png(file)==OK)

func run():
	var t=load("res://table.tscn").instantiate()
	root.add_child(t)
	t.set_process(false)
	t.net.set_process(false)
	t.net.save_prefix="user://trail-check-%s-"%Time.get_ticks_usec()
	t.cfg.merge({"motion":true,"eco":false,"english":false,"scale":2,"render":0,"season":0},true)
	t.apply_cfg()
	t.choose_game(10)
	var ui=t.chess_ui
	ui.settings.shared=true
	t.start_solo(false)
	assert(not ui.sliding)
	for pair in [[54,45],[82,65],[64,67],[64,1]]:
		var src=pair[0]
		var dst=pair[1]
		var move=src+100*dst
		assert(move in t.current.moves)
		var piece=t.current.board[src]
		var taken=t.current.board[dst]
		t.cmd("move",move)
		assert(ui.sliding and ui.captured==taken and t.current.last==move)
		assert(t.current.board[src]==0 and t.current.board[dst]==piece)
		var path=ui.move_path(t.current,src,dst,piece)
		assert(ui.slide_position(path,0.0)==ui.center(t.current,src))
		assert(ui.slide_position(path,1.0).is_equal_approx(ui.center(t.current,dst)))
		if src==82:assert(path[1]==ui.center(t.current,73))
		if src==64 and dst==1:await shot(t,"capture-mid",0.16)
		await shot(t,str(dst))
		ui.flip=true
		var flipped=ui.move_path(t.current,src,dst,piece)
		for k in path.size():assert(path[k]+flipped[k]==Vector2(1280,784))
		ui.flip=false
		t.net.publish(false)
		assert(not ui.sliding)
		t.cmd("undo")
		assert(not ui.sliding and t.current.last==-1 and t.current.board[dst]==taken)
	t.cmd("move",6582)
	t.cmd("move",3627)
	assert("马八进七" in t.current.log[-2] and "卒一进一" in t.current.log[-1])
	assert("b1 → c3" in t.current.log_en[-2] and "a7 → a6" in t.current.log_en[-1])
	t.toggle_log()
	await shot(t,"log")
	t.toggle_log()
	t.cmd("undo")
	assert(not ui.sliding and t.current.last==6582)
	t.cmd("resign")
	t.recap.inspect(t)
	ui.seek(t,0)
	assert(not ui.sliding and ui.replay[82]==5)
	ui.seek(t,1)
	assert(ui.sliding and ui.replay[65]==5)
	await shot(t,"replay")
	t.cmd("start")
	assert(not ui.sliding and ui.frame==-1 and t.current.last==-1)
	assert(t.net.discard_progress())
	t.net.close_room()
	t.choose_game(11)
	t.start_solo(false)
	for m in [3652,1608,2836,2711,1928]:
		t.cmd("move",m)
		assert(ui.sliding)
	assert(ui.victim==27 and ui.captured==-6)
	await shot(t,"chess-capture",0.12)
	assert("白兵 · 五列二行至五列四行" in t.current.log[0])
	assert("吃过路兵" in t.current.log[-1] and "e5 → d6 e.p." in t.current.log_en[-1])
	t.toggle_log()
	await shot(t,"chess-cn")
	t.en=true
	t.table_ui()
	await shot(t,"chess-en")
	var board=t.current.board.duplicate()
	board[8]=6
	var promotion=t.net.g.move_text(board,20008,"Test",-1)
	assert("升后" in promotion[0] and "a7 → a8=Q" in promotion[1])
	var castle=t.net.g.move_text(board,6260,"Test",-1)
	assert("王车短易位" in castle[0] and "O-O" in castle[1])
	assert(t.net.discard_progress())
	t.net.close_room()
	print("PASS Xiangqi: short move, horse, cannon, capture, flip, duplicate state, undo, replay and rematch")
	quit()
