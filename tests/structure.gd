extends "lan_ui.gd"
const H=preload("res://holdem.gd")
func make(d):
	var g=H.new()
	g.configure(d)
	for i in 3:
		g.sit(str(i),str(i))
		g.seats[i].ready=true
	assert(g.start())
	return g

func run():
	var t=game()
	t.cfg.motion=false
	t.choose_game(0)
	await click(t,"高级规则")
	await click(t,"比赛预设")
	await click(t,"快速")
	assert(t.VALUES[0][t.options[0]]==3000 and t.holdem.settings.minutes==5 and t.options[1]==2)
	var g=make({"event_limit":3,"quota":1,"threshold":100,"late":2,"bba":1,"rest":15,"ties":1})
	assert(g.seats[2].ante==10 and g.seats[2].bet==10 and g.view(0).pot==25)
	assert(g.sit("late","late")==3)
	g.elapsed_ms=900000
	assert(g.act(0,"fold") and g.act(1,"fold"))
	assert(not g.sit("closed","closed")>=0 and g.waiting_rebuy())
	assert(g.resolve_rebuy(g.seats[0],true) and g.left(g.seats[0])==0)
	assert(g.resolve_rebuy(g.seats[1],false))
	assert(g.break_left and not g.start())
	for p in g.seats:assert(g.skip_break(p))
	assert(g.start())
	assert(g.seats.reduce(func(sum,p):return sum+p.total+p.chips,0)==5000)
	g=make({"addon":1,"cutoff":1})
	g.elapsed_ms=g.level_ms
	g.act(0,"fold")
	g.act(1,"fold")
	assert(g.waiting_rebuy() and g.seats[0].choice=="addon")
	for p in g.seats:assert(g.resolve_rebuy(p,true))
	assert(g.addon_done and g.start())
	g=make({"reentry":1})
	g.seats[0].cards=[10,23]
	g.seats[1].cards=[12,25]
	g.deck=[4,9,19,6,33,16,0,36]
	g.act(0,"raise",1000)
	g.act(1,"call")
	g.act(2,"fold")
	assert(g.seats[0].choice=="entry" and g.resolve_rebuy(g.seats[0],true) and g.entries==4)
	print("PASS advanced UI, preset, BBA, break vote, countdown, late entry, threshold, cap, add-on and re-entry")
	quit()
