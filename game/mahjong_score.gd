extends RefCounted
const R=preload("res://mahjong_rules.gd")
const ORPHANS=[0,8,9,17,18,26,27,28,29,30,31,32,33]

# Runs are represented by their first tile; a negative value encodes a triplet.
# Anchor on the lowest natural tile. A wild can also fill a gap to its left.
static func split(a,w,parts,out):
	if a.is_empty():
		if w%3==0:out.append(parts+([-1] if w==3 else []))
		return
	var c=a[0]
	var n=mini(3,a.count(c))
	if n+w>=3:split(a.slice(n),w+n-3,parts+[-1-c],out)
	if c>=27:return
	for low in range(maxi(c-w,int(c/9)*9),c+1):
		if low%9>6:continue
		var b=a.duplicate()
		var left=w
		for t in range(low,low+3):
			if t in b:b.erase(t)
			else:left-=1
		if left>=0:split(b,left,parts+[low],out)

static func hands(a,w):
	var out=[]
	for j in a.size():
		var c=a[j]
		if j and c==a[j-1]:continue
		var n=mini(a.count(c),2)
		if n+w<2:continue
		var b=a.duplicate()
		for k in n:b.erase(c)
		split(b,w+n-2,[c],out)
	if w>=2:split(a,w-2,[33],out)
	return out

static func score(cards,lack,sets,id,draw=false,flowers=0,last=-1,seat=0,round_wind=0,kong_draw=false):
	if cards.size()+3*sets.size()!=14:return []
	if id in [R.RED,R.HANGZHOU] and not draw:return []
	var wild=R.wild(id)
	var full=cards.map(func(t):return int(t))
	var a=full.filter(func(t):return t!=wild)
	var w=full.size()-a.size()
	var fixed=[]
	var kongs=0
	var open=false
	for m in sets:
		var c=int(m[0])
		var n=int(m[1])
		if n not in [0,3,4] or (not n and (not R.chow(id) or c>=27 or c%9>6)):return []
		if n==4:kongs+=1
		if m.size()<3 or not m[2]:open=true
		fixed.append(c if not n else -1-c)
		for j in (n if n else 3):
			var t=c if n else c+j
			if t==wild:return []
			full.append(t)
	var kinds=R.kinds(id)
	var counts={}
	var suits=[]
	var honors=false
	for t in full:
		if t not in kinds or int(t/9)==lack:return []
		counts[t]=counts.get(t,0)+1
		if counts[t]>4:return []
		if t>=27:honors=true
		elif int(t/9) not in suits:suits.append(int(t/9))
	if id==R.RED and w==4:return ["四红中",8,"Four reds"]
	a.sort()
	var odd=0
	for t in counts:
		if t!=wild:odd+=counts[t]%2
	var pairs=sets.is_empty() and id not in [R.CHICKEN,R.HARBIN] and odd<=w
	var orphan=sets.is_empty() and id in [R.MCR,R.CHICKEN] and ORPHANS.all(func(t):return t in a) and a.all(func(t):return t in ORPHANS)
	var choices=hands(a,w)
	if choices.is_empty() and not pairs and not orphan:return []
	if id==R.CLASSIC:return ["平胡",1,"Plain"]
	var flush=suits.size()==1 and not honors
	var half=suits.size()==1 and honors
	var trips=choices.any(func(h):return (h.slice(1)+fixed).all(func(x):return x<0))
	var runs=choices.any(func(h):return (h.slice(1)+fixed).all(func(x):return x>=0))
	if id==R.MCR:return mcr(full,choices,fixed,open,pairs,orphan,flush,half,draw,flowers,kongs,seat,round_wind)
	if id==R.NANJING:return nanjing(sets,open,flowers,pairs,trips,flush,half,counts,choices,last,suits.size(),kong_draw)
	if id==R.HARBIN:
		if not open or sets.size()==4 or suits.size()<2 or not full.any(func(t):return t==31 or t%9 in [0,8]):return []
		if not choices.any(func(h):
			var groups=h.slice(1)+fixed
			return groups.any(func(x):return x>=0) and (h[0]==31 or groups.any(func(x):return x<0))
		):return []
		return ["开门胡",1,"Open hand"]
	if id==R.CHICKEN:
		if orphan:return ["十三幺",64,"Orphans"]
		if flush:return ["清一色",8,"Full flush"]
		if trips:return ["碰碰胡",4,"All trips"]
		if half:return ["混一色",4,"Half flush"]
		return ["平胡",2,"All runs"] if runs else ["鸡胡",1,"Chicken"]
	if id==R.CHANGSHA and not (pairs or flush or trips or choices.any(func(h):return h[0]%9 in [1,4,7])):return []
	var labels=[]
	var en=[]
	var doubles=0
	if id in [R.RED,R.HANGZHOU]:
		if id==R.RED and not w:
			labels.append("无中")
			en.append("No reds")
		if id==R.HANGZHOU and w and last in full:
			var rest=cards.duplicate()
			rest.erase(last)
			if wild in rest:
				rest.erase(wild)
				var tail=[]
				var plain=rest.filter(func(t):return t!=wild)
				plain.sort()
				split(plain,rest.size()-plain.size(),[],tail)
				if tail:
					labels.append("爆头")
					en.append("Wild pair")
	else:
		if flush:
			labels.append("清一色")
			en.append("Full flush")
		if kongs:
			labels.append("杠×"+str(kongs))
			en.append("Kong x"+str(kongs))
			doubles=kongs-1
	if pairs:
		labels.append("七对")
		en.append("Seven pairs")
	elif trips and wild<0:
		labels.append("碰碰胡")
		en.append("All trips")
	return [" · ".join(labels) if labels else "平胡",mini(16,1<<(labels.size()+doubles))," · ".join(en) if en else "Plain"]

