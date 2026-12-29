extends SceneTree
const R=preload("res://room.gd")
func _initialize():
	go.call_deferred()
func go():
	var t=R.new()
	root.add_child(t)
	t.lan_port=0
	t.create("","","LAN","test",1000,10,30,9,0,{"freezeout":false})
	for j in 8:t.command("addbot")
	assert(t.g.seats.size()==9 and t.g.seats[8].name=="小丑9号")
	for k in 12:
		if t.g.seats[0].chips==0:t.command("rebuy")
		t.command("rebuy_bots")
		t.command("start")
		assert(t.g.phase==1)
		var chips=t.g.seats.reduce(func(s,p):return s+p.chips+p.total,0)
		var count=0
		while t.g.phase!=5:
			var old=t.g.turn
			if old==0:t.command("call")
			else:
				t.bot_at=0
				t._process(0.01)
			count+=1
			assert(count<160)
		assert(t.g.seats.reduce(func(s,p):return s+p.chips,0)==chips)
	for i in 7:t.command("removebot")
	assert(t.g.seats.size()==2)
	var c=R.new()
	c.lan_port=t.server.get_local_port()
	root.add_child(c)
	c.join("","","LAN","127.0.0.1")
	await create_timer(0.3).timeout
	assert(c.snap.seats.size()==3 and c.snap.seats[2].name=="小丑3号")
	c.command("removebot")
	await create_timer(0.15).timeout
	assert(t.g.seats.size()==3)
	c.command("ready")
	await create_timer(0.2).timeout
	if t.g.seats[0].chips==0:t.command("rebuy")
	t.command("rebuy_bots")
	t.command("start")
	await create_timer(0.2).timeout
	assert(c.snap.seats[1].bot and c.snap.seats[1].cards.is_empty())
	print("PASS 12 full games vs 8 bots + guest join and permissions")
	c.close_room()
	t.close_room()
	quit()
