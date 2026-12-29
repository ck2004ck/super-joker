extends SceneTree
const Room=preload("res://room.gd")
func _initialize():
	run.call_deferred()
func run():
	var table=[]
	for i in 9:
		var r=Room.new()
		root.add_child(r)
		table.append(r)
		if i==0:r.create("","","LAN","好友局",1000,10,30,9)
		else:r.join("","","LAN","127.0.0.1")
	var host=table[0]
	await create_timer(0.65).timeout
	assert(host.g.seats.size()==9)
	for j in 9:assert(host.g.seats[j].name=="小丑%d号"%(j+1))
	for r in table.slice(1):r.command("ready")
	await create_timer(0.4).timeout
	assert(host.g.seats.all(func(p):return p.ready))
	host.command("start")
	await create_timer(0.3).timeout
	for r in table:
		assert(r.snap.seats.filter(func(s):return s.cards.size()>0).size()==1)
	for k in 9:
		var actor=table.filter(func(r):return r.snap.turn==r.snap.me)[0]
		actor.command("raise" if k==0 else "call",1000)
		await create_timer(0.1).timeout
	for r in table:
		assert(r.snap.phase==5 and r.snap.result==host.snap.result)
		assert(r.snap.seats.reduce(func(t,p):return t+p.chips,0)==9000)
	print("PASS 9 local TCP players, all-in, private hands, identical results")
	for r in table:r.close_room()
	quit()
