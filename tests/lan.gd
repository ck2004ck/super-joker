extends SceneTree
const R=preload("res://room.gd")
func _initialize():
	run.call_deferred()
func wait_for(check):
	for k in 250:
		if check.call():return true
		await create_timer(0.01).timeout
	return false
func run():
	var h=R.new()
	var c=R.new()
	root.add_child(h)
	root.add_child(c)
	h.lan_port=0
	h.create("飞行员","123","LAN","TEST",1000,10,30,9)
	c.lan_port=h.server.get_local_port()
	c.join("","123","LAN","127.0.0.1")
	assert(await wait_for(func():return c.active))
	c.command("ready")
	assert(await wait_for(func():return h.g.seats[1].ready))
	h.command("start")
	assert(await wait_for(func():return c.snap.phase==1))
	assert(c.snap.seats[0].cards.is_empty())
	var mine=c.snap.seats[1].cards
	c.close_room()
	assert(await wait_for(func():return not h.g.seats[1].online))
	c.join("","123","LAN","127.0.0.1",true)
	assert(await wait_for(func():return c.active))
	assert(c.snap.seats[1].name=="小丑1号" and c.snap.seats[1].cards==mine and h.g.seats.size()==2)
	while c.snap.phase!=5:
		var r=c.rev
		if c.snap.turn==1:c.command("call")
		else:h.command("call")
		assert(await wait_for(func():return c.rev>r))
	assert(c.snap.board.size()==5 and c.snap.seats[0].cards.size()==2)
	print("PASS TCP connect, ready, deal, disconnect, resume, showdown")
	c.close_room()
	h.close_room()
	quit()
