extends RefCounted
# Virtual-chip house tables. Wagers stay separate; players never split a pool.
const LABELS={"fold":["弃牌","Fold"],"check":["过牌","Check"],"one":["追加 ×1","Bet ×1"],"two":["追加 ×2","Bet ×2"],"three":["追加 ×3","Bet ×3"],"four":["追加 ×4","Bet ×4"]}
const BET={"fold":0,"check":0,"one":1,"two":2,"three":3,"four":4}

static func begin(g,ids):
	g.small=-1
	g.big=-1
	g.target=0
	g.house_cards=[g.deck.pop_back(),g.deck.pop_back()]
	for i in ids:
		var p=g.seats[i]
		p.ante=g.stakes
		p.committed=false
		g.put(i,p.ante*(2 if g.style==g.CHOICE else 1))
	g.note("第 %d 手 · 对庄底注 %d"%[g.hand,g.stakes],"Hand %d · House ante %d"%[g.hand,g.stakes])
	if g.style==g.FLOP:deal(g,3)
	g.actions_left=ids.duplicate()
	g.turn=ids[0]

static func deal(g,n):
	g.phase+=1
	g.deck.pop_back()
	for k in n:g.board.append(g.deck.pop_back())

static func options(g,i):
	if g.style==g.FLOP or (g.style==g.STREETS and g.phase==1):return ["fold","two"]
	if g.style==g.STREETS:return ["check","one"]
	if g.phase==1:return ["check","three","four"]
	if g.phase==2:return ["check","two"]
	return ["fold","one"]

static func act(g,i,op):
	if op not in options(g,i):return false
	var p=g.seats[i]
	var amount=p.ante*BET[op]
	if amount>p.chips:return false
	if op=="fold":p.active=false
	if amount:
		g.put(i,amount)
		if g.style==g.CHOICE:p.committed=true
	p.status=LABELS[op][0]
	g.note_player(p,p.status,LABELS[op][1])
	g.actions_left.pop_front()
	while not g.actions_left:
		if g.phase==4:
			settle(g)
			return true
		deal(g,3 if g.phase==1 else 1)
		if g.style==g.STREETS and g.phase<4:g.actions_left=g.live()
		if g.style==g.CHOICE and g.phase!=3:
			g.actions_left=g.live().filter(func(j):return not g.seats[j].committed)
	g.turn=g.actions_left[0]
	return true

static func profit(g,p,score,house):
	if not p.active:return -p.total
	if score==house:return 0
	var a=p.ante
	var kind=int(score/759375)
	var dealer_kind=int(house/759375)
	if g.style==g.FLOP:
		var qualifies=dealer_kind>1 or (dealer_kind==1 and int(house/50625)%15>=4)
		var rate=[1,1,1,1,1,2,3,10,20][kind]
		if kind==8 and int(score/50625)%15==14:rate=100
		if not qualifies:return rate*a
		return (rate+2)*a if score>house else -p.total
	if g.style==g.STREETS:
		return p.total-(a if kind<4 else 0) if score>house else -p.total
	# One decision: ante pushes against dealer high card, blind pays straight+.
	var play=p.total-2*a
	var ante=a if dealer_kind else 0
	var rate=[0,0,0,0,1,1.5,3,10,50][kind]
	if kind==8 and int(score/50625)%15==14:rate=500
	return play+ante+int(a*rate) if score>house else -play-ante-a

static func settle(g):
	var house=g.rank7(g.board+g.house_cards)
	g.phase=5
	g.turn=-1
	g.result="庄家 · "+house[2]
	g.note(g.result,"Dealer · "+str(int(house[0]/759375)))
	for i in g.seats.size():
		var p=g.seats[i]
		if p.cards.is_empty():continue
		var score=g.rank7(g.board+p.cards)
		p.kind=score[2] if p.active else "弃牌"
		var delta=profit(g,p,score[0],house[0])
		p.chips+=p.total+delta
		p.total=0
		p.bet=0
		if delta>0:
			p.won+=1
			g.winners.append(i)
		g.note_player(p,"对庄 %+d"%delta,"Against house %+d"%delta)
