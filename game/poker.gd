extends RefCounted

const TYPES=["高牌","一对","两对","三条","顺子","同花","葫芦","四条","同花顺"]
const STAGE=["等待开局","翻牌前","翻牌","转牌","河牌","本手结束"]
var seats=[]
var board=[]
var deck=[]
var logbook=[]
var phase=0
var dealer=-1
var turn=-1
var hand=0
var stakes=10
var buy=1000
var timer=30
var target=0
var step=0
var result=""
var winners=[]
var best=[]
var room=""
var cap=9

static func five(cards):
	var groups={}
	var flush=true
	for c in cards:
		var r=int(c)%13+2
		groups[r]=groups.get(r,0)+1
		flush=flush and int(c/13)==int(cards[0]/13)
	var ranks=groups.keys()
	ranks.sort_custom(func(a,b):return groups[a]>groups[b] or (groups[a]==groups[b] and a>b))
	var straight=ranks.size()==5 and ranks[0]-ranks[4]==4
	if ranks==[14,5,4,3,2]:
		straight=true
		ranks=[5,4,3,2,1]
	var kind=0
	if groups[ranks[0]]==5:kind=9 # Five of a kind in two-deck Chinese poker only
	elif straight and flush: kind=8
	elif groups[ranks[0]]==4: kind=7
	elif groups[ranks[0]]==3 and ranks.size()==2: kind=6
	elif flush: kind=5
	elif straight: kind=4
	elif groups[ranks[0]]==3: kind=3
	elif groups[ranks[0]]==2: kind=2 if groups[ranks[1]]==2 else 1
	var points=kind
	for i in 5: points=points*15+(ranks[i] if i<ranks.size() else 0)
	return points

static func rank7(cards):
	var high=0
	var used=[]
	for i in 6:
		for j in range(i+1,7):
			var v=cards.duplicate()
			v.remove_at(j)
			v.remove_at(i)
			var val=five(v)
			if val>high:
				high=val
				used=v
	return [high,used,TYPES[int(high/759375)]]

func note(s):
	logbook.append(s)
	if logbook.size()>40: logbook.pop_front()

func sit(n,key):
	for i in seats.size():
		if seats[i].key==key:
			seats[i].online=true
			return i
	if seats.size()>=cap: return -1
	if n.is_empty():
		var num=1
		while seats.any(func(p):return p.name=="小丑%d号"%num):num+=1
		n="小丑%d号"%num
	seats.append({"missed":0,"managed":false,"name":n,"bot":key.begins_with("bot-"),"key":key,"chips":buy,"ready":false,"online":true,"active":false,"cards":[],"bet":0,"total":0,"last":-1,"status":"等待","kind":""})
	return seats.size()-1

func move(i,dir):
	if phase in [0,5] and seats.size()>1:
		var j=posmod(i+dir,seats.size())
		var p=seats[i]
		seats[i]=seats[j]
		seats[j]=p

func nxt(i,options):
	for k in seats.size():
		i=(i+1)%seats.size()
		if i in options: return i
	return -1

func live():
	return range(seats.size()).filter(func(i):return seats[i].active)

func put(i,n):
	var p=seats[i]
	n=mini(n,p.chips)
	p.chips-=n
	p.bet+=n
	p.total+=n
	if p.chips==0: p.status="全下"

func start():
	if phase not in [0,5]:return false
	var ids=range(seats.size()).filter(func(i):return seats[i].online and seats[i].ready and seats[i].chips>0)
	if ids.size()<2 or ids.size()>22:return false
	deck=range(52)
	var crypt=Crypto.new()
	for i in range(51,0,-1):
		var r=255
		while r>=256-256%(i+1):r=crypt.generate_random_bytes(1)[0]
		var j=r%(i+1)
		var tmp=deck[j]
		deck[j]=deck[i]
		deck[i]=tmp
	board=[]
	best=[]
	winners=[]
	result=""
	hand+=1
	phase=1
	target=stakes
	step=stakes
	dealer=nxt(dealer,ids)
	for i in seats.size():
		var p=seats[i]
		p.active=i in ids
		p.ready=false
		p.bet=0
		p.total=0
		p.last=-1
		p.cards=[]
		p.kind=""
		p.status="等待行动" if p.active else "旁观"
	for k in 2:
		var a=dealer
		for j in ids.size():
			a=nxt(a,ids)
			seats[a].cards.append(deck.pop_back())
	var small=dealer if ids.size()==2 else nxt(dealer,ids)
	var big=nxt(small,ids)
	seats[small].status="小盲"
	seats[big].status="大盲"
	put(small,int(stakes/2))
	put(big,stakes)
	note("第 %d 手 · 庄家 %s"%[hand,seats[dealer].name])
	advance(big)
	return true

