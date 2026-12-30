extends "lan_ui.gd"
func run():
	var t=game()
	t.cfg.motion=false
	t.cfg.guard=true
	t.cfg.peek=true
	t.cfg.delay=0
	var r=t.net
	r.set_process(false)
	r.save_prefix="user://experience-%d-"%Time.get_ticks_usec()
	t.archive.path=r.save_prefix+"history.dat"
	t.choose_game(0)
	t.solo_size=3
	t.start_solo(false)
	var g=r.g
	assert(t.felt.hidden(t) and not g.show_cards(0,3))
	var e=InputEventMouseButton.new()
	e.position=t.to_global(Vector2(640,522))
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	t._input(e)
	assert(not t.felt.hidden(t))
	e.pressed=false
	t._input(e)
	assert(t.felt.hidden(t))
	var sample=t.current.duplicate(true)
	sample.phase=2
	sample.board=[0,1,2]
	sample.seats[0].cards=[3,25]
	assert("顺/花补牌" in t.felt.describe(t,sample))
	sample.observer=true
	assert(t.felt.describe(t,sample)=="")
	t.wager("raise",501)
	assert(t.dialog.visible and g.turn==0)
	await click(t,"取消")
	t.wager("raise",500)
	assert(not t.dialog.visible and g.turn==1)
	r.apply(1,"fold",0)
	r.apply(2,"fold",0)
	assert(g.phase==5 and not t.recap.visible and g.can_show(0))
	assert(not g.show_cards(1,1) and not g.show_cards(0,4))
	assert(g.view(1).seats[0].cards.is_empty())
	await click(t,"亮牌")
	await click(t,"亮左牌")
	var left=g.view(1).seats[0].cards
	assert(left==[g.seats[0].cards[0],-1] and t.Guide.card_names(left).ends_with("?"))
	assert(g.view(-1).seats[0].cards==left and not g.show_cards(0,1))
	r.command("show_cards",2)
	assert(not g.can_show(0) and g.view(1).seats[0].cards==g.seats[0].cards)
	r.command("start")
	assert(not g.shown and g.view(1).seats[0].cards.is_empty())
	if g.turn==0:r.command("fold")
	else:r.apply(g.turn,"raise",40)
	while g.phase!=5:r.apply(g.turn,"fold",0)
	var winner=g.winners[0]
	assert(winner!=0)
	r.apply(winner,"show_cards",2)
	var frames=t.archive.pending.back().frames
	assert(frames[-2].seats[winner].cards.is_empty())
	assert(frames[-1].seats[winner].cards==[-1,g.seats[winner].cards[1]])
	t.archive.commit(t,false)
	assert(r.discard_progress())
	t.leave()
	for count in [2,3,4,6,7,22]:
		var h=t.H.new()
		h.cap=count
		h.field_size=count
		for i in count:
			assert(h.sit(str(i),str(i))==i)
			h.seats[i].place=2 if i==2 else i+1
		h.prizes()
		assert(h.seats.reduce(func(n,p):return n+p.reward,0)==h.prize_pool)
		assert(h.seats.reduce(func(n,p):return n+p.chips,0)==count*h.buy)
		if count>2:assert(absi(h.seats[1].reward-h.seats[2].reward)<=1)
	t.choose_game(0)
	t.holdem.set_mode(t,false,0)
	t.solo_size=2
	t.start_solo(false)
	g=r.g
	g.pace_runout=true
	g.seats[0].cards=[12,25]
	g.seats[1].cards=[10,23]
	g.deck=[4,9,19,6,33,16,0,36]
	r.command("raise",1000)
	r.apply(1,"call",0)
	for size in [0,3,4]:
		assert(g.running_out and g.board.size()==size)
		if size==4:assert(r.bot_at-r.synced_at==1500)
		r.bot_at=0
		r._process(0)
	assert(g.champion==0 and not t.recap.visible)
	await click(t,"领奖台")
	assert(t.recap.podium.size()==2)
	assert(r.discard_progress())
	t.archive.commit(t,false)
	t.leave()
	print("PASS privacy, guard boundary, hidden reveal, replay, split awards, runout and podium")
	quit()
