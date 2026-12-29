extends SceneTree
const R=preload("res://room.gd")
func _initialize():
	run.call_deferred()
func wait_for(check):
	for k in 550:
		if check.call():return true
		await create_timer(0.01).timeout
	return false
func run():
	var table=[]
	for i in 22:
		var r=R.new()
		root.add_child(r)
		table.append(r)
		if i==0:r.create("","","LAN","Test",1000,10,30,22)
		else:r.join("","","LAN","127.0.0.1")
	var h=table[0]
	assert(await wait_for(func():return table.all(func(x):return x.active and x.snap.seats.size()==22)))
	for r in table.slice(1):r.command("ready")
	assert(await wait_for(func():return h.g.seats.all(func(s):return s.ready)))
	h.command("start")
	assert(await wait_for(func():return table.all(func(x):return x.snap.phase==1)))
	for r in table:assert(r.snap.seats.filter(func(s):return s.cards.size()>0).size()==1)
	var guest=table.filter(func(x):return x.snap.me==h.g.turn)[0]
	var original=guest.snap.seats[int(guest.snap.me)].cards
	guest.peers[0].tcp.disconnect_from_host()
	assert(await wait_for(func():return not guest.active))
	assert(await wait_for(func():return guest.active))
	assert(guest.snap.me==h.g.turn and guest.snap.seats[h.g.turn].cards==original)
	for k in 22:
		var actor=table.filter(func(x):return x.snap.me==h.g.turn)[0]
		var rev=h.rev
		actor.command("raise" if k==0 else "call",1000)
		assert(await wait_for(func():return table.all(func(x):return x.rev>rev)))
	assert(h.g.phase==5 and h.g.deck.is_empty())
	for r in table:
		assert(r.snap.result==h.snap.result)
		assert(r.snap.seats.reduce(func(s,p):return s+p.chips,0)==22000)
	for r in table:
		r.close_room()
	print("PASS 22 TCP, reconnect, all-in, privacy and chip conservation")
	var c=table[1]
	for id in [9,10,11]:
		h.region=2 if id==9 else 0
		h.create("","","LAN","Test",1000,10,30,4,id,{"undo":true,"clock":1})
		c.join("","","LAN","127.0.0.1")
		assert(await wait_for(func():return c.active))
		c.command("ready")
		assert(await wait_for(func():return h.g.seats[1].ready))
		if id==9:
			h.command("addbot")
			h.command("addbot")
		h.command("start")
		assert(await wait_for(func():return c.snap.phase>0))
		if id==9:
			assert(c.snap.region==2 and c.snap.phase==4)
			while h.g.phase!=5:
				var m=h.g.auto_move(1)
				var rev=h.rev
				if h.g.turn==1:c.command(m[0],m[1])
				else:h.apply(h.g.turn,m[0],m[1])
				assert(await wait_for(func():return c.rev>rev))
			assert(c.snap.result==h.snap.result)
		else:
			var initial=h.g.board.duplicate()
			h.command("move",h.g.legal_moves[0])
			assert(await wait_for(func():return c.snap.turn==1))
			c.command("move",int(c.snap.moves[0]))
			assert(await wait_for(func():return c.snap.turn==0))
			assert(c.snap.board==h.g.board,str([c.snap.board,h.g.board]))
			c.command("undo")
			assert(await wait_for(func():return h.snap.offer=="undo"))
			h.command("accept")
			assert(await wait_for(func():return c.snap.turn==1))
			c.command("draw")
			assert(await wait_for(func():return h.snap.offer=="draw"))
			h.command("accept")
			assert(await wait_for(func():return c.snap.phase==5))
			assert(h.snap.result==c.snap.result and c.snap.board!=initial)
		print("PASS TCP rules, moves and result ",id)
		c.close_room()
		h.close_room()
	quit()
