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
var region=0
var exchanges=[[],[],[],[]]
var drawn=-1
var details=[]
var locked=[false,false,false,false]

static func tile_name(c):
	if c>=27:return "东南西北中发白"[int(c)-27]
	return str(int(c)%9+1)+"万筒条"[int(c/9)]

static func tile_code(c):
	if c>=27:return ["E","S","W","N","Red","Green","White"][c-27]
	return str(c%9+1)+"mps"[int(c/9)]

static func groups(a):
	if a.is_empty():return true
	var t=a[0]
	if a.count(t)>=3 and groups(a.slice(3)):return true
	if t<27 and t%9<7 and t+1 in a and t+2 in a:
		var b=a.slice(1)
		b.erase(t+1)
		b.erase(t+2)
		return groups(b)
	return false

static func winning(cards,lack,eyes=false):
	if cards.size()%3!=2 or cards.any(func(c):return int(c/9)==lack):return false
	var a=cards.duplicate()
	a.sort()
	if a.size()==14 and a.all(func(c):return a.count(c)%2==0):return true
	for j in a.size()-1:
		if a[j]!=a[j+1]:continue
		if eyes and a[j]%9 not in [1,4,7]:continue
		var b=a.duplicate()
		b.remove_at(j)
		b.remove_at(j)
		if groups(b):return true
	return false

static func score(cards,lack,sets,local):
	# A wait cannot require a fifth copy, including exposed pongs and kongs.
	var counts={}
	for c in cards:counts[c]=counts.get(c,0)+1
	for m in sets:
		for j in (3 if m[1]==0 else m[1]):
			var tile_id=m[0]+(j if m[1]==0 else 0)
			counts[tile_id]=counts.get(tile_id,0)+1
	if counts.values().any(func(n):return n>4):return []
	if not winning(cards,lack):return []
	var names=[]
	if local==0:return ["平胡",1]
	var all_tiles=cards.duplicate()
	for m in sets:all_tiles.append(m[0])
	if all_tiles.all(func(t):return t<27 and int(t/9)==int(all_tiles[0]/9)):names.append("清一色")
	if cards.size()==14 and cards.all(func(t):return cards.count(t)%2==0):names.append("七对")
	elif not sets.any(func(m):return m[1]==0) and cards.all(func(t):return cards.count(t) in [2,3]) and cards.filter(func(t):return cards.count(t)==2).size()==2:names.append("碰碰胡")
	if local==4 and names.is_empty() and not winning(cards,lack,true):return []
	var roots=sets.filter(func(m):return m[1]==4).size()
	if roots:names.append("杠×"+str(roots))
	return [" · ".join(names) if names else "平胡",mini(16,1<<(names.size()+maxi(0,roots-1)))]

func can_hu(i,cards):
	return not score(cards,missing[i],melds[i],region).is_empty()

func exchange_hint(cards):
	for suit in 3:
		var group=cards.filter(func(c):return int(c/9)==suit)
		if group.size()>=3:return preload("res://combo.gd").mask_of(cards,group.slice(0,3))
	return 0

func start():
	if seats.size()!=4 or seats.any(func(s):return not s.online or not s.ready):return false
	deck=[]
	for k in 4:deck+=range(34 if region==3 else 27)
	deck.shuffle()
	hand+=1
	phase=4 if region in [1,2] else 2
	exchanges=[[],[],[],[]]
	locked=[false,false,false,false]
	details=[]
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
		p.status="换三张" if phase==4 else "定缺" if region==0 else "等待"
		p.cards=[]
		for j in 13:p.cards.append(deck.pop_back())
		p.cards.sort()
	if region in [3,4]:draw_tile(dealer)
	return true

func draw_tile(i):
	if deck.is_empty() or live().size()<2:
		phase=5
		turn=-1
		winners=[]
		for k in order_hu:
			if k not in winners:winners.append(k)
		result="本局结束 · 胡牌 %d 次"%order_hu.size()
		if details:result+=" · "+details[-1]
		note(result,"Round over · Wins: %d"%order_hu.size())
		return
	phase=1
	turn=i
	draw_allowed=true
	var p=seats[i]
	drawn=deck.pop_back()
	p.cards.append(drawn)
	p.cards.sort()
	p.status="摸牌"

func legal(i):
	if locked[i] and draw_allowed:return [drawn]
	var cards=seats[i].cards
	var forced=cards.filter(func(c):return int(c/9)==missing[i])
	return forced if not forced.is_empty() else cards

