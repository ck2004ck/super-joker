extends SceneTree
const R=preload("res://room.gd")
const Chess=preload("res://chess.gd")
func _initialize():
	run.call_deferred()
func game(id):
	var g=Chess.new()
	g.variant=id
	for i in 2:
		g.sit(str(i),str(i))
		g.seats[i].ready=true
	assert(g.start())
	return g

func perft(g,side,depth):
	var moves=g.moves_for(side)
	if depth==1:return moves.size()
	var state=g.state()
	var total=0
	for m in moves:
		g.push_move(m)
		total+=perft(g,-side,depth-1)
		g.restore(state)
	return total

func run():
	seed(103)
	var r=R.new()
	root.add_child(r)
	for spec in [[0,22],[1,6],[1,8],[3,5],[3,6],[4,17],[5,5],[5,6],[6,6],[6,8],[7,5],[7,6],[7,7],[7,8],[8,11],[9,4,1],[9,4,2],[9,4,3],[9,4,4]]:
		r.region=spec[2] if spec.size()==3 else 0
		r.setup(spec[0])
		var g=r.g
		for k in spec[1]:g.sit("","bot-"+str(k))
		for h in (4 if spec[0]==7 else 16):
			for s in g.seats:
				s.ready=true
				s.chips=1000
			assert(g.start(),str(spec))
			var limit=0
			while g.phase!=5:
				var move=g.auto_move(h%3) if spec[0] else ["call",0]
				assert(g.act(g.turn,move[0],move[1]),str([spec,move,g.turn]))
				limit+=1
				assert(limit<1200,str(spec))
			if spec[0]!=8:assert(g.seats.reduce(func(a,p):return a+p.chips,0)==1000*spec[1],str(spec))
			if spec[0]==0:assert(g.deck.is_empty())
		print("PASS full table ",spec)
	r.close_room()
	var chess=game(11)
	assert(perft(chess,1,3)==8902)
	for m in [453,0]: # invalid moves must leave the position intact
		assert(not chess.act(0,"move",m))
	for m in [4553,2812,3854,3903]:
		var play=m
		assert(chess.act(chess.turn,"move",play),str(play))
	assert(chess.phase==5 and chess.winners==[1])
	chess=game(11)
	for m in [3652,1608,2836,2711]:assert(chess.act(chess.turn,"move",m))
	assert(chess.act(0,"move",1928) and chess.board[27]==0)
	chess.takebacks=true
	chess.shared=true
	assert(chess.act(1,"undo") and chess.ep==19 and chess.board[27]==-6)
	chess.board.fill(0)
	chess.board[4]=-1
	chess.board[60]=1
	chess.board[63]=3
	chess.board[8]=6
	assert(6260 in chess.moves_for(1) and 50008 in chess.moves_for(1))
	chess.board[5]=-3
	assert(6260 not in chess.moves_for(1))
	var cn=game(10)
	assert(perft(cn,1,2)==1920)
	cn.board.fill(0)
	cn.board[4]=-1
	cn.board[85]=1
	cn.board[40]=3
	assert(4140 not in cn.moves_for(1))
	cn.board[82]=5
	cn.board[73]=6
	assert(63 not in cn.targets(82))
	for id in [10,11]:
		var g=game(id)
		for j in 40:
			if g.phase==5:break
			var m=g.auto_move(j%4)
			assert(g.act(g.turn,m[0],m[1]))
		assert(not g.view(0).seats[1].has("key"))
	print("PASS chess, xiangqi: legal node counts, mate, special moves, AI")
	quit()
