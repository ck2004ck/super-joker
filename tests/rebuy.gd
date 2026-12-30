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
	for label in ["2BB","2.5BB","3BB","4BB"]:
		await click(t,label)
		assert(g.turn==0 and int(t.amount.text)=={"2BB":20,"2.5BB":25,"3BB":30,"4BB":40}[label])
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
