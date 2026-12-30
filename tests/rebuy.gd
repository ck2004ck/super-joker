extends "lan_ui.gd"

func run():
	var t=game()
	t.net.set_process(false)
	t.net.save_prefix="user://rebuy-test-"+str(Time.get_ticks_usec())+"-"
	t.choose_game(0)
	t.solo_size=3
	t.holdem.set_mode(t,false,1)
	t.start_solo(false)
	var r=t.net
	var g=r.g
	assert(g.event_limit==1 and g.turn==0)
	for english in [false,true]:
		t.en=english
		t.table_ui()
		for n in ["2","2.5","3","4"]:
			await click(t,n+("BB" if english else "倍大盲"))
			assert(g.turn==0 and int(t.amount.text)==int(float(n)*10))
		t.cfg.bb_mode=true
		assert(t.felt.units(t,t.current,25)==("2.5 BB" if english else "2.5 大盲"))
		t.cfg.bb_mode=false
	t.en=false
	t.table_ui()
	assert(t.felt.amount(t.current,5,25)==25)
	t.clear_ui()
	var capped=t.current.duplicate(true)
	capped.min=60
	var slider=HSlider.new()
	t.panel.add_child(slider)
	t.felt.sizes(t,capped,0,slider)
	assert(t.panel.get_child_count()==2 and t.panel.get_child(1).text=="到 60")
	t.table_ui()
	for pair in [[25,20],[33,23],[50,30],[75,40],[100,50]]:
		assert(t.felt.amount({"pot":30,"target":10,"phase":2,"min":20,"ceiling":1000},0,pair[0])==pair[1])
	await click(t,"本局收支")
	assert(t.ledger_open)
	g.seats[0].cards=[10,23]
	g.seats[1].cards=[12,25]
	g.deck=[4,9,19,6,33,16,0,36]
	r.command("raise",1000)
	r.apply(1,"call",0)
	r.apply(2,"fold",0)
	assert(t.recap.visible and g.waiting_rebuy() and g.champion<0)
	r.command("start")
	assert(g.hand==1)
	await click(t,"补码")
	await click(t,"确认买入")
	assert(not g.waiting_rebuy() and not t.recap.visible)
	assert(g.seats[0].chips==1000 and g.seats[0].ledger.lost==1000)
	r.command("rebuy")
	assert(g.seats[0].chips==1000 and g.seats[0].invested==2000)
	r.command("start")
	assert(g.hand==2 and g.seats[0].active)
	assert(r.discard_progress())
	t.leave()
	for level in [0,2,3]:
		for accept in [true,false]:
			var h=preload("res://holdem.gd").new()
			h.configure({"event_limit":1})
			for i in 2:
				h.sit(str(i),str(i))
				h.seats[i].ready=true
			h.elapsed_ms=level*h.level_ms
			assert(h.start())
			h.seats[0].cards=[10,23]
			h.seats[1].cards=[12,25]
			h.deck=[4,9,19,6,33,16,0,36]
			assert(h.act(h.turn,"raise",1000))
			assert(h.act(h.turn,"call"))
			var loser=h.seats[0]
			assert(h.waiting_rebuy()==(level<3))
			assert(h.resolve_rebuy(loser,accept)==(level<3))
			assert(not h.resolve_rebuy(loser,true))
			if level<3 and accept:
				assert(h.champion<0 and loser.chips==1000 and h.start())
			else:assert(h.champion==1 and loser.place==2)
	print("PASS pot presets, rebuy choices, quota, expiry and championship")
	quit()
