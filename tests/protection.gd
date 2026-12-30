extends SceneTree
const H=preload("res://holdem.gd")
const P=H.Protection

func make(mode,street=3,pace=false):
	var g=H.new()
	g.configure({"freezeout":false,"protect":mode})
	for i in 3:
		g.sit(str(i),str(i))
		g.seats[i].ready=true
	assert(g.start())
	g.seats[0].cards=[12,25]
	g.seats[1].cards=[11,24]
	g.seats[2].cards=[10,23]
	g.pace_runout=pace
	g.phase=street
	g.board=[0,16,33,45].slice(0,street+1)
	g.deck=[1,4,9,8,37,3,50,7]
	for i in 3:
		var p=g.seats[i]
		p.total=[400,1000,1000][i]
		p.chips=0
		p.bet=0
		p.last=-1
	g.advance(0)
	return g

func _initialize():
	seed(7802)
	for short_deck in [true,false]:
		var deck=range(52).filter(func(c):return not short_deck or c%13>=4)
		for j in 1500:
			deck.shuffle()
			var a=deck.slice(0,7)
			var b=deck.slice(0,5)+deck.slice(7,9)
			var diff=signi(H.rank7(a,short_deck)[0]-H.rank7(b,short_deck)[0])
			assert(signi(P.score(a,short_deck)-P.score(b,short_deck))==diff,str([a,b]))
	print("PASS 3000 equity rank comparisons with canonical full/short evaluator")
	assert(P.price(10000,0.8,1)==7920)
	var g=make(2)
	assert(g.offers.size()==2 and g.board.size()==4 and g.turn==-1,str(g.offers))
	var v=g.view(0)
	assert(v.seats.all(func(p):return p.cards.size()==2 and not p.has("key")))
	assert(not g.decide(1,true))
	var credit=g.offers[0].credit
	assert(g.decide(0,true) and not g.decide(0,true))
	assert(g.decide(1,false) and g.phase==5)
	assert(g.seats[0].chips==credit)
	assert(g.seats.reduce(func(a,p):return a+p.chips,0)+g.reserve==2400)
	assert(g.payouts.reduce(func(a,p):return a+p.amount,0)+g.reserve==2400)
	g=make(1,2)
	assert(g.offers and g.board.size()==3 and g.offers[0].cap==400)
	var snapshot=g.offers.duplicate(true)
	var other=make(1,2)
	other.deck.reverse()
	other.quoted=0
	other.stop_runout()
	assert(other.offers==snapshot)
	assert(not g.decide(0,true,0))
	var mask=P.mask(g.offers[0])|(3<<52)
	assert(g.decide(0,true,mask))
	while g.offers:
		var o=g.offers[0]
		assert(g.decide(o.seat,true,P.mask(o)|(3<<52)))
	assert(g.phase==5)
	assert(g.seats.reduce(func(a,p):return a+p.chips+p.get("cover_balance",0),0)+g.reserve==2400)
	g=make(0,2,true)
	assert(g.phase==2 and g.running_out and g.rates and g.view(0).seats[1].cards.size()==2)
	assert(g.run_next() and g.phase==3 and g.running_out)
	assert(g.run_next() and g.phase==5 and not g.running_out)
	g=make(3)
	assert(g.board_b.size()==5 and g.board_b.slice(0,4)==g.board.slice(0,4))
	g=H.new()
	g.configure({"freezeout":true,"protect":1})
	assert(not g.rules.protect)
	print("PASS EV / coverage, separate side pots, privacy, conservation, duplicate and invalid decisions, two runs")
	quit()
