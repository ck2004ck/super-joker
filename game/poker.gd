extends RefCounted

const TYPES=["高牌","一对","两对","三条","顺子","同花","葫芦","四条","同花顺"]
const STAGE=["等待开局","翻牌前","翻牌","转牌","河牌","本手结束"]
var seats=[]
var board=[]
var board_b=[]
var deck=[]
var logbook=[]
var logbook_en=[]
var phase=0
var dealer=-1
var small=-1
var big=-1
var turn=-1
var hand=0
var round_uid=""
var stakes=10
var buy=1000
var timer=30
var target=0
var step=0
var result=""
var payouts=[]
var winners=[]
var best=[]
var room=""
var cap=9

static func five(cards,short_deck=false):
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
	if short_deck and ranks==[14,9,8,7,6]:
		straight=true
		ranks=[9,8,7,6,5]
	var kind=0
	if groups[ranks[0]]==5:kind=9 # Five of a kind in two-deck Chinese poker only
	elif straight and flush: kind=8
	elif groups[ranks[0]]==4: kind=7
	elif groups[ranks[0]]==3 and ranks.size()==2: kind=6
	elif flush: kind=5
	elif straight: kind=4
	elif groups[ranks[0]]==3: kind=3
	elif groups[ranks[0]]==2: kind=2 if groups[ranks[1]]==2 else 1
	var points=11-kind if short_deck and kind in [5,6] else kind
	for i in 5: points=points*15+(ranks[i] if i<ranks.size() else 0)
	return points

static func rank7(cards,short_deck=false):
	var high=0
	var used=[]
	for i in 6:
		for j in range(i+1,7):
			var v=cards.duplicate()
			v.remove_at(j)
			v.remove_at(i)
			var val=five(v,short_deck)
			if val>high:
				high=val
				used=v
	var kind=int(high/759375)
	return [high,used,TYPES[11-kind if short_deck and kind in [5,6] else kind]]

func short_pack():
	return false

func min_players():
	return 2

func note(s,english=""):
	# Old saves only have the original text. Keep both histories aligned
	# without translating nicknames or parsing previously formatted lines.
	if logbook_en.size()!=logbook.size():logbook_en=logbook.duplicate()
	logbook.append(s)
	logbook_en.append(english if english else s)
	if logbook.size()>40:
		logbook.pop_front()
		logbook_en.pop_front()

func note_player(p,cn,en):
	note(p.name+" · "+cn,p.name+" · "+en)

static func log_rank(c,english=false):
	if c>=52:return ("SJ" if c==52 else "BJ") if english else ("小王" if c==52 else "大王")
	return "23456789TJQKA"[c%13] if english else ["2","3","4","5","6","7","8","9","10","杰克","皇后","国王","尖"][c%13]

func unique_name(requested,except_key=""):
	var base=str(requested).strip_edges().left(8)
	var candidate=base
	var num=1 if base.is_empty() else 2
	if base.is_empty():
		base="小丑"
	elif base.ends_with("号"):
		var end=base.length()-1
		var j=end
		while j>0 and base[j-1] in "0123456789０１２３４５６７８９":j-=1
		if j<end and j>0:
			# Try the requested name first, then fill gaps in its numbered family.
			base=base.left(j)
			num=1
	while candidate.is_empty() or seats.any(func(p):return p.key!=except_key and p.name.nocasecmp_to(candidate)==0):
		var suffix=str(num)+"号"
		candidate=base.left(8-suffix.length())+suffix
		num+=1
	return candidate

func sit(n,key):
	for i in seats.size():
		if seats[i].key==key:
			seats[i].online=true
			return i
	if seats.size()>=cap: return -1
	n=unique_name(n)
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

func participants():
	return range(seats.size()).filter(func(i):return seats[i].online and seats[i].ready and seats[i].chips>0)

func rotate_blinds(ids):
	dealer=nxt(dealer,ids)
	small=dealer if ids.size()==2 else nxt(dealer,ids)
	big=nxt(small,ids)

func start():
	if phase not in [0,5]:return false
	var ids=participants()
	if ids.size()<min_players() or ids.size()>22:return false
	deck=range(52).filter(func(c):return c%13>=4) if short_pack() else range(52)
	var crypt=Crypto.new()
	for i in range(deck.size()-1,0,-1):
		var r=255
		while r>=256-256%(i+1):r=crypt.generate_random_bytes(1)[0]
		var j=r%(i+1)
		var tmp=deck[j]
		deck[j]=deck[i]
		deck[i]=tmp
	board=[]
	board_b=[]
	best=[]
	payouts=[]
	winners=[]
	result=""
	hand+=1
	phase=1
	target=stakes
	step=stakes
	rotate_blinds(ids)
	for i in seats.size():
		var p=seats[i]
		p.active=i in ids
		p.ready=false
		p.bet=0
		p.total=0
		p.last=-1
		p.cards=[]
		p.erase("ante")
		p.erase("last_paid")
		p.kind=""
		p.status="等待行动" if p.active else "旁观"
	for k in 2:
		var a=dealer
		for j in ids.size():
			a=nxt(a,ids)
			seats[a].cards.append(deck.pop_back())
	post_blinds(ids)
	return true

