extends "res://poker.gd"
const COMBO_EN={"单张":"Single","对子":"Pair","三张":"Triple","炸弹":"Bomb","王炸":"Rocket","三王":"Three jokers",
	"三带二":"Triple + two","三带一":"Triple + one","四带二":"Four + two","四带两对":"Four + two pairs",
	"飞机带单":"Airplane + singles","飞机带对":"Airplane + pairs","同花顺":"Straight flush","顺子":"Straight",
	"连对":"Consecutive pairs","钢板":"Two triples","飞机":"Airplane"}
const C=preload("res://combo.gd")
var variant=1
var level=2
var levels=[2,2]
var finish=[]
var lead=-1
var combo=[]
var passes=0
var bid=0
var bids=0
var solo=-1
var mult=1
var kitty=[]
var history=[]
var played=[]
var moves=[]
var team=-1

func order_cards():
	for p in seats:
		p.cards.sort_custom(func(a,b):
			var x=C.rank_of(a,variant,level)
			var y=C.rank_of(b,variant,level)
			return x<y or (x==y and a<b))

func start():
	if not preload("res://catalog.gd").allowed(variant,seats.size()) or seats.any(func(p):return not p.ready or not p.online):return false
	deck=range(54)
	if variant in [1,3]:deck+=range(54)
	if variant==1 and seats.size()==8:
		# Remove four non-wild low cards; keep both heart level cards.
		for c in [0,26,39,0]:deck.erase(c)
	if variant==5:
		deck=range(52)
		if seats.size() in [3,6]:
			for c in [13,26,39,12]:deck.erase(c)
		elif seats.size()==5:
			for c in [26,39]:deck.erase(c)
	deck.shuffle()
	dealer=(dealer+1)%seats.size()
	phase=2 if variant in [2,3] else 1
	turn=dealer
	hand+=1
	bid=0
	bids=0
	solo=-1
	mult=1
	lead=-1
	passes=0
	board=[]
	combo=[]
	played=[]
	history=[]
	result=""
	best=[]
	winners=[]
	moves.resize(seats.size())
	moves.fill(0)
	kitty=[]
	for p in seats:
		p.ready=false
		p.active=true
		p.status="等待"
		p.cards=[]
		p.kind=""
	if variant in [2,3]:
		for j in (3 if variant==2 else 6 if seats.size()==6 else 8):kitty.append(deck.pop_back())
	if deck.size()%seats.size()!=0:return false
	while not deck.is_empty():
		for p in seats:p.cards.append(deck.pop_back())
	order_cards()
	note("第 %d 局"%hand,"Round %d"%hand)
	if variant==5:
		for i in seats.size():
			if 1 in seats[i].cards:turn=i
	if variant==1 and finish.size()==seats.size():
		if seats.size()==4:tribute()
		else:turn=finish[0]
	finish=[]
	return true

func tribute():
	var donors=[finish[3]]
	if finish[0]%2==finish[1]%2:donors.append(finish[2])
	turn=finish[0]
	var reds=0
	for i in donors:reds+=seats[i].cards.count(53)
	if reds==2:
		note("抗贡 · 头游先出","Tribute waived · Winner leads")
		return
	var gifts=[]
	for i in donors:
		var legal=seats[i].cards.filter(func(c):return c!=level+11)
		gifts.append([i,legal[-1]])
	gifts.sort_custom(func(a,b):return C.rank_of(a[1],1,level)>C.rank_of(b[1],1,level))
	turn=gifts[0][0]
	if gifts.size()==2 and C.rank_of(gifts[0][1],1,level)==C.rank_of(gifts[1][1],1,level):
		turn=(finish[0]+1)%4
		if gifts[0][0]!=turn:gifts.reverse()
	for j in gifts.size():
		var i=gifts[j][0]
		var to=finish[j]
		var a=gifts[j][1]
		var b=seats[to].cards[0]
		seats[i].cards.erase(a)
		seats[to].cards.erase(b)
		seats[i].cards.append(b)
		seats[to].cards.append(a)
		note(seats[i].name+" 进贡 → "+seats[to].name+" 自动还贡",seats[i].name+" pays tribute · "+seats[to].name+" returns")
	order_cards()

