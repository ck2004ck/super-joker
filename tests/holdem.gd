extends SceneTree
const H=preload("res://holdem.gd")

func _initialize():
	run.call_deferred()

func make(style,n,cash=false):
	var g=H.new()
	g.configure({"style":style,"freezeout":not cash,"minutes":1})
	g.cap=n
	for i in n:
		g.sit(str(i),str(i))
		g.seats[i].ready=true
	return g

func play(g):
	var steps=0
	while g.turn>=0:
		var i=g.turn
		var v=g.view(i)
		var op="call"
		if g.style>=H.FLOP:
			assert(v.house_cards.is_empty())
			op=v.house_actions.pick_random()
		elif v.raise and v.ceiling>g.target and (g.style==H.SHOVE or randi()%4==0):
			op="raise"
		elif randi()%6==0:op="fold"
		assert(g.act(i,op,v.ceiling),str([g.style,g.phase,op,v.ceiling]))
		steps+=1
		assert(steps<600)
	assert(g.phase==5 and g.seats.all(func(p):return p.chips>=0 and p.total==0))

func run():
	seed(123)
	for style in H.CN.size():
		var n=H.capacity(style)
		for k in 12:
			var g=make(style,n if k%2 else g_min(style))
			assert(g.start())
			play(g)
			if style<H.FLOP:
				assert(g.seats.reduce(func(a,p):return a+p.chips,0)==g.seats.size()*1000)
			else:assert(g.house_cards.size()==2 and g.board.size()==5)
		print("PASS ",H.CN[style]," min/max tables")
	var g=make(H.POT,3)
	assert(g.start() and g.ceiling_for(0)==35)
	assert(not g.act(0,"raise",36) and g.act(0,"raise",35))
	assert(g.ceiling_for(1)==115)
	g=make(H.FIXED,3)
	assert(g.start() and not g.act(0,"raise",21))
	for n in [20,30,40]:assert(g.act(g.turn,"raise",n))
	assert(not g.can_raise(g.turn))
	while g.phase<3:assert(g.act(g.turn,"call"))
	assert(g.minimum()==20)
	assert(H.five([12,4,5,6,7],true)/759375==8)
	assert(H.five([4,6,8,10,12],true)>H.five([4,17,30,8,21],true))
	g=make(H.NL,2)
	g.seats[1].chips=3
	assert(g.start() and g.phase==5)
	g=make(H.NL,3)
	assert(g.start())
	g.seats[0].cards=[10,23]
	g.seats[1].cards=[12,25]
	g.seats[2].cards=[11,24]
	g.deck=[4,9,19,6,33,16,0,36]
	assert(g.act(0,"raise",1000) and g.act(1,"call") and g.act(2,"call"))
	assert(g.champion==1 and g.seats[1].chips==3000 and g.seats[0].place==2 and g.seats[2].place==2)
	assert(not g.start() and not g.rebuy(g.seats[0]) and g.sit("x","x")==-1)
	print("PASS limits, short deck, short blind, simultaneous elimination")
	await ui()
	quit()

func g_min(style):
	return 1 if style>=H.FLOP else 2

func ui():
	var t=load("res://table.tscn").instantiate()
	root.add_child(t)
	var r=t.net
	r.set_process(false)
	r.save_prefix="user://holdem-test-%s-"%Time.get_ticks_usec()
	for style in H.CN.size():
		t.choose_game(0)
		t.holdem.settings.style=style
		t.holdem.settings.freezeout=style<H.FLOP
		t.solo_size=g_min(style)
		t.start_solo(false)
		assert(r.g.phase>0)
		t.guide.open_panel()
		for tab in 3:t.guide.select(tab)
		t.guide.close_panel()
		await process_frame
		while r.g.phase!=5:
			r.play_bot()
			await process_frame
		assert(t.recap.visible==(r.g.seats[0].chips==0))
		assert(r.discard_progress())
		t.leave()
	print("PASS all Hold'em UI variants")
	for test in [[H.NL,false,18],[H.SHORT,false,10],[H.NL,true,22],[H.SHORT,true,14],[H.DOUBLE,false,18],[H.CHOICE,false,21]]:
		t.choose_game(0)
		t.holdem.settings={"style":test[0],"freezeout":test[1],"protect":3,"limit":-1,"minutes":5}
		t.solo_size=22
		t.go("solo")
		assert(t.solo_size==test[2])
		t.cycle_seats()
		assert(t.solo_size==g_min(test[0]),str(test))
		var d=t.holdem.settings.duplicate()
		d.id=0
		assert(preload("res://room_rules.gd").caps(d,1)[0]==test[2])
	print("PASS run-it-twice seat limits and wraparound")
	for event in [true,false]:
		t.choose_game(0)
		t.holdem.settings={"style":0,"minutes":1,"freezeout":event,"limit":1}
		t.solo_size=3
		t.start_solo(false)
		var g=r.g
		g.seats[0].cards=[10,23]
		g.seats[1].cards=[12,25]
		g.deck=[4,9,19,6,33,16,0,36]
		g.elapsed_ms=61000
		r.command("raise",1000)
		r.apply(1,"call",0)
		r.apply(2,"fold",0)
		assert(g.seats[0].chips==0 and t.recap.visible)
		assert(r.resume_game(0))
		g=r.g
		r.command("ready")
		assert(g.seats[0].chips==0)
		if event:
			for op in ["rebuy","removebot","clear","lobby","addbot"]:r.command(op)
			assert(g.seats.size()==3 and g.seats[0].place==3)
			t.holdem.personal(t)
			assert(t.dialog.visible)
			t.holdem.watch(t)
			t.holdem.deal_at=0
			t.holdem.tick(t)
			assert(g.hand==2 and g.stakes==20 and g.big==1 and g.small==2)
			assert(g.seats[0].cards.is_empty() and r.snap.seats.all(func(s):return s.cards.is_empty()))
		else:
			r.command("rebuy")
			r.command("rebuy")
			assert(g.seats[0].ledger=={"won":0,"lost":1000,"count":1})
			assert(g.seats[0].chips==1000 and g.seats[0].invested==2000 and g.seats[0].delta==-1000)
			t.holdem.personal(t)
			assert(g.seats[0].retired and g.seats[0].cashed==1000 and g.seats[0].chips==0)
			t.holdem.watch(t)
			r.command("start")
			assert(g.hand==2 and g.stakes==10 and not g.seats[0].active)
		assert(r.discard_progress())
		t.leave()
	print("PASS cash-out, event lock, blind clock, no free chips, spectator privacy and restore")
