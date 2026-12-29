extends "res://poker.gd"
var variant=9
var discards=[]
var source=-1
var queue=[]
var tile=-1
var melds=[]
var missing=[]
var order_hu=[]
var claimed=false
var draw_allowed=false

static func tile_name(c):
	return str(int(c)%9+1)+"万筒条"[int(c/9)]

static func groups(a):
	if a.is_empty():return true
	var t=a[0]
	if a.count(t)>=3 and groups(a.slice(3)):return true
	if t%9<7 and t+1 in a and t+2 in a:
		var b=a.slice(1)
		b.erase(t+1)
		b.erase(t+2)
		return groups(b)
	return false

static func winning(cards,lack):
	if cards.size()%3!=2 or cards.any(func(c):return int(c/9)==lack):return false
	var a=cards.duplicate()
	a.sort()
	if a.size()==14 and a.all(func(c):return a.count(c)%2==0):return true
	for j in a.size()-1:
		if a[j]!=a[j+1]:continue
		var b=a.duplicate()
		b.remove_at(j)
		b.remove_at(j)
		if groups(b):return true
	return false

func start():
	if seats.size()!=4 or seats.any(func(s):return not s.online or not s.ready):return false
	deck=range(27)+range(27)+range(27)+range(27)
	deck.shuffle()
	hand+=1
	phase=2
	dealer=(dealer+1)%4
	turn=0
	melds=[[],[],[],[]]
	missing=[-1,-1,-1,-1]
	order_hu=[]
	discards=[]
	queue=[]
	board=[]
	winners=[]
	result=""
	tile=-1
	source=-1
	draw_allowed=false
	for p in seats:
		p.ready=false
		p.active=true
		p.status="定缺"
		p.cards=[]
		for j in 13:p.cards.append(deck.pop_back())
		p.cards.sort()
	return true

func draw_tile(i):
	if deck.is_empty() or live().size()<2:
		phase=5
		turn=-1
		winners=order_hu.duplicate()
		result="本局结束 · %d 人胡牌"%winners.size()
		note(result)
		return
	phase=1
	turn=i
	draw_allowed=true
	var p=seats[i]
	p.cards.append(deck.pop_back())
	p.cards.sort()
	p.status="摸牌"

func legal(i):
	var cards=seats[i].cards
	var forced=cards.filter(func(c):return int(c/9)==missing[i])
	return forced if not forced.is_empty() else cards

func actions(i):
	var a=[]
	if phase==1:
		if draw_allowed and winning(seats[i].cards,missing[i]):a.append("hu")
		if draw_allowed and not deck.is_empty():
			for c in legal(i):
				if int(c/9)!=missing[i] and seats[i].cards.count(c)==4:
					a.append("kong")
					break
	elif phase==3:
		if winning(seats[i].cards+[tile],missing[i]):a.append("hu")
		if not claimed and int(tile/9)!=missing[i] and seats[i].cards.count(tile)>=2:
			a.append("pong")
			if seats[i].cards.count(tile)==3 and not deck.is_empty():a.append("kong")
	return a

func next_response():
	while not queue.is_empty():
		var j=queue.pop_front()
		if seats[j].active and not actions(j).is_empty():
			turn=j
			return
	draw_tile(nxt(source,live()))

func finish_win(i):
	var p=seats[i]
	var self_draw=phase==1
	for j in live():
		if j!=i and (self_draw or j==source):
			seats[j].chips-=1
			p.chips+=1
	p.active=false
	order_hu.append(i)
	p.status="自摸" if self_draw else "胡牌"
	note(p.name+" · "+p.status)
	if self_draw or live().size()<2:draw_tile(nxt(i,live()))
	else:
		claimed=true
		next_response()

func act(i,op,n=0):
	if i!=turn or i<0:return false
	var p=seats[i]
	if phase==2:
		if op!="lack" or n not in range(3):return false
		missing[i]=n
		p.status="缺"+"万筒条"[n]
		if i==3:draw_tile(dealer)
		else:turn+=1
		return true
	if op=="discard" and phase==1:
		if n not in legal(i):return false
		p.cards.erase(n)
		tile=n
		source=i
		discards.append(n)
		p.status="打 "+tile_name(n)
		note(p.name+" · "+p.status)
		phase=3
		claimed=false
		queue=[]
		var others=[]
		for d in range(1,4):
			var j=(i+d)%4
			if not seats[j].active:continue
			if "hu" in actions(j):queue.append(j)
			else:others.append(j)
		queue+=others
		next_response()
		return true
	if op=="pass" and phase==3:
		next_response()
		return true
	if op not in actions(i):return false
	if op=="hu":
		finish_win(i)
		return true
	var hidden=phase==1
	var c=tile
	if hidden:c=legal(i).filter(func(k):return p.cards.count(k)==4 and int(k/9)!=missing[i])[0]
	elif not queue.is_empty() and queue.any(func(j):return "hu" in actions(j)):return false
	var size=4 if op=="kong" else 3
	for j in size-int(not hidden):p.cards.erase(c)
	melds[i].append([c,size])
	if not hidden:discards.pop_back()
	p.status="杠" if size==4 else "碰"
	note(p.name+" · "+p.status+" "+tile_name(c))
	queue=[]
	phase=1
	draw_allowed=false
	if size==4:draw_tile(i)
	return true

func auto_move(skill):
	var cards=seats[turn].cards
	if phase==2:
		var counts=[0,0,0]
		for c in cards:counts[int(c/9)]+=1
		return ["lack",counts.find(counts.min())]
	var a=actions(turn)
	if "hu" in a:return ["hu",0]
	if "kong" in a and (phase==1 or not queue.any(func(j):return "hu" in actions(j))):return ["kong",0]
	if phase==3:
		if skill and "pong" in a and not queue.any(func(j):return "hu" in actions(j)):return ["pong",0]
		return ["pass",0]
	var choice=legal(turn)[0]
	var low=100
	for c in legal(turn):
		var cost=cards.count(c)*3
		for d in [-2,-1,1,2]:
			if c%9+d in range(9) and c+d in cards:cost+=3-absi(d)
		if cost<low:
			low=cost
			choice=c
	return ["discard",choice]

func view(i):
	var v=super.view(i)
	var a=actions(i) if i==turn else []
	if phase==3 and queue.any(func(j):return "hu" in actions(j)):
		a.erase("pong")
		a.erase("kong")
	v.merge({"river":discards,"melds":melds,"missing":missing,"tile":tile,"wall":deck.size(),"options":a,"advice":auto_move(1) if i==turn else []})
	return v
