extends RefCounted
const OFF=0
const COVER=1
const EV=2
const TWO=3

# Deliberately no game/deck argument: unknown burns and folded hands stay unknown.
# Count ranks once per runout instead of sorting all 21 five-card subsets.
static func straight(bits,short_deck):
	if bits&(1<<14):bits|=1<<(5 if short_deck else 1)
	var runs=bits&(bits<<1)&(bits<<2)&(bits<<3)&(bits<<4)
	for high in range(14,4,-1):
		if runs&(1<<high):return high
	return 0

static func score(cards,short_deck):
	var counts=[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
	var suits=[0,0,0,0]
	var patterns=[0,0,0,0]
	var bits=0
	var flush=0
	for c in cards:
		var rank=int(c)%13+2
		var suit=int(c/13)
		counts[rank]+=1
		bits|=1<<rank
		suits[suit]+=1
		patterns[suit]|=1<<rank
		if suits[suit]>=5:flush=patterns[suit]
	if flush:
		var sf=straight(flush,short_deck)
		if sf:return (8<<20)+(sf<<16)
	var quad=0
	var trip=0
	var pairs=[]
	var ranks=[]
	for r in range(14,1,-1):
		if not counts[r]:continue
		ranks.append(r)
		if counts[r]==4:quad=r
		elif counts[r]==3 and not trip:trip=r
		elif counts[r]>=2:pairs.append(r)
	if quad:return (7<<20)+(quad<<16)+(ranks[1] if ranks[0]==quad else ranks[0])
	if trip and pairs and not (short_deck and flush):return ((5 if short_deck else 6)<<20)+(trip<<16)+pairs[0]
	if flush:
		var value=6 if short_deck else 5
		var left=5
		for r in ranks:
			if flush&(1<<r):
				value=value*16+r
				left-=1
				if not left:return value
	var run=straight(bits,short_deck)
	if run:return (4<<20)+(run<<16)
	if trip:
		ranks.erase(trip)
		return (3<<20)+(trip<<16)+ranks[0]*16+ranks[1]
	if pairs.size()>=2:
		ranks.erase(pairs[0])
		ranks.erase(pairs[1])
		return (2<<20)+(pairs[0]<<16)+(pairs[1]<<12)+ranks[0]
	if pairs:
		ranks.erase(pairs[0])
		return (1<<20)+(pairs[0]<<16)+ranks[0]*256+ranks[1]*16+ranks[2]
	return (ranks[0]<<16)+(ranks[1]<<12)+(ranks[2]<<8)+(ranks[3]<<4)+ranks[4]

static func leaders(hands,board,short_deck):
	var scores={}
	for i in hands:scores[i]=score(board+hands[i],short_deck)
	return scores

static func top(scores,ids):
	var high=0
	var win=[]
	for i in ids:
		if scores[i]>high:
			win.clear()
			high=scores[i]
		if scores[i]==high:win.append(i)
	return win

static func price(amount,equity,fee):
	return roundi(amount*equity*(100-fee)/100.0)

static func evaluate(hands,board,pots,short_deck,mode,fee,bb):
	var unseen=range(52).filter(func(c):return (not short_deck or c%13>=4) and c not in board and not hands.values().any(func(h):return c in h))
	var out=[]
	var offers=[]
	var current=leaders(hands,board,short_deck)
	for pot in pots:
		var eq={}
		for i in pot.eligible:eq[i]=0.0
		out.append({"amount":pot.amount,"leaders":top(current,pot.eligible),"eq":eq,"loss":[],"tie":[]})
	var count=0
	for a in unseen.size():
		var next=board+[unseen[a]]
		var scores=leaders(hands,next,short_deck)
		for j in pots.size():
			var data=out[j]
			if data.leaders.size()!=1:continue
			var win=top(scores,pots[j].eligible)
			if data.leaders[0] not in win:data.loss.append(unseen[a])
			elif win.size()>1:data.tie.append(unseen[a])
		for b in (range(a+1,unseen.size()) if next.size()==4 else [-1]):
			var final=leaders(hands,next+[unseen[b]],short_deck) if b>=0 else scores
			count+=1
			for j in pots.size():
				var win=top(final,pots[j].eligible)
				for i in win:out[j].eq[i]+=1.0/win.size()
	var rates=[]
	for j in pots.size():
		var data=out[j]
		var pot=pots[j]
		for i in data.eq:
			var equity=data.eq[i]/count
			rates.append({"seat":i,"pool":j,"equity":equity})
			if mode not in [EV,COVER] or pot.eligible.size()<2 or equity>=1.0-1e-10:continue
			var row={"seat":i,"pool":j,"amount":pot.amount,"equity":equity,"mode":mode,"fee":fee,"unknown":unseen.size(),"loss":[],"tie":[]}
			if mode==EV:
				if equity<=0.6000000001 or pot.amount<=bb*20:continue
				row.credit=price(pot.amount,equity,fee)
				row.cost=price(pot.amount,equity,0)-row.credit
			else:
				if data.leaders!=[i] or data.loss.is_empty() and data.tie.is_empty():continue
				row.loss=data.loss
				row.tie=data.tie
				row.cap=int(pot.amount/3) if board.size()==3 else pot.amount
				if row.cap<=0:continue
			offers.append(row)
	return {"rates":rates,"offers":offers}

# Bits 0..51 select cards, 52..53 select one of four coverage fractions.
# Send as a decimal string on LAN to preserve all 54 bits.
static func mask(o):
	var n=0
	for c in o.loss+o.tie:n|=1<<int(c)
	return n

static func quote(o,n):
	if n<0 or n>>54:return {}
	var cards=n&((1<<52)-1)
	if not cards or cards&~mask(o):return {}
	var cover=int(o.cap*(1+(n>>52))/4)
	if not cover:return {}
	var units=0
	for c in o.loss:
		if cards&(1<<int(c)):units+=cover
	for c in o.tie:
		if cards&(1<<int(c)):units+=int(cover/2)
	if not units:return {}
	return {"cards":cards,"cover":cover,"cost":ceili(units*1.02/o.unknown)}

static func account(p):
	if not p.has("insurance"):p.insurance={"premium":0,"claims":0,"credit":0,"ceded":0,"fees":0,"net":0}
	return p.insurance

static func settle(g):
	for contract in g.contracts:
		var p=g.seats[contract.seat]
		var book=account(p)
		var delta=0
		if contract.mode==EV:
			var ceded=0
			for a in g.payouts:
				if a.pool==contract.pool and a.seat==contract.seat:
					ceded+=a.amount
					a.amount=0
			book.credit+=contract.credit
			book.ceded+=ceded
			book.fees+=contract.cost
			delta=contract.credit-ceded
			p.chips+=delta
			g.payouts.append({"seat":contract.seat,"pool":contract.pool,"run":0,"amount":contract.credit,"ev":true})
		else:
			var hit=g.board[contract.index]
			var claim=0
			if contract.cards&(1<<hit):claim=contract.cover if hit in contract.loss else int(contract.cover/2)
			book.premium+=contract.cost
			book.claims+=claim
			delta=claim-contract.cost
			# Premiums and claims use an independent virtual balance, never a negative stack.
			p.cover_balance=p.get("cover_balance",0)+delta
		book.net+=delta
		g.reserve-=delta
		g.note_player(p,"保护结算 %+d"%delta,"Protection %+d"%delta)
	if g.contracts:
		g.payouts=g.payouts.filter(func(a):return a.amount>0)
		g.result=" · ".join(g.payouts.map(func(a):return g.seats[a.seat].name+" +%d"%a.amount))
	g.contracts.clear()