func actions(i):
	var a=[]
	if phase==1:
		if draw_allowed and can_hu(i,seats[i].cards):a.append("hu")
		if draw_allowed and not locked[i] and not deck.is_empty():
			for c in legal(i):
				if int(c/9)!=missing[i] and seats[i].cards.count(c)==4:
					a.append("kong")
					break
	elif phase==3:
		if can_hu(i,seats[i].cards+[tile]):a.append("hu")
		if locked[i]:return a
		if not claimed and region==4 and i==(source+1)%4:
			for offset in 3:
				var low=tile-offset
				if low<0 or int(low/9)!=int(tile/9) or low%9>6:continue
				var run=[low,low+1,low+2]
				run.erase(tile)
				if run.all(func(t):return t in seats[i].cards):a.append("chi"+str(offset))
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
	var detail=score(p.cards if self_draw else p.cards+[tile],missing[i],melds[i],region)
	var cost=detail[1]*(2 if region!=0 and self_draw else 1)
	for j in live():
		if j!=i and (self_draw or j==source):
			seats[j].chips-=cost
			p.chips+=cost
	p.active=region==2
	order_hu.append(i)
	p.status="自摸" if self_draw else "胡牌"
	details.append(p.name+" · "+p.status+" · "+detail[0]+" · 每家 "+str(cost))
	var pattern=detail[0].replace("平胡","Plain").replace("清一色","Full flush").replace("七对","Seven pairs").replace("碰碰胡","All triplets").replace("杠","Kong")
	note(details[-1],p.name+(" · Self-draw" if self_draw else " · Win")+" · "+pattern+" · %d each"%cost)
	if region in [3,4]:
		winners=[i]
		result=details[-1]
		turn=-1
		phase=5
		return
	if region==2:
		locked[i]=true
		if self_draw:p.cards.erase(drawn)
	if self_draw or live().size()<2:draw_tile(nxt(i,live()))
	else:
		claimed=true
		next_response()

func act(i,op,n=0):
	if i!=turn or i<0:return false
	var p=seats[i]
	if phase==4:
		if op!="exchange" or n<=0 or n>=8192:return false
		var picked=preload("res://combo.gd").pick(p.cards,n)
		if picked.size()!=3 or not picked.all(func(t):return int(t/9)==int(picked[0]/9)):return false
		exchanges[i]=picked
		p.status="已选择"
		note_player(p,"已选换三张","Exchange ready")
		turn=(turn+1)%4
		if turn==0:
			for j in 4:
				for c in exchanges[j]:seats[j].cards.erase(c)
				seats[j].cards+=exchanges[(j+3)%4]
				seats[j].cards.sort()
				seats[j].status="定缺"
			phase=2
		return true
	if phase==2:
		if op!="lack" or n not in range(3):return false
		missing[i]=n
		p.status="缺"+"万筒条"[n]
		note_player(p,p.status,"Void "+"mps"[n])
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
		note_player(p,p.status,"Discard "+tile_code(n))
		phase=3
		claimed=false
		queue=[]
		var others=[]
		for d in range(1,4):
			var j=(i+d)%4
			if not seats[j].active:continue
			if "hu" in actions(j):queue.append(j)
			else:others.append(j)
		others.sort_custom(func(a,b):return "pong" in actions(a) and "pong" not in actions(b))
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
	if op.begins_with("chi"):
		if queue.any(func(j):return "hu" in actions(j) or "pong" in actions(j)):return false
		var low=tile-int(op.right(1))
		for k in range(low,low+3):
			if k!=tile:p.cards.erase(k)
		melds[i].append([low,0])
		discards.pop_back()
		queue=[]
		p.status="吃"
		note_player(p,"吃 "+tile_name(tile),"Chow "+tile_code(tile))
		draw_allowed=false
		phase=1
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
	note_player(p,p.status+" "+tile_name(c),("Kong " if size==4 else "Pong ")+tile_code(c))
	queue=[]
	phase=1
	draw_allowed=false
	if size==4:draw_tile(i)
	return true

func auto_move(skill):
	var cards=seats[turn].cards
	if phase==4:return ["exchange",exchange_hint(cards)]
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
	if phase==3 and queue.any(func(j):return "hu" in actions(j) or "pong" in actions(j)):
		a=a.filter(func(op):return not op.begins_with("chi"))
	v.locked=locked
	v.details=details
	v.merge({"river":discards,"melds":melds,"missing":missing,"tile":tile,"wall":deck.size(),"options":a,"advice":auto_move(1) if i==turn else []})
	return v