static func nanjing(sets,open,flowers,pairs,trips,flush,half,counts,choices,last,suit_count,kong_draw):
	var bonus=0
	var names=[]
	var soft=0
	for m in sets:
		var hidden=m.size()>2 and m[2]
		if m[1]==4:soft+=(2 if hidden else 1)*(2 if m[0]>=27 else 1)
		elif m[0]>=27:soft+=1
	if suit_count==2:soft+=1
	if not pairs and choices.any(func(h):return h[0]>=27):soft+=1
	if last>=0 and not pairs:
		# Single, closed and edge waits are alternatives, not stackable.
		if choices.any(func(h):
			if h[0]==last:return true
			for c in h.slice(1):
				if c<0:continue
				if last==c+1 or (c%9==0 and last==c+2) or (c%9==6 and last==c):return true
			return false
		):soft+=1
	if flowers==0:
		names.append("无花果")
		bonus+=40
	if kong_draw:
		names.append("杠后开花")
		bonus+=60
	if pairs:
		var roots=counts.values().count(4)
		names.append("豪华七对" if roots else "七对")
		bonus+=80+roots*40
	if flush or half:
		names.append("清一色" if flush else "混一色")
		bonus+=60 if flush else 40
	if trips and not pairs:
		names.append("对对胡")
		bonus+=40
	if sets.size()==4 and sets.all(func(m):return m.size()<3 or not m[2]):
		names.append("全球独钓")
		bonus+=60
	if not open and not pairs:
		names.append("门清")
		bonus+=20
	if not bonus and flowers<4:return []
	if not names:names.append("小胡")
	names.append("硬花%d 软花%d"%[flowers,soft])
	return [" · ".join(names),20+bonus+2*(flowers+soft+(10 if flowers==0 else 0)),"Nanjing · bonus %d · flowers %d + %d"%[bonus,flowers,soft]]

# Evaluate each decomposition independently so mutually exclusive alternatives
# never stack. This training table deliberately uses a subset of MCR patterns.
static func mcr(full,choices,fixed,open,pairs,orphan,flush,half,draw,flowers,kongs,seat,round_wind):
	var best=[]
	if orphan:choices=[[0]]
	elif pairs:choices.append([])
	for h in choices:
		var fan={}
		var groups=h.slice(1)+fixed if h else []
		var runs=groups.filter(func(x):return x>=0)
		var trips=groups.filter(func(x):return x<0).map(func(x):return -x-1)
		var winds=trips.filter(func(x):return x in range(27,31)).size()
		var dragons=trips.filter(func(x):return x>=31).size()
		if orphan:fan["十三幺"]=88
		else:
			if not h:fan["七对"]=24
			if winds==4:fan["大四喜"]=88
			elif winds==3 and h[0] in range(27,31):fan["小四喜"]=64
			else:
				if winds==3:fan["三风刻"]=12
				if 27+seat in trips:fan["门风刻"]=2
				if 27+round_wind in trips:fan["圈风刻"]=2
			if dragons==3:fan["大三元"]=88
			elif dragons==2 and h[0]>=31:fan["小三元"]=64
			elif dragons==2:fan["双箭刻"]=6
			elif dragons==1:fan["箭刻"]=2
			if kongs==4:fan["四杠"]=88
			elif kongs==3:fan["三杠"]=32
			var honors=full.all(func(t):return t>=27)
			var terminals=full.all(func(t):return t<27 and t%9 in [0,8])
			if honors:fan["字一色"]=64
			elif terminals:fan["清幺九"]=64
			elif full.all(func(t):return t>=27 or t%9 in [0,8]):fan["混幺九"]=32
			elif trips.size()==4 and winds!=4 and kongs!=4:fan["碰碰和"]=6
			if full.all(func(t):return t in [19,20,21,23,25,32]):fan["绿一色"]=88
			if flush:fan["清一色"]=24
			elif half:fan["混一色"]=6
			if full.all(func(t):return t<27 and t%9 not in [0,8]):fan["断幺"]=2
			if runs.size()==4 and h[0]<27:fan["平和"]=2
			for t in runs:
				if runs.count(t)==4:fan["一色四同顺"]=48
				elif runs.count(t)==3:fan["一色三同顺"]=24
				if t%9==0 and t+3 in runs and t+6 in runs:fan["清龙"]=16
				if t<9 and t+9 in runs and t+18 in runs:fan["三色三同顺"]=8
			for t in trips:
				if t<9 and t+9 in trips and t+18 in trips:fan["三同刻"]=16
			for s in 3:
				for t in 3:
					if s==t:continue
					var u=3-s-t
					if 9*s in runs and 9*t+3 in runs and 9*u+6 in runs:fan["花龙"]=8
					for n in 5:
						if 9*s+n in runs and 9*t+n+1 in runs and 9*u+n+2 in runs:fan["三色三步高"]=6
			if h and not open:fan["不求人" if draw else "门前清"]=4 if draw else 2
		if draw and not fan.has("不求人"):fan["自摸"]=1
		var points=fan.values().reduce(func(a,b):return a+b,0)
		if points<8 or (best and points+flowers<=best[1]):continue
		if flowers:fan["花"]=flowers
		var labels=fan.keys().map(func(k):return k+str(fan[k]))
		best=[" · ".join(labels),points+flowers,"Fan %d + flowers %d"%[points,flowers]]
	return best
