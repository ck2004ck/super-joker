extends "res://poker.gd"
const C=preload("res://combo.gd")
var variant=6
var trump=0
var level=2
var levels=[2,2]
var bottom=[]
var trick=[]
var previous=[]
var points=0
var lead=-1
var first=[]
var collected=0

func suit(c):
	return 4 if c>=52 or c%13+2==level or int(c/13)==trump else int(c/13)

func strength(c):
	if c>=52:return c-38
	if c%13+2==level:return 13 if int(c/13)==trump else 12
	return c%13-int(c%13+2>level)

func order():
	for p in seats:p.cards.sort_custom(func(a,b):
		var x=suit(a)*100+strength(a)
		var y=suit(b)*100+strength(b)
		return x<y or (x==y and a<b))

static func value(cards):
	var total=0
	for c in cards:
		if c>=52:continue
		if c%13+2==5:total+=5
		if c%13+2 in [10,13]:total+=10
	return total

func kitty_size():
	return {4:8,6:6,8:4}.get(seats.size(),8)

func start():
	if seats.size() not in [4,6,8] or seats.any(func(s):return not s.online or not s.ready):return false
	deck=range(54)+range(54)
	deck.shuffle()
	hand+=1
	phase=2
	if dealer<0:dealer=0
	turn=dealer
	level=levels[dealer%2]
	trump=-1
	trick=[]
	first=[]
	previous=[]
	bottom=[]
	board=[]
	winners=[]
	points=0
	collected=0
	result=""
	lead=-1
	for p in seats:
		p.cards=[]
		for j in int((108-kitty_size())/seats.size()):p.cards.append(deck.pop_back())
		p.active=true
		p.ready=false
		p.status="等待"
	order()
	return true

func pairs(a):
	var out=[]
	for c in a:
		if a.count(c)==2 and c not in out:out.append(c)
	return out

func trains(a,n):
	var result_cards=[]
	for c in pairs(a):
		var train=[c,c]
		for d in pairs(a):
			if suit(c)==suit(d) and strength(d)==strength(train[-1])+1:train+=[d,d]
			if train.size()==n:return train
	return result_cards

func formed(a):
	if a.size()==1:return true
	if a.size()==2:return a[0]==a[1]
	return a.size()%2==0 and trains(a,a.size()).size()==a.size()

func legal(cards,a):
	if a.is_empty():return false
	if first.is_empty():return formed(a)
	var n=first.size()
	if a.size()!=n:return false
	var following=cards.filter(func(c):return suit(c)==suit(first[0]))
	var match_cards=a.filter(func(c):return suit(c)==suit(first[0]))
	if match_cards.size()!=mini(n,following.size()):return false
	if n>2 and not trains(following,n).is_empty():return formed(a)
	return pairs(match_cards).size()>=mini(int(n/2),pairs(following).size())

func hint(i):
	var cards=seats[i].cards
	if phase==3:
		var low=cards.duplicate()
		low.sort_custom(func(a,b):return value([a])+int(suit(a)==4)*20<value([b])+int(suit(b)==4)*20)
		return C.mask_of(cards,low.slice(0,kitty_size()))
	if first.is_empty():
		var train=trains(cards,4)
		if not train.is_empty():return C.mask_of(cards,train)
		if not pairs(cards).is_empty():return C.mask_of(cards,[pairs(cards)[0],pairs(cards)[0]])
		return 1
	var n=first.size()
	var same=cards.filter(func(c):return suit(c)==suit(first[0]))
	if n>2 and not trains(same,n).is_empty():return C.mask_of(cards,trains(same,n))
	var wanted=[]
	for c in pairs(same):
		if wanted.size()+2>n:break
		wanted+=[c,c]
		same.erase(c)
		same.erase(c)
	wanted+=same.slice(0,n-wanted.size())
	for c in cards:
		if wanted.size()==n:break
		if suit(c)!=suit(first[0]):wanted.append(c)
	return C.mask_of(cards,wanted)

func auto_move(_skill):
	if phase==2:
		var counts=[0,0,0,0]
		for c in seats[turn].cards:
			if c<52:counts[int(c/13)]+=1
		return ["trump",counts.find(counts.max())]
	return ["play",hint(turn)]

func act(i,op,n=0):
	if i<0 or i!=turn:return false
	var p=seats[i]
	if phase==2:
		if op!="trump" or n not in range(4):return false
		trump=n
		note_player(p,"亮主 "+["黑桃","红桃","梅花","方片"][trump],"Trump "+"♠♥♣♦"[trump])
		p.cards+=deck
		deck=[]
		order()
		phase=3
		return true
	if op!="play" or n<=0 or n>=(1<<p.cards.size()):return false
	var a=C.pick(p.cards,n)
	if phase==3:
		if a.size()!=kitty_size():return false
		bottom=a
		for c in bottom:p.cards.erase(c)
		phase=1
		note_player(p,"完成扣底","Kitty buried")
		return true
	if not legal(p.cards,a):return false
	for c in a:p.cards.erase(c)
	if trick.is_empty():
		first=a
		lead=i
		board=a
	elif formed(a) and ((suit(a[0])==4 and suit(board[0])!=4) or (suit(a[0])==suit(board[0]) and strength(a[-1])>strength(board[-1]))):
		lead=i
		board=a
	trick.append([p.name,a])
	collected+=value(a)
	p.status="出 %d 张"%a.size()
	note_player(p,p.status,"Played %d"%a.size())
	turn=(i+1)%seats.size()
	if trick.size()==seats.size():
		turn=lead
		if lead%2!=dealer%2:points+=collected
		note_player(seats[lead],"赢墩 · %d 分"%collected,"Trick won · %d pts"%collected)
		previous=trick
		trick=[]
		collected=0
		if p.cards.is_empty():
			if lead%2!=dealer%2:
				var extra=value(bottom)*(2 if first.size()==1 else 4 if first.size()==2 else 8)
				points+=extra
				note("抠底 +"+str(extra),"Kitty +"+str(extra))
			var swap=points>=80
			dealer=(dealer+(1 if swap else 2))%seats.size()
			var up=int((points-80)/40) if swap else (3 if points==0 else 2 if points<40 else 1)
			levels[dealer%2]+=up
			winners=range(seats.size()).filter(func(k):return k%2==dealer%2)
			result="闲家 %d 分 · %s · 升 %d 级"%[points,"换庄" if swap else "守庄",up]
			var english="Attack %d · %s · +%d"%[points,"Change dealer" if swap else "Keep dealer",up]
			if levels.max()>14:
				result+=" · 通关"
				english+=" · Cleared"
				levels=[2,2]
			note(result,english)
			turn=-1
			phase=5
		first=[]
		board=[]
	return true

func view(i):
	var v=super.view(i)
	v.bury=kitty_size()
	for j in seats.size():v.seats[j].count=seats[j].cards.size()
	v.merge({"level":level,"levels":levels,"trump":trump,"points":points,"trick":trick,"first":first,"history":previous,"hint":hint(i) if i==turn and phase!=2 else 0})
	return v
