extends "lan_ui.gd"
func run():
	seed(109)
	var t=game()
	var j=t.journal
	var r=t.net
	t.cfg.motion=false
	r.set_process(false)
	r.save_prefix="user://journal-test-%s-"%Time.get_ticks_usec()
	j.prefix=r.save_prefix+"records-"
	for id in range(1,12):
		t.choose_mode(false)
		t.choose_game(id)
		if id==9:
			r.region=2
			t.open_game()
		await click(t,"历史战绩")
		assert(not j.rows)
		t.back_out()
		t.start_solo(false)
		var steps=0
		while r.g.phase!=5:
			if id>=10 and steps==6:t.cmd("resign")
			elif id in [2,3] and r.g.phase==2:r.apply(r.g.turn,"bid",3)
			else:r.play_bot()
			steps+=1
			assert(steps<800)
		var end=t.current.board.duplicate()
		r.publish(false)
		assert(j.pending.size()==1 and j.pending[0].score==t.current.seats[0].delta)
		t.back_out()
		t.confirm_leave()
		t.solo_exit(true)
		assert(r.resume_game(id))
		t.back_out()
		t.confirm_leave()
		t.solo_exit(true)
		t.online_menu=true
		t.enter_lobby()
		await click(t,"历史战绩")
		assert(j.rows.size()==1 and j.rows[0].game==id)
		await click(t,j.rows[0].date.left(16))
		if id>=10:
			await click(t,"逐步复盘")
			await click(t,"下一步")
			assert(j.notation.contains("方") or j.notation.contains("列"))
			await click(t,"终局")
			assert(j.board_ui.replay==end and t.current.is_empty())
			t.back_out()
			assert(t.page=="lobby" and t.dialog.visible)
		await click(t,"删除此局")
		await click(t,"确认删除")
		assert(j.read_rows(id).is_empty())
		t.back_out()
		assert(r.resume_game(id))
		r.publish(false)
		assert(not j.pending)
		t.back_out()
		t.confirm_leave()
		t.solo_exit(true)
		DirAccess.remove_absolute(j.path(id))
		DirAccess.remove_absolute(r.path_for(id))
		print("PASS history ",id)
	t.choose_mode(false)
	t.choose_game(10)
	t.chess_ui.settings.shared=true
	t.start_solo(false)
	t.cmd("draw")
	assert(j.stats(j.pending).shared==1 and not j.stats(j.pending).d)
	t.back_out()
	t.confirm_leave()
	t.solo_exit(false)
	assert(not j.pending and not FileAccess.file_exists(j.path(10)))
	print("PASS discard and shared")
	quit()
