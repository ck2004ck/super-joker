extends "res://poker.gd"
var variant=4
var rounds=0
var orbit=[]
var laps=0
var hands=[]
var bets=[]
var slot=0

static func total21(cards):
	var sum=0
	var aces=0
	for c in cards:
		var rank=int(c)%13+2
		if rank==14:aces+=1
		sum+=1 if rank==14 else mini(10,rank)
	return sum+10 if aces and sum<=11 else sum

static func score3(cards):
	var ranks=cards.map(func(c):return int(c)%13+2)
	ranks.sort()
	var flush=cards.all(func(c):return int(c/13)==int(cards[0]/13))
	var pair=ranks[0]==ranks[1] or ranks[1]==ranks[2]
	var run=(ranks[2]-ranks[0]==2 and not pair) or ranks==[2,3,14]
	if ranks==[2,3,14]:ranks=[1,2,3]
	var base=ranks[2]*225+ranks[1]*15+ranks[0]
	if ranks[0]==ranks[2]:return 50000+base
	if run and flush:return 40000+base
	if flush:return 30000+base
	if run:return 20000+base
	if pair:return 10000+ranks[1]*225+(ranks[2] if ranks[0]==ranks[1] else ranks[0])
	return base

func start():
	if seats.size()>(11 if variant==8 else 17):return false
	if seats.size()<(1 if variant==8 else 2) or seats.any(func(p):return not p.online or not p.ready):return false
	hand+=1
	phase=1
	rounds=0
	laps=0
	orbit=range(seats.size())
	deck=range(52)
	if variant==8:deck+=range(52)
	deck.shuffle()
	board=[]
	best=[]
	winners=[]
	result=""
	target=stakes
	hands=[]
	bets=[]
	slot=0
	dealer=(dealer+1)%seats.size()
	if variant==8:board=[deck.pop_back(),deck.pop_back()]
	for p in seats:
		p.ready=false
		p.total=0
		p.bet=0
		p.active=true
		p.seen=false
		p.kind=""
		p.status="闷牌" if variant==4 else "等待"
		p.cards=[deck.pop_back(),deck.pop_back()]
		if variant==4:p.cards.append(deck.pop_back())
		p.chips=maxi(p.chips,stakes)
		put(seats.find(p),stakes)
		hands.append([p.cards])
		bets.append([stakes])
	turn=(dealer+1)%seats.size()
	note("第 %d 局"%hand,"Round %d"%hand)
	if variant==8:
		# Dealer checks for a natural before players can double or split.
		turn=seats.size() if total21(board)==21 else 0
		advance21()
	return true

func advance21():
	while turn<seats.size():
		if slot<hands[turn].size():
			seats[turn].cards=hands[turn][slot]
			if total21(seats[turn].cards)<21:return
			slot+=1
		else:
			turn+=1
			slot=0
	while total21(board)<17:board.append(deck.pop_back())
	var d=total21(board)
	for i in seats.size():
		var p=seats[i]
		var net=0
		for j in hands[i].size():
			var a=hands[i][j]
			var n=total21(a)
			var natural=n==21 and a.size()==2 and hands[i].size()==1
			var rate=0.0
			if d==21 and board.size()==2:rate=1 if natural else 0
			elif natural:rate=2.5
			elif n<=21:rate=2 if n>d or d>21 else (1 if n==d else 0)
			net+=int(bets[i][j]*(rate-1))
		p.chips+=p.total+net
		p.total=0
		p.bet=0
		p.status="%+d"%net
		note_player(p,"结算 "+p.status,"Net "+p.status)
		if net>0:winners.append(i)
	result="庄家 %d 点"%d
	turn=-1
	phase=5

func act21(i,op):
	var p=seats[i]
	match op:
		"hit":p.cards.append(deck.pop_back())
		"stand":slot+=1
		"double":
			if p.cards.size()!=2 or p.chips<stakes:return false
			put(i,stakes)
			bets[i][slot]+=stakes
			p.cards.append(deck.pop_back())
			slot+=1
		"split":
			if p.cards.size()!=2 or p.chips<stakes or hands[i].size()>1 or p.cards[0]%13!=p.cards[1]%13:return false
			put(i,stakes)
			hands[i].append([p.cards.pop_back(),deck.pop_back()])
			bets[i].append(stakes)
			p.cards.append(deck.pop_back())
		_:return false
	note_player(p,{"hit":"要牌","stand":"停牌","split":"分牌","double":"加倍"}[op],op.capitalize())
	advance21()
	return true

func act(i,op,n=0):
	if i<0 or i!=turn:return false
	if variant==8:return act21(i,op)
	var p=seats[i]
	var cost=target*(2 if p.seen else 1)
	match op:
		"peek":
			if p.seen:return false
			p.seen=true
			p.status="已看"
			return true
		"fold":p.active=false
		"call":
			if cost>p.chips:return false
			put(i,cost)
		"up":
			if cost*2>p.chips or target>=stakes*8:return false
			target*=2
			put(i,cost*2)
		"duel":
			if n==i or n not in live() or cost*2>p.chips:return false
			put(i,cost*2)
			var loser=n if score3(p.cards)>score3(seats[n].cards) else i
			seats[loser].active=false
			note_player(seats[loser],"比牌出局","Lost duel")
		_:return false
	for s in seats:
		if not s.active:s.status="出局"
	note_player(p,{"fold":"弃牌","call":"跟注","up":"加注","duel":"比牌"}[op],{"fold":"Fold","call":"Call","up":"Raise","duel":"Duel"}[op])
	turn=nxt(i,live())
	rounds+=1
	orbit.erase(i)
	orbit=orbit.filter(func(j):return seats[j].active)
	if orbit.is_empty():
		laps+=1
		orbit=live()
	if live().size()==1 or laps>=10 or seats[turn].chips<target*(2 if seats[turn].seen else 1):
		var top=live().map(func(j):return score3(seats[j].cards)).max()
		winners=live().filter(func(j):return score3(seats[j].cards)==top)
		var pot=seats.reduce(func(sum,s):return sum+s.total,0)
		for j in winners:seats[j].chips+=int(pot/winners.size())
		seats[winners[0]].chips+=pot%winners.size()
		for s in seats:
			s.total=0
			s.bet=0
			s.status=["高牌","对子","顺子","同花","同花顺","豹子"][int(score3(s.cards)/10000)] if s.active else "出局"
		result=" / ".join(winners.map(func(j):return seats[j].name))+" +"+str(pot)
		note(result)
		turn=-1
		phase=5
	return true

func auto_move(skill):
	var p=seats[turn]
	if variant==8:
		var n=total21(p.cards)
		if skill>1 and n==11 and p.cards.size()==2 and p.chips>=stakes:return ["double",0]
		return ["hit" if n<[14,16,17,17][skill] else "stand",0]
	if not p.seen:return ["peek",0]
	if p.chips<target*2:return ["fold",0]
	if skill>0 and score3(p.cards)<10000 and randf()<0.32:return ["fold",0]
	if p.chips>=target*4 and randf()<0.5:return ["duel",nxt(turn,live())]
	return ["call",0]

func view(i):
	var v=super.view(i)
	v.rounds=rounds
	v.slot=slot
	if variant==8:
		if phase==1:v.board=[board[0],-1]
		v.hands=hands[i].duplicate(true) if i<hands.size() else []
	elif phase==1 and not seats[i].seen:v.seats[i].cards=[]
	return v
