extends "res://poker.gd"
const C=preload("res://combo.gd")
var variant=7
var rows=[]
var scores=[]
var specials=[]
var proposal=0

static func front3(a):
	var ranks=a.map(func(c):return int(c)%13+2)
	ranks.sort()
	var x=ranks[0]
	var y=ranks[1]
	var z=ranks[2]
	if x==z:return (3*15+y)*50625
	if x==y or y==z:return ((15+y)*15+(z if x==y else x))*3375
	return (z*225+y*15+x)*225

static func split_rows(cards,bits):
	if bits<=0 or bits>=1<<26:return []
	var front=bits&8191
	var middle=bits>>13
	if front&middle:return []
	var a=C.pick(cards,front)
	var b=C.pick(cards,middle)
	if a.size()!=3 or b.size()!=5:return []
	return [a,b,C.pick(cards,8191^(front|middle))]

static func evaluate(a):
	if a.size()!=3:return []
	var points=[front3(a[0]),five(a[1]),five(a[2])]
	return points if points[0]<=points[1] and points[1]<=points[2] else []

static func special(cards,sets):
	var ranks={}
	for c in cards:ranks[c%13]=ranks.get(c%13,0)+1
	if ranks.size()==13:return 13
	if ranks.values().count(2)==6:return 6
	if sets.all(func(a):return a.all(func(c):return int(c/13)==int(a[0]/13))):return 3
	return 0

static func suggest(cards,tries):
	var indices=range(13)
	var best_mask=0
	var best_score=-1
	for k in tries:
		indices.shuffle()
		var front=0
		var mid=0
		for i in 3:front|=1<<indices[i]
		for i in range(3,8):mid|=1<<indices[i]
		var a=split_rows(cards,front|(mid<<13))
		var b=five(a[1])
		var c=five(a[2])
		if b>c:mid=8191^(front|mid)
		var f=front3(a[0])
		if f>mini(b,c):continue
		var val=f*2+mini(b,c)*2+maxi(b,c)
		if val>best_score:
			best_score=val
			best_mask=front|(mid<<13)
	if best_mask==0:
		for front in 8192:
			if C.pick(cards,front).size()!=3:continue
			var rem=C.pick(cards,8191^front)
			var mid=C.mask_of(cards,rem.slice(0,5))
			if five(rem.slice(0,5))>five(rem.slice(5)):mid=8191^(front|mid)
			if not evaluate(split_rows(cards,front|(mid<<13))).is_empty():return front|(mid<<13)
	return best_mask

func start():
	if seats.size()<2 or seats.size()>8 or seats.any(func(s):return not s.ready or not s.online):return false
	deck=range(52)
	if seats.size()>4:deck+=range(52)
	deck.shuffle()
	rows=[]
	scores=[]
	specials=[]
	result=""
	winners=[]
	phase=1
	hand+=1
	turn=0
	for p in seats:
		p.cards=[]
		for j in 13:p.cards.append(deck.pop_back())
		p.cards.sort_custom(func(a,b):return a%13<b%13)
		p.ready=false
		p.active=true
		p.status="摆牌中"
	proposal=suggest(seats[0].cards,200)
	return true

func auto_move(skill):
	return ["arrange",proposal if skill==1 else suggest(seats[turn].cards,[20,200,500,900][skill])]

func act(i,op,n=0):
	if i!=turn or i<0 or op!="arrange":return false
	var a=split_rows(seats[i].cards,n)
	var values=evaluate(a)
	if values.is_empty():return false
	rows.append(a)
	scores.append(values)
	specials.append(special(seats[i].cards,a))
	seats[i].status="已摆好"
	turn+=1
	if turn<seats.size():
		proposal=suggest(seats[turn].cards,200)
		return true
	phase=5
	turn=-1
	var change=[]
	for j in seats.size():
		var sum=0
		for k in seats.size():
			if k==j:continue
			if specials[j] or specials[k]:
				sum+=signi(specials[j]-specials[k])*maxi(specials[j],specials[k])
			else:
				var delta=0
				for lane in 3:delta+=signi(scores[j][lane]-scores[k][lane])
				sum+=delta*(2 if absi(delta)==3 else 1)
		change.append(sum)
		seats[j].chips+=sum
		seats[j].status={0:"",13:"一条龙",6:"六对半",3:"三同花"}[specials[j]]+"%+d"%sum
		var special_en={0:"",13:"Dragon ",6:"Six pairs ",3:"Three flushes "}[specials[j]]
		note_player(seats[j],"结算 "+seats[j].status,"Net "+special_en+"%+d"%sum)
	for j in seats.size():
		if change[j]==change.max():winners.append(j)
	result=" / ".join(winners.map(func(j):return seats[j].name))+"  %+d"%change.max()
	return true

func view(i):
	var v=super.view(i)
	v.proposal=proposal if turn==i else 0
	v.rows=rows if phase==5 else []
	return v
