extends SceneTree
const M=preload("res://mahjong.gd")
const R=preload("res://mahjong_rules.gd")

func _init():
	seed(106)
	var small=[0,1,2,12,13,14,20,21,22,6,6]
	var exposed=[[27,3]]
	assert(not M.score(small,-1,exposed,R.NANJING,false,3))
	assert(M.score(small,-1,exposed,R.NANJING,false,4)[1]==30)
	assert(M.score(small+[27,27,27],-1,[],R.NANJING)[1]==100)
	assert(M.score(small,-1,[[27,4,true]],R.NANJING)[1]==108)
	assert(M.score(small,-1,[[27,4,false]],R.NANJING,false,4)[1]==32)
	assert(not M.score(small,-1,[[31,3]],R.NANJING,false,5))
	assert(M.score([1,1,3,3,9,9,11,11,17,17,23,23,24,24],-1,[],R.NANJING)[1]==160)
	assert(M.score(small,-1,exposed,R.HANGZHOU,true))
	assert(not M.score(small,-1,exposed,R.HANGZHOU,false))
	assert(M.score(small.slice(0,10)+[33],-1,exposed,R.HANGZHOU,true,0,6)[1]==2)
	assert(M.score([31,31,31,31]+small.slice(0,10),-1,[],R.RED,true)[1]==8)
	assert(M.score([31,1,2,12,13,14,20,21,22,6,6],-1,[[9,3]],R.RED,true))
	assert(not M.score(small,-1,[[9,3]],R.RED,false))
	assert(M.score(small,-1,[[9,3]],R.HARBIN))
	assert(not M.score(small+[9,9,9],-1,[],R.HARBIN))
	assert(not M.score(small,-1,[[9,0]],R.HARBIN))
	assert(M.score(small,-1,[[9,0]],R.CHICKEN)[1]==2)
	assert(M.score(small,-1,[[9,3]],R.CHICKEN)[1]==1)
	assert(not M.score(small,-1,[[9,3]],R.MCR,false,8))
	assert(M.score([0,8,9,17,18,26,27,28,29,30,31,32,33,33],-1,[],R.MCR)[1]==88)
	assert(M.score([0,1,2,3,4,5,6,7,8,15,15],-1,[[19,3]],R.MCR,false,1)[1]==17)
	var g=M.new()
	g.region=R.MCR
	g.source=2
	assert(g.payment(["",8],false,1)==8 and g.payment(["",8],false,2)==16)
	g.region=R.CHONGQING
	assert(g.payment(["",4],true,2)==5)
	g.region=R.NANJING
	g.deck=[33,41,31,19,32]
	assert(g.take(1)==19 and g.flowers[1]==[32,33,41,31])
	assert("杠后开花" in M.score(small,-1,exposed,R.NANJING,true,3,6,0,0,true)[0])
	for j in 4:
		g.sit(str(j),str(j))
		g.seats[j].ready=true
	assert(g.start())
	g.turn=0
	g.seats[0].cards=[6]
	for j in [1,2]:
		g.seats[j].cards=small.slice(0,10)
		g.melds[j]=[[26-j,3]]
		g.flowers[j]=[34,35,36,37]
	g.seats[3].cards=[]
	assert(g.act(0,"discard",6) and g.act(1,"hu") and g.act(2,"hu"))
	assert(g.phase==5 and g.winners==[1,2] and g.seats[0].chips==940)
	print("PASS regional hands, wilds, thresholds, payments and replacement chain")
	for id in R.ORDER:
		var game=M.new()
		game.region=id
		for i in 4:game.sit(str(i),str(i))
		var total=0
		for k in 16:
			for p in game.seats:p.ready=true
			assert(game.start())
			var wall=R.wall(id)
			assert(wall.size()==[108,108,108,136,108,144,108,136,112,136,144,112][id])
			var turns=0
			while game.phase!=5:
				var move=game.auto_move(1)
				assert(game.act(game.turn,move[0],move[1]))
				turns+=1
				assert(turns<420)
			total+=game.order_hu.size()
			assert(game.seats.reduce(func(sum,p):return sum+p.chips,0)==4000)
			var used=game.deck+game.discards+game.board
			for i in 4:
				used+=game.seats[i].cards+game.flowers[i]
				for m in game.melds[i]:
					for j in (m[1] if m[1] else 3):used.append(m[0] if m[1] else m[0]+j)
			wall.sort()
			used.sort()
			assert(used==wall,str([id,k,used.size(),wall.size()]))
		print("PASS ",R.EN[id]," · 16 rounds · ",total," wins")
	quit()