func end_round(i):
	phase=5
	turn=-1
	var english=""
	if variant==1:
		for j in seats.size():
			if j not in finish:finish.append(j)
		team=finish[0]%2
		winners=finish.filter(func(k):return k%2==team)
		var gain=mini(3,seats.size()-finish.find(winners[-1]))
		var win=levels[team]==14 and gain>1
		levels[team]=mini(14,levels[team]+gain)
		level=levels[team]
		result=("红队" if team==0 else "蓝队")+(" 过尖 · 获胜" if win else " 升 %d 级 · 下局打 %s"%[gain,log_rank(level-2)])
		english=("Red" if team==0 else "Blue")+(" cleared A · Victory" if win else " +%d · Next level %s"%[gain,log_rank(level-2,true)])
		if win:
			level=2
			levels=[2,2]
			finish=[]
	elif variant==5:
		winners=[i]
		for j in seats.size():
			if j==i:continue
			var pay=seats[j].cards.size()*(2 if moves[j]==0 else 1)
			seats[j].chips-=pay
			seats[i].chips+=pay
		result=seats[i].name+" 跑完了"
		english=seats[i].name+" goes out"
	else:
		var farmer_moves=0
		for j in seats.size():
			if j!=solo:farmer_moves+=moves[j]
		var spring=farmer_moves==0 or (i!=solo and moves[solo]==1)
		if spring:mult*=2
		for j in seats.size():
			var win=(i==solo)==(j==solo)
			if win:winners.append(j)
			seats[j].chips+=(seats.size()-1 if j==solo else 1)*mult*(1 if win else -1)
		result=("地主" if i==solo else "农民")+"获胜 · "+("春天 · " if spring else "")+str(mult)+" 倍"
		english=("Landlord wins" if i==solo else "Farmers win")+(" · Spring" if spring else "")+" ×"+str(mult)
	note(result,english)

func danger(i):
	return variant==5 and seats[(i+1)%seats.size()].cards.size()==1

func suggest(i,skill=1):
	return C.hint(seats[i].cards,variant,level,combo,danger(i),skill)

func auto_move(skill):
	var p=seats[turn]
	if phase==2:
		var strength=p.cards.filter(func(c):return C.rank_of(c,variant,level)>=15).size()
		var n=clampi(strength-(2 if variant==3 else 1)+randi_range(-1,1),0,3)
		return ["bid",n if n>bid else 0]
	if variant==1 and lead>=0 and turn%2==lead%2 and skill>0 and p.cards.size()>2:return ["pass",0]
	var bits=suggest(turn,skill)
	return ["play",bits] if bits else ["pass",0]

func act(i,op,n=0):
	if i<0 or turn!=i:return false
	var p=seats[i]
	if phase==2:
		if op!="bid" or n<0 or n>3 or (n>0 and n<=bid):return false
		if n>0:
			bid=n
			solo=i
		bids+=1
		p.status=str(n)+" 分" if n else "不叫"
		note_player(p,p.status,"Bid "+str(n) if n else "Pass bid")
		turn=(i+1)%seats.size()
		if bids==seats.size() or n==3:
			if solo<0:
				result="无人叫分 · 流局"
				note(result,"No bids · Void round")
				phase=5
				turn=-1
				return true
			turn=solo
			mult=bid
			phase=1
			seats[solo].cards+=kitty
			order_cards()
			for j in seats.size():seats[j].status="地主" if j==solo else "农民"
			note_player(seats[solo],"成为地主","Landlord")
		return true
	if op=="pass":
		if combo.is_empty() or (variant==5 and suggest(i)!=0):return false
		passes+=1
		p.status="不要"
		note_player(p,"不出","Pass")
		turn=nxt(i,live())
		if passes>=live().size()-int(seats[lead].active):
			var mates=live().filter(func(k):return k%2==lead%2)
			turn=lead if seats[lead].active else nxt(lead,mates if not mates.is_empty() else live())
			combo=[]
			board=[]
			lead=-1
			passes=0
		return true
	if op!="play" or n<=0 or n>=(1<<p.cards.size()):return false
	var a=C.pick(p.cards,n)
	var next_combo=C.classify(a,variant,level,combo)
	if next_combo.is_empty():return false
	if danger(i) and a.size()==1 and C.rank_of(a[0],variant,level)<C.rank_of(p.cards[-1],variant,level):return false
	if variant in [2,3] and next_combo[3]>0:mult*=2
	moves[i]+=1
	lead=i
	combo=next_combo
	board=a
	passes=0
	for c in a:p.cards.erase(c)
	played+=a
	p.status=combo[0]
	history.push_front([p.name,a])
	if history.size()>4:history.pop_back()
	note_player(p,combo[0]+" "+" ".join(a.map(func(c):return log_rank(c))),
		COMBO_EN[combo[0]]+" "+" ".join(a.map(func(c):return log_rank(c,true))))
	if p.cards.is_empty():
		p.active=false
		finish.append(i)
		p.status="第 %d 名"%finish.size()
		if variant!=1 or live().size()==1 or not live().any(func(k):return k%2==finish[0]%2):
			end_round(i)
			return true
	turn=nxt(i,live())
	return true

func view(i):
	var v=super.view(i)
	for j in seats.size():v.seats[j].count=seats[j].cards.size()
	v.merge({"level":level,"levels":levels,"combo":combo,"lead":lead,"bid":bid,"solo":solo,"mult":mult,"kitty":kitty if solo>=0 and phase!=2 else [],"history":history,"played":played,"hint":suggest(i) if turn==i and phase==1 else 0})
	return v