func can_raise(i):
	var p=seats[i]
	return (p.last<0 or target-p.last>=step or (p.last==0 and target<stakes)) and live().any(func(j):return i!=j and seats[j].chips>0)

func minimum():
	return stakes if target==0 else target+step

func act(i,op,n=0):
	if i!=turn or i<0:return false
	var p=seats[i]
	match op:
		"fold":
			p.active=false
			p.status="弃牌"
		"call":
			p.status="跟注" if target>p.bet else "过牌"
			put(i,target-p.bet)
		"raise":
			if n<=target or n>p.chips+p.bet or (n<minimum() and n!=p.chips+p.bet) or not can_raise(i):return false
			p.status="加注" if target>0 else "下注"
			put(i,n-p.bet)
			step=maxi(step,n-target)
			target=n
		_:return false
	p.last=target
	note(p.name+" · "+p.status+(" "+str(p.bet) if op!="fold" else ""))
	advance(i)
	return true

func advance(i):
	while true:
		var ids=live()
		if ids.size()==1:
			settle()
			return
		var rich=ids.filter(func(j):return seats[j].chips>0)
		var pending=rich.filter(func(j):return seats[j].bet<target or (rich.size()>1 and seats[j].last<0))
		if pending.size()>0:
			turn=nxt(i,pending)
			return
		if phase==4:
			settle()
			return
		phase+=1
		deck.pop_back()
		for k in (3 if phase==2 else 1):board.append(deck.pop_back())
		note(STAGE[phase])
		target=0
		step=stakes
		for p in seats:
			p.bet=0
			p.last=-1
			if p.active and p.chips>0:p.status="等待行动"
		i=dealer

func settle():
	turn=-1
	phase=5
	var ids=live()
	var scores={}
	for i in ids:
		scores[i]=rank7(board+seats[i].cards) if ids.size()>1 else [1,[],"胜出"]
		seats[i].kind=scores[i][2]
	var levels=[]
	for p in seats:
		if p.total>0 and p.total not in levels:levels.append(p.total)
	levels.sort()
	var prev=0
	var awards={}
	var num=0
	for level in levels:
		var paid=range(seats.size()).filter(func(i):return seats[i].total>=level)
		var cnt=(level-prev)*paid.size()
		prev=level
		var win=[]
		var high=0
		for i in paid:
			if i not in ids:continue
			if scores[i][0]>high:
				high=scores[i][0]
				win=[]
			if scores[i][0]==high:win.append(i)
		if paid.size()==1 or win.is_empty():
			for i in paid:
				seats[i].chips+=int(cnt/paid.size())
				note("退回 %s %d"%[seats[i].name,int(cnt/paid.size())])
			continue
		if best.is_empty():best=scores[win[0]][1]
		var pos=dealer
		for j in win.size():
			pos=nxt(pos,win)
			var share=int(cnt/win.size())+int(j<cnt%win.size())
			seats[pos].chips+=share
			awards[pos]=awards.get(pos,0)+share
			note(("%s · "%("主池" if num==0 else "边池"+str(num)))+seats[pos].name+" +"+str(share))
		num+=1
	winners=awards.keys()
	result="  ".join(winners.map(func(i):return "%s  +%d"%[seats[i].name,awards[i]]))
	for p in seats:
		p.bet=0
		p.total=0
	target=0

func view(i):
	var copy=seats.duplicate(true)
	var pot=0
	var show=phase==5 and live().size()>1
	for j in copy.size():
		var p=copy[j]
		p.erase("key")
		pot+=p.total
		if j!=i and not (show and p.active):p.cards=[]
	return {"me":i,"room":room,"seats":copy,"board":board.duplicate(),"phase":phase,"dealer":dealer,"turn":turn,"hand":hand,"log":logbook.duplicate(),"pot":pot,"target":target,"min":minimum(),"raise":turn==i and i>=0 and can_raise(i),"result":result,"best":best,"winners":winners,"bb":stakes,"buy":buy,"timer":timer,"cap":cap}
