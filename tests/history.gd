extends "lan_ui.gd"
func run():
	var t=game()
	var a=t.archive
	var r=t.net
	r.set_process(false)
	t.cfg.motion=false
	r.save_prefix="user://archive-test-%d-"%Time.get_ticks_usec()
	a.path=r.save_prefix+"history.dat"
	t.choose_game(0)
	t.solo_size=3
	for save in [false,true]:
		t.start_solo(false)
		var g=r.g
		r.command("raise",30)
		r.apply(1,"raise",60)
		r.apply(2,"fold",0)
		r.command("fold")
		assert(g.phase==5 and g.seats[1].flags.three)
		assert(a.pending.size()==1)
		var h=a.pending[0]
		assert(h.flags.vpip and h.flags.pfr and h.delta==-30)
		for f in h.frames:
			assert(not f.has("deck") and f.seats[1].cards.is_empty() and f.seats[2].cards.is_empty())
			assert(not f.seats[0].has("key"))
		t.confirm_leave()
		t.solo_exit(save)
		assert(FileAccess.file_exists(a.path)==save)
	t.go("main")
	assert(not t.panel.get_children().any(func(c):return c.text=="历史战绩"))
	var links=t.panel.get_children().filter(func(c):return c.text=="@ck")
	assert(links.size()==1 and links[0].icon and links[0].pressed.is_connected(t.open_project_repo))
	assert(t.PROJECT_REPO=="https://github.com/ck2004ck/super-joker")
	assert(links[0].tooltip_text.contains("仓库"))
	t.choose_game(0)
	assert(not t.panel.get_children().any(func(c):return c.text=="@ck"))
	await click(t,"历史战绩")
	assert(a.records.size()==1)
	await click(t,a.records[0].date)
	await click(t,"#1")
	await click(t,"下一步")
	await click(t,"收藏")
	var b=preload("res://history.gd").new()
	b.path=a.path
	b.load_local()
	assert(b.records[0].star)
	assert(b.stats(b.records).net==-30)
	assert(b.stats([]).n==0 and b.stats([]).points==[0])
	var extra=a.records[0].duplicate(true)
	extra.id="other"
	extra.hand=2
	extra.date="2000-01-01 11:22:33"
	extra.style=4
	extra.event=not a.records[0].event
	extra.star=false
	extra.delta=120
	a.records.append(extra)
	a.day="2000-01-01"
	assert(a.stats(a.filtered()).net==120)
	a.style=0
	assert(a.filtered().is_empty())
	a.day=""
	a.style=-1
	a.event=int(extra.event)
	assert(a.filtered()==[extra])
	a.event=-1
	a.starred=true
	assert(a.stats(a.filtered()).net==-30)
	a.starred=false
	a.open(t)
	await click(t,a.records[0].date)
	await click(t,"★ #1")
	await click(t,"删除此手")
	await click(t,"取消")
	assert(a.records.size()==2)
	await click(t,"删除此手")
	await click(t,"确认删除")
	assert(a.records==[extra],str([a.records.map(func(v):return v.id),t.dialog.heading,t.msg]))
	await click(t,"筛选与管理")
	await click(t,"清空战绩")
	await click(t,"确认删除")
	assert(a.records.is_empty())
	b.loaded=false
	b.load_local()
	assert(b.records.is_empty())
	# Simulate a fresh process: loading a settled save must not recreate
	# the hand just deleted, even if the room publishes it again.
	t.dialog.dismiss()
	t.archive=b
	var finished=r.path_for(0)
	t.resume_solo(finished)
	assert(t.current.phase==5)
	r.publish(false)
	t.confirm_leave()
	t.solo_exit(true)
	assert(b.records.is_empty())
	print("PASS deleted hand stays deleted on reload")
	# Discarding the end of a resumed hand must not suppress the next finish.
	t.start_solo(false)
	var slot=r.slot_path
	r.apply(r.g.turn,"call",0)
	t.confirm_leave()
	t.solo_exit(true)
	for keep in [false,true]:
		t.resume_solo(slot)
		assert(t.current.phase==1)
		while r.g.phase!=5:r.apply(r.g.turn,"call",0)
		r.publish(false)
		assert(b.pending.size()==1 and b.pending[0].frames.size()>1)
		t.confirm_leave()
		t.solo_exit(keep)
		assert(b.records.size()==int(keep))
	print("PASS discarded finish can be replayed and saved exactly once")
	DirAccess.remove_absolute(a.path)
	DirAccess.remove_absolute(finished)
	DirAccess.remove_absolute(slot)
	print("PASS private replay, PFR/3bet, chart, favorites, discard versus save")
	quit()
