extends RefCounted
const Rules=preload("res://poker.gd")

static func decide(v,skill=1):
	var me=v.seats[v.me]
	var rivals=v.seats.filter(func(p):return p.active).size()-1
	var short_deck=v.get("style",0)==4
	var pool=range(52).filter(func(c):return (not short_deck or c%13>=4) and c not in me.cards and c not in v.board)
	var equity=0.0
	var trials=[6,28,52,88][skill]
	if skill==0 and randf()<0.45 and v.get("style",0)!=5:return ["call",0]
	for k in trials:
		pool.shuffle()
		var table=v.board+pool.slice(0,5-v.board.size())
		var score=Rules.rank7(table+me.cards,short_deck)[0]
		var tied=1
		for j in rivals:
			var offset=5-v.board.size()+j*2
			var other=Rules.rank7(table+pool.slice(offset,offset+2),short_deck)[0]
			if other>score:
				tied=0
				break
			if other==score:tied+=1
		if tied:equity+=1.0/tied
	equity/=trials
	var cost=mini(me.chips,v.target-me.bet)
	var price=float(cost)/maxi(1,v.pot+cost)
	var high=v.get("ceiling",me.chips+me.bet)
	if v.get("style",0)==5 and v.raise and high>v.target:return ["raise",high] if equity>=0.8/(rivals+1) else ["fold",0]
	var aggressive=equity>maxf(0.35,1.28/(rivals+1)) or randf()<0.04
	if aggressive and v.raise and high>v.target and randf()<0.52:
		var size=clampi(v.target+int(v.pot*randf_range(0.35,0.75)),v.min,maxi(v.min,high))
		return ["raise",mini(high,size)]
	if cost>0 and equity+randf_range(-0.04,0.09)<price and randf()>0.08:
		return ["fold",0]
	return ["call",0]
