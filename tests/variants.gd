extends SceneTree
const Room=preload("res://room.gd")
const C=preload("res://combo.gd")
func _initialize():
	run.call_deferred()
func run():
	seed(920)
	assert(C.classify([52,52,53,53],1,2)[0]=="王炸")
	assert(C.classify([1,2,3,4,13],1,2)[0]=="同花顺")
	assert(C.classify([1,14,27,13],1,2)[0]=="炸弹")
	assert(C.classify([12,0,1,2,3],1,7)[1]==5)
	var r=Room.new()
	root.add_child(r)
	r.save_prefix="user://test-variants-"
	for id in [1,2,3,4,5,6,7,8,9]:
		r.create("","","SOLO","test",1000,10,30,9,id)
		for k in r.g.cap-1:r.command("addbot")
		r.command("start")
		assert(r.resume_game(id))
		var g=r.g
		for h in 12:
			if h:
				for p in g.seats:p.ready=true
				assert(g.start())
			var actions=0
			while g.phase!=5:
				var i=g.turn
				var m=g.auto_move(h%4)
				assert(g.act(i,m[0],m[1]),str([id,h,i,m,g.seats[i],g.board]))
				actions+=1
				assert(actions<700)
		print("PASS variant ",id," 12 games")
		DirAccess.remove_absolute(r.path_for(id))
	r.close_room()
	quit()
