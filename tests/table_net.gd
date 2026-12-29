extends SceneTree
const R=preload("res://room.gd")
func _initialize():
	run.call_deferred()
func run():
	var h=R.new()
	var t=load("res://table.tscn").instantiate()
	root.add_child(h)
	root.add_child(t)
	var c=t.net
	for id in range(1,10):
		h.lan_port=0
		h.create("","","LAN","test",1000,10,30,22,0)
		c.lan_port=h.server.get_local_port()
		c.join("","","LAN","127.0.0.1")
		for j in 240:
			await process_frame
			if c.active:break
		assert(c.active,str([h.host,c.joining,t.msg]))
		for k in h.Catalog.MAX[id]-2:h.command("addbot")
		h.command("change",id)
		await create_timer(0.15).timeout
		assert(c.game_id==id)
		c.command("ready")
		await create_timer(0.13).timeout
		h.command("start")
		await create_timer(0.13).timeout
		assert(c.snap.phase!=0)
		for j in c.snap.seats.size():
			if j!=c.snap.me and c.snap.phase!=5:assert(c.snap.seats[j].cards.is_empty())
		for k in 600:
			if h.g.phase==5:break
			var rev=h.rev
			if h.g.turn==1:
				var move=h.g.auto_move(1)
				c.command(move[0],move[1])
			else:h.play_bot()
			for q in 60:
				await process_frame
				if c.rev>rev:break
			assert(c.rev>rev,str([id,h.g.turn,k]))
		assert(h.g.phase==5 and h.snap.result==c.snap.result)
		print("PASS TCP game ",id)
		t.leave()
		h.close_room()
	quit()
