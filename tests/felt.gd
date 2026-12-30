extends "lan_ui.gd"

func run():
	var t=game()
	var r=t.net
	var marker="user://felt-test-%s"%Time.get_ticks_usec()
	t.cfg.motion=false
	t.prefs_path=marker+".cfg"
	r.save_prefix=marker+"-"
	r.set_process(false)
	t.choose_game(0)
	t.solo_size=3
	t.start_solo(false)
	var g=r.g
	r.command("call")
	await click(t,"自动过牌")
	assert(t.felt.queue=="check")
	r.apply(1,"raise",30)
	assert(t.felt.queue=="")
	await click(t,"跟注 20")
	r.apply(2,"raise",60)
	assert(t.felt.queue=="" and g.turn==0)
	r.command("call")
	r.apply(1,"call",0)
	assert(g.phase==2)
	await click(t,"自动过牌")
	r.apply(1,"call",0)
	r.apply(2,"call",0)
	t.holdem.tick(t)
	assert(g.phase==3)
	r.apply(1,"call",0)
	r.apply(2,"call",0)
	for name in ["25%","33%","50%","75%","100%"]:
		await click(t,name)
		assert(t.amount.text==str({"25%":45,"33%":60,"50%":90,"75%":135,"100%":180}[name]))
	await click(t,"菜单")
	assert(r.solo_paused)
	await click(t,"偏好")
	await click(t,"显示单位")
	await click(t,"翻牌前快捷下注")
	await click(t,"#1")
	assert(t.cfg.pre_sizes[0]==22)
	await click(t,"返回")
	await click(t,"返回")
	r.command("fold")
	r.apply(1,"fold",0)
	assert(g.phase==5)
	t.holdem.deal_at=0
	t.cfg.delay=0
	t.holdem.tick(t)
	assert(g.hand==1)
	t.cfg.delay=3
	t.holdem.tick(t)
	assert(g.hand==2)
	r.discard_progress()
	t.leave()
	DirAccess.remove_absolute(t.prefs_path)
	for mode in [1,2]:
		t.holdem.settings={"freezeout":false,"style":0,"protect":mode,"minutes":5,"limit":-1}
		t.solo_size=2
		t.start_solo(false)
		g=r.g
		g.seats[0].cards=[12,25]
		g.seats[1].cards=[11,24]
		g.deck=[4,9,45,6,33,16,0,36]
		r.command("raise",1000)
		r.apply(1,"call",0)
		assert(t.dialog.shield and g.board.size()==3)
		if mode==1:
			await click(t,"50%")
			await click(t,"投保")
			assert(t.dialog.shield and g.board.size()==4)
			r.until=0
			r._process(0)
		else:await click(t,"接受")
		assert(g.phase==5 and not t.dialog.shield)
		assert(g.seats[0].ledger.won-g.seats[0].ledger.lost==g.seats[0].chips+g.seats[0].get("cover_balance",0)-1000)
		r.discard_progress()
		t.leave()
	print("PASS preactions, cancellation, five postflop sizes, custom options, manual/auto, insurance UI and timeout")
	quit()
