extends SceneTree
# Fill each game with TCP clients, keeping the first two seats as we switch
# games. No discovery broadcasts or connections to the user's live room.
const Room=preload("res://room.gd")
const Catalog=preload("res://catalog.gd")
class LocalDiscovery extends "res://discovery.gd":
	func start(_is_host):pass
func _initialize():
	run.call_deferred()
func wait_for(fn):
	var deadline=Time.get_ticks_msec()+5000
	while Time.get_ticks_msec()<deadline:
		if fn.call():return true
		await process_frame
	quit(1)
	return false
func run():
	seed(312)
	var rooms=[]
	for i in 22:
		var r=Room.new()
		r.discovery=LocalDiscovery.new()
		r.lan_port=0
		root.add_child(r)
		rooms.append(r)
	var h=rooms[0]
	var c=rooms[1]
	h.create("","","LAN","Test",1000,10,30,22)
	for r in rooms.slice(1):r.lan_port=h.server.get_local_port()
	c.join("","","LAN","127.0.0.1")
	assert(await wait_for(func():return c.active))
	for id in Catalog.OPEN:
		if h.game_id!=0:h.command("change",0)
		var group=rooms.slice(0,Catalog.MAX[id])
		for r in group.slice(2):r.join("","","LAN","127.0.0.1")
		assert(await wait_for(func():return group.all(func(r):return r.active and r.snap.seats.size()==group.size())))
		h.command("change",id)
		assert(await wait_for(func():return group.all(func(r):return r.game_id==id and r.rev==h.rev)))
		for r in group.slice(1):r.command("ready")
		assert(await wait_for(func():return h.g.seats.all(func(s):return s.ready)))
		h.command("start")
		assert(await wait_for(func():return group.all(func(r):return r.snap.phase!=0)))
		var before=c.snap.seats[1].cards.duplicate()
		var board=c.snap.board.duplicate()
		var turn=c.snap.turn
		c.peers[0].tcp.disconnect_from_host()
		assert(await wait_for(func():return not c.active and not h.g.seats[1].online))
		assert(await wait_for(func():return c.active and h.g.seats[1].online))
		assert(c.snap.turn==turn and c.snap.me==1 and c.snap.board==board and c.snap.seats[1].cards==before)
		var actions=0
		while h.g.phase!=5:
			var turn_now=h.g.turn
			var actor=group.filter(func(r):return r.snap.me==turn_now)[0]
			var rev=h.rev
			var m=["resign",0]
			if id==0:m=["raise" if actions==0 else "call",1000]
			elif id<10:m=h.g.auto_move(1)
			actor.command(m[0],m[1])
			assert(await wait_for(func():return group.all(func(r):return r.rev>rev)),str([id,turn_now,m]))
			actions+=1
			assert(actions<800)
		assert(group.all(func(r):return r.snap.result==h.snap.result))
		if id==0:assert(h.g.seats.reduce(func(sum,p):return sum+p.chips,0)==22000)
		if id==0:
			while h.g.champion<0:
				h.command("start")
				while h.g.turn>=0:
					var i=h.g.turn
					var p=h.g.seats[i]
					h.apply(i,"raise" if h.g.can_raise(i) and p.bet+p.chips>h.g.target else "call",p.bet+p.chips)
			assert(await wait_for(func():return group.all(func(r):return r.snap.champion==h.g.champion)))
			h.command("lobby")
			assert(await wait_for(func():return c.snap.phase==0))
		print("PASS switch, full, reconnect, finish: ",Catalog.CN[id]," x ",group.size()," actions=",actions)
		if h.g.phase==5:h.command("lobby")
		for r in group.slice(2):r.close_room()
		assert(await wait_for(func():return h.keys.size()==1))
		h.command("clear")
		assert(await wait_for(func():return c.snap.phase==0 and c.snap.seats.size()==2))
	h.close_room()
	c.close_room()
	quit()
