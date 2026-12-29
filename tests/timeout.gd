extends SceneTree
const Room=preload("res://room.gd")
func _initialize():
	run.call_deferred()
func run():
	var r=Room.new()
	r.lan_port=0
	root.add_child(r)
	r.create("","","LAN","test",1000,10,30,4,1)
	for j in 3:r.command("addbot")
	r.command("start")
	var deadline=r.until
	r.apply(1,"speed",4)
	assert(r.speed==1)
	r.command("speed",4)
	assert(r.until==deadline and r.speed==4)
	r.until=0
	r._process(0.01)
	assert(r.g.seats[0].missed==1 and not r.auto and r.g.turn!=0)
	for k in 12:
		if r.g.turn==0:break
		r.play_bot()
	assert(r.g.turn==0)
	r.command_timeout()
	assert(r.auto and r.g.turn!=0)
	r.command("manage",0)
	assert(not r.auto and r.g.seats[0].missed==0)
	r.close_room()
	for id in [0,1,2,3,4,5,6,7,8,9]:
		r.create("","","LAN","test",1000,10,30,2 if id==0 else 4,id)
		for j in r.g.cap-1:r.command("addbot")
		r.command("start")
		for k in 600:
			if r.g.turn<0:break
			if r.g.seats[r.g.turn].bot:r.play_bot()
			else:r.command_timeout()
		assert(r.g.phase==5,str(id))
		if id==0:assert(r.g.seats[0].chips==995)
		print("PASS idle player variant ",id)
		r.close_room()
	r.save_prefix="user://idle-test-"
	r.create("","","SOLO","test",1000,10,30,4,1)
	for k in 3:r.command("addbot")
	r.command("start")
	r.until=0
	r._process(0.01)
	assert(r.g.turn==0 and r.g.seats[0].missed==0)
	DirAccess.remove_absolute(r.path_for(1))
	r.close_room()
	quit()