func post_blinds(_ids):
	if small>=0:
		seats[small].status="小盲"
		put(small,int(stakes/2))
	seats[big].status="大盲"
	put(big,stakes)
	post_ante()
	note("第 %d 手 · 庄家 %s"%[hand,seats[dealer].name],"Hand %d · Dealer %s"%[hand,seats[dealer].name])
	if small>=0:note_player(seats[small],"小盲 %d"%seats[small].bet,"SB %d"%seats[small].bet)
	note_player(seats[big],"大盲 %d"%seats[big].bet,"BB %d"%seats[big].bet)
	advance(big)

func post_ante():pass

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
	var amount=" "+str(p.bet) if op!="fold" else ""
	var action={"弃牌":"Fold","跟注":"Call","过牌":"Check","下注":"Bet","加注":"Raise","全下":"All-in"}[p.status]
	note_player(p,p.status+amount,action+amount)
	advance(i)
	return true

func stop_runout():return false

func advance(i):
	while true:
		var ids=live()
		if ids.size()==1:
			settle()
			return
		var rich=ids.filter(func(j):return seats[j].chips>0)
		# When nobody can call another bet, only an actual outstanding wager counts.
		if rich.size()==1:target=ids.map(func(j):return seats[j].bet).max()
		var pending=rich.filter(func(j):return seats[j].bet<target or (rich.size()>1 and seats[j].last<0))
		if pending.size()>0:
			turn=nxt(i,pending)
			return
		if phase==4:
			settle()
			return
		if rich.size()<2 and stop_runout():return
		phase+=1
		deal_street(rich.size()<2)
		note(STAGE[phase],["","","Flop","Turn","River"][phase])
		target=0
		step=stakes
		for p in seats:
			p.bet=0
			p.last=-1
			if p.active and p.chips>0:p.status="等待行动"
		i=dealer

func deal_street(_all_in):
	deck.pop_back()
	for k in (3 if phase==2 else 1):board.append(deck.pop_back())

# Antes belong to the main pot, never to an unmatched blind refund.
func split_pots(ids,refund=false):
	var levels=[]
	var chips=[]
	var dead=0
	for p in seats:
		var n=p.total-p.get("ante",0)
		dead+=p.get("ante",0)
		chips.append(n)
		if n>0 and n not in levels:levels.append(n)
	levels.sort()
	var prev=0
	var pots=[]
	for level in levels:
		var paid=range(seats.size()).filter(func(i):return chips[i]>=level)
		var amount=(level-prev)*paid.size()
		prev=level
		if paid.size()==1:
			if refund:
				var payer=seats[paid[0]]
				payer.chips+=amount
				note_player(payer,"退回 %d"%amount,"Refund %d"%amount)
			continue
		var eligible=paid.filter(func(i):return i in ids)
		if eligible.is_empty():eligible=ids
		if pots and pots[-1].eligible==eligible:pots[-1].amount+=amount
		else:pots.append({"eligible":eligible,"amount":amount})
	if dead:
		if pots.is_empty():pots.append({"eligible":ids,"amount":dead})
		else:pots[0].amount+=dead
	return pots

func settle():
	turn=-1
	phase=5
	var ids=live()
	var awards={}
	var pots=split_pots(ids,true)
	var twice=ids.size()>1 and board_b.size()==5
	award_board(board,ids,pots,awards,1 if twice else 0)
	if twice:award_board(board_b,ids,pots,awards,2)
	winners=awards.keys()
	result="  ".join(winners.map(func(i):return "%s  +%d"%[seats[i].name,awards[i]]))
	for p in seats:
		p.last_paid=p.total
		p.bet=0
		p.total=0
	target=0

func award_board(cards,ids,pots,awards,run):
	var scores={}
	for i in ids:
		scores[i]=rank7(cards+seats[i].cards,short_pack()) if ids.size()>1 else [1,[],"胜出"]
		seats[i].kind=(seats[i].kind+"/" if run==2 else "")+scores[i][2]
	if run:note("第 %d 组公共牌"%run,"Board %d"%run)
	for num in pots.size():
		var pot=pots[num]
		var cnt=pot.amount if not run else int((pot.amount+int(run==1))/2)
		if not cnt:continue
		var win=[]
		var high=0
		for i in pot.eligible:
			if scores[i][0]>high:
				high=scores[i][0]
				win=[]
			if scores[i][0]==high:win.append(i)
		if best.is_empty():best=scores[win[0]][1]
		var pos=dealer
		for j in win.size():
			pos=nxt(pos,win)
			var share=int(cnt/win.size())+int(j<cnt%win.size())
			payouts.append({"seat":pos,"amount":share,"pool":num,"run":run})
			seats[pos].chips+=share
			awards[pos]=awards.get(pos,0)+share
			var payout=" %d · "%cnt+seats[pos].name+" +"+str(share)
			note(("主池" if num==0 else "边池"+str(num))+payout,("Main pot" if num==0 else "Side pot "+str(num))+payout)

func view(i):
	var copy=seats.duplicate(true)
	var pot=0
	var show=phase==5 and live().size()>1
	for j in copy.size():
		var p=copy[j]
		p.erase("key")
		pot+=p.total
		if j!=i and not (show and p.active):p.cards=[]
	return {"payouts":payouts.duplicate(true),"me":i,"room":room,"seats":copy,"board":board.duplicate(),"phase":phase,"dealer":dealer,"turn":turn,"hand":hand,
		"log":logbook.duplicate(),"log_en":(logbook_en if logbook_en.size()==logbook.size() else logbook).duplicate(),
		"pot":pot,"target":target,"min":minimum(),"raise":turn==i and i>=0 and can_raise(i),"result":result,"best":best,"winners":winners,"bb":stakes,"buy":buy,"timer":timer,"cap":cap}
