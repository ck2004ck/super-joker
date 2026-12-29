extends SceneTree
const P=preload("res://poker.gd")
func _init():
	var g=P.new()
	assert(P.five([12,0,1,2,3])<P.five([0,1,2,3,4]))
	for i in 3:g.sit(str(i),str(i))
	g.seats[0].chips=40
	g.seats[1].chips=80
	g.seats[2].chips=120
	for p in g.seats:p.ready=true
	assert(g.start())
	assert(g.turn==0 and g.view(0).seats[1].cards.is_empty())
	g.seats[0].cards=[12,25]
	g.seats[1].cards=[11,24]
	g.seats[2].cards=[10,23]
	g.deck=[4,9,19,6,33,16,0,36]
	assert(g.act(0,"raise",40))
	assert(g.act(1,"raise",80))
	assert(g.act(2,"call"))
	assert(g.seats.map(func(p):return p.chips)==[120,80,40])
	g=P.new()
	for i in 2:g.sit(str(i),str(i))
	for p in g.seats:p.ready=true
	assert(g.start() and g.turn==g.dealer and g.seats[g.dealer].bet==5)
	assert(not g.act(g.turn,"raise",11))
	assert(g.act(g.turn,"call") and g.turn!=g.dealer)
	g.board=[8,9,10,11,12]
	g.settle()
	assert(g.seats[0].chips==1000 and g.seats[1].chips==1000)
	seed(712)
	for n in range(2,10):
		for k in 60:
			g=P.new()
			var sum=0
			for i in n:
				g.sit(str(i),str(i))
				g.seats[i].chips=randi_range(1,250)
				g.seats[i].ready=true
				sum+=g.seats[i].chips
			assert(g.start())
			var c=0
			while g.turn>=0:
				var i=g.turn
				var p=g.seats[i]
				var r=randi()%5
				if r==0:g.act(i,"fold")
				elif r==1 and g.can_raise(i) and p.bet+p.chips>g.target:g.act(i,"raise",p.bet+p.chips)
				else:g.act(i,"call")
				c+=1
				assert(c<200)
			for p in g.seats:sum-=p.chips
			assert(sum==0 and g.phase==5)
	print("PASS 480 hands + fixed pots / privacy / heads-up")
	quit()
