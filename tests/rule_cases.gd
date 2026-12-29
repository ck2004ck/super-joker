extends SceneTree
const C=preload("res://combo.gd")
const H=preload("res://holdem.gd")
const T=preload("res://tractor.gd")
const M=preload("res://mahjong.gd")
const S=preload("res://thirteen.gd")
const B=preload("res://casino.gd")

func _init():
	var straight=[1,2,3,4,5,26]
	assert(C.hint(straight,1,8,["炸弹",10,5,10])==31)
	var plane=[2,15,28,3,16,29,4,5,6]
	for id in [2,5]:
		var prev=["飞机带单",4,8,0]
		var mask=C.hint(plane,id,2,prev)
		assert(mask and C.classify(C.pick(plane,mask),id,2,prev)[0]=="飞机带单")
	assert(C.classify([52,52,53],3,2)[0]=="三王")
	assert(C.beats(C.classify([52,52,53,53],3,2),C.classify([52,52,53],3,2)))
	var tractor=T.new()
	tractor.trump=0
	tractor.first=[14,14,15,15]
	assert(not tractor.legal([16,16,17,17,18,19],[16,16,18,19]))
	assert(tractor.legal([16,16,17,17,18,19],[16,16,17,17]))
	assert(S.evaluate([[12,25,38],[0,14,29,45,8],[1,2,3,4,5]]).is_empty())
	assert(M.score([1,1],-1,[[1,3],[2,3],[3,3],[4,3]],3).is_empty())
	assert(M.score([1,1],-1,[[0,0],[0,0],[0,0],[4,3]],4).is_empty())
	assert(M.winning([1,1,2,3,4],-1,true) and not M.winning([0,0,2,3,4],-1,true))
	var b=B.new()
	for j in 3:
		b.sit(str(j),str(j))
		b.seats[j].ready=true
	assert(b.start())
	assert(b.act(b.turn,"fold"))
	while b.turn>=0:assert(b.act(b.turn,"call"))
	assert(b.rounds==21 and b.laps==10)
	assert(B.total21([12,25,8])==12)
	b.variant=8
	for j in 500:
		for p in b.seats:p.ready=true
		assert(b.start())
		if b.board.size()==2 and B.total21(b.board)==21:
			assert(b.phase==5 and b.turn==-1)
			break
		assert(j<499)
	var g=H.new()
	g.style=H.FLOP
	var p={"ante":10,"total":30,"active":true}
	assert(H.House.profit(g,p,100,200)==10)
	assert(H.House.profit(g,p,100,H.five([2,15,4,6,8]))==-30)
	g.style=H.CHOICE
	assert(H.House.profit(g,p,H.five([8,9,10,11,12]),200)==5010)
	g.style=H.STREETS
	assert(H.House.profit(g,p,300,200)==20)
	print("PASS shedding hints, tractor, Chinese poker, mahjong, 10 laps, blackjack natural, house payouts")
	quit()
