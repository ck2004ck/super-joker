extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var t=load("res://table.tscn").instantiate()
	root.add_child(t)
	t.net.set_process(false)
	t.net.save_prefix="user://cannon-%s-"%Time.get_ticks_usec()
	t.choose_game(10)
	var ui=t.chess_ui
	ui.settings.shared=true
	t.start_solo(false)
	var g=t.net.g
	var checked=0
	for side in [1,-1]:
		for src in 90:
			for step in [-9,-1,1,9]:
				var ray=[]
				var k=src+step
				while k>=0 and k<90 and (absi(step)==9 or k/9==src/9):
					ray.append(k)
					k+=step
				# All possible occupied/empty patterns in each of four directions.
				for mask in (1<<ray.size()):
					g.board.fill(0)
					g.board[src]=7*side
					for j in ray.size():
						if mask&(1<<j):g.board[ray[j]]=side if j%2 else -side
					var targets=g.targets(src)
					var screens=0
					for dst in ray:
						var expected=screens==(1 if g.board[dst] else 0)
						assert((dst in targets)==expected,str([src,dst,mask,targets]))
						if g.board[dst]:screens+=1
						checked+=1
	print("PASS cannon ray occupancy: ",checked)
	for flip in [true,false]:
		for drag in [true,false]:
			for dst in [63,65,67,69,55,46,37,28,73,10,19,1]:
				for p in g.seats:p.ready=true
				assert(g.start())
				ui.flip=flip
				# Red cannon on 64: black cannon on 19 screens the horse on 1.
				t.net.publish()
				var v=t.current
				var a=ui.center(v,64)
				var b=ui.center(v,dst)
				ui.tap(t,v,a,true)
				if not drag:
					ui.tap(t,v,a,false)
					ui.tap(t,v,b,true)
				ui.tap(t,t.current,b,false)
				var valid=dst not in [10,19]
				assert((g.board[dst]==7)==valid,str([flip,drag,dst,g.board]))
				assert((g.board[64]==0)==valid)
	g.board.fill(0)
	g.board[4]=-1
	g.board[85]=1
	g.board[40]=7
	assert(4140 not in g.moves_for(1) and 4940 in g.moves_for(1))
	g.board[40]=0
	g.board[39]=7
	g.board[49]=-7
	assert(4039 in g.moves_for(1))
	g.board[39]=0
	g.board[57]=7
	assert(5857 not in g.moves_for(1))
	assert(t.net.discard_progress())
	t.leave()
	print("PASS cannon tap/drag, flipped, screen, capture, facing kings")
	quit()
