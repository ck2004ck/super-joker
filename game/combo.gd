extends RefCounted
# Rank 15 is a high two, 16 the current level, 17/18 the jokers.
static func rank_of(c,mode,level):
	if c>=52:return c-35
	var r=int(c)%13+2
	if mode==1:return 16 if r==level else r
	return 15 if r==2 else r

static func value(c,mode,level):
	return int(c)%13+2 if mode==1 and c<52 else rank_of(c,mode,level)

static func high(r,mode,level):
	return 16 if mode==1 and r==level else r

static func plain(ranks,mode,level,flush):
	var counts={}
	for r in ranks:counts[r]=counts.get(r,0)+1
	var n=ranks.size()
	var keys=counts.keys()
	keys.sort()
	var r=keys[0]
	var power=high(r,mode,level)
	var gd=mode==1
	if keys.size()==1:
		if n<=3 and (r<17 or n<3 or mode==3):
			return [["单张","对子","三张"][n-1],power,n,0]
		if n>=4 and r<17:return ["炸弹",power,n,n*2]
	if r==17 and ((n==4 and counts[17]==2) or (mode==2 and n==2)):
		return ["王炸",99,n,50]
	if mode==3 and n==3 and r==17:return ["三王",99,n,11]
	if keys.size()==2 and 3 in counts.values():
		var main=counts.find_key(3)
		if n==5 and counts.values().has(2):return ["三带二",high(main,mode,level),n,0]
		if n==4 and mode in [2,5]:return ["三带一",main,n,0]
	if mode==5 and n==5 and 3 in counts.values():return ["三带二",counts.find_key(3),n,0]
	if mode==2 and counts.values().has(4):
		if n==6:return ["四带二",counts.find_key(4),n,0]
		if n==8 and counts.values().count(2)==2:return ["四带两对",counts.find_key(4),n,0]
	if not gd and mode!=3:
		var trip=keys.filter(func(k):return counts[k]==3 and k<15)
		var m=trip.size()
		if m>=2 and trip.max()-trip.min()==m-1:
			if n==4*m:return ["飞机带单",trip.max(),n,0]
			if n==5*m and counts.values().count(2)==m:return ["飞机带对",trip.max(),n,0]
	if keys.max()>14 or counts.values().min()!=counts.values().max():return []
	var top=keys.max()
	if top-r!=keys.size()-1:
		if not gd or top!=14 or r!=2 or keys[-2]!=keys.size():return []
		top=keys[-2]
	match counts[r]:
		1:
			if (gd and n==5) or (not gd and n>=5):
				return ["同花顺",top,n,11] if gd and flush else ["顺子",top,n,0]
		2:
			if (gd and n==6) or (not gd and n>=(4 if mode==5 else 6)):return ["连对",top,n,0]
		3:
			if (gd and n==6) or (not gd and n>=6):return ["钢板" if gd else "飞机",top,n,0]
	return []

static func beats(a,b):
	if a.is_empty():return false
	if b.is_empty():return true
	if a[3]!=b[3]:return a[3]>b[3]
	return a[0]==b[0] and a[2]==b[2] and a[1]>b[1]

static func classify(cards,mode,level,prev=[]):
	if cards.is_empty():return []
	var ranks=[]
	var wild=0
	var suits={}
	for c in cards:
		if mode==1 and c==level+11:
			wild+=1
		else:
			ranks.append(value(c,mode,level))
			suits[int(c/13)]=true
	var best=[]
	for x in (range(2,15) if wild>0 and not ranks.is_empty() else [level]):
		for y in (range(x,15) if wild>1 and not ranks.is_empty() else [level]):
			var a=plain(ranks+[x,y].slice(0,wild),mode,level,suits.size()==1)
			if beats(a,prev) and beats(a,best):best=a
	return best

static func mask_of(cards,wanted):
	var bits=0
	var rest=wanted.duplicate()
	for j in cards.size():
		if cards[j] in rest:
			bits|=1<<j
			rest.erase(cards[j])
	return bits if rest.is_empty() else 0

static func pick(cards,bits):
	var a=[]
	for j in cards.size():
		if bits&(1<<j):a.append(cards[j])
	return a

# Build suggestions only from the acting hand and public information.
static func hint(cards,mode,level,prev,danger=false,skill=1):
	var groups={}
	for c in cards:
		var r=value(c,mode,level)
		if not groups.has(r):groups[r]=[]
		groups[r].append(c)
	var keys=groups.keys()
	keys.sort_custom(func(a,b):return high(a,mode,level)<high(b,mode,level))
	var tries=[]
	if not classify(cards,mode,level,prev).is_empty():return (1<<cards.size())-1
	var wild=groups.get(level,[]).filter(func(c):return c==level+11) if mode==1 else []
	var want="" if prev.is_empty() else prev[0]
	var length=0 if prev.is_empty() else int(prev[2])
	if want in ["飞机带单","飞机带对"]:
		var pairs=want=="飞机带对"
		var span=int(length/(5 if pairs else 4))
		for low in range(3,16-span):
			var plane=[]
			for k in range(low,low+span):
				if groups.get(k,[]).size()<3:break
				plane+=groups[k].slice(0,3)
			if plane.size()!=3*span:continue
			for k in keys:
				if k>=low and k<low+span:continue
				var chunk=groups[k]
				if pairs and chunk.size()<2:continue
				plane+=chunk.slice(0,2 if pairs else mini(chunk.size(),length-plane.size()))
				if plane.size()==length:break
			if plane.size()==length:tries.append(plane)
	if want in ["四带二","四带两对"]:
		for k in keys:
			if groups[k].size()!=4:continue
			var set4=groups[k].duplicate()
			for f in keys:
				if f==k or (length==8 and groups[f].size()<2):continue
				set4+=groups[f].slice(0,2 if length==8 else mini(groups[f].size(),length-set4.size()))
				if set4.size()==length:break
			if set4.size()==length:tries.append(set4)
	if skill>0 or want!="":
		for copies in [3,2,1]:
			var size=[0,5,3,2][copies]
			if mode==5 and copies==2:size=2
			if want!="" and want not in ["顺子","连对","钢板","飞机","同花顺"]:continue
			if want!="" and length%copies!=0:continue
			var span=size if want=="" else int(length/copies)
			if span<size:continue
			for low in range(1 if mode==1 else 3,16-span):
				var a=[]
				var unused=wild.duplicate()
				for j in span:
					var k=14 if low+j==1 else low+j
					var chunk=groups.get(k,[]).filter(func(c):return c not in wild).slice(0,copies)
					while chunk.size()<copies and not unused.is_empty():chunk.append(unused.pop_back())
					if chunk.size()!=copies:break
					a+=chunk
				if a.size()==span*copies:tries.append(a)
		for k in keys:
			if groups[k].size()<3:continue
			for f in keys:
				if f==k:continue
				for w in [2,1]:
					if groups[f].size()>=w and (want=="" or length==3+w):tries.append(groups[k].slice(0,3)+groups[f].slice(0,w))
		if mode==5 and (want=="" or want=="三带二"):
			for k in keys:
				if groups[k].size()>=3:
					tries.append(groups[k].slice(0,3)+cards.filter(func(c):return value(c,mode,level)!=k).slice(0,2))
	for copies in [3,2,1]:
		if want!="" and length!=copies:continue
		var order=keys.duplicate()
		if danger and copies==1:order.reverse()
		for k in order:
			var a=groups[k].slice(0,copies)
			if a.size()==copies:tries.append(a)
			elif k!=level and k<17 and copies-a.size()<=wild.size():tries.append(a+wild.slice(0,copies-a.size()))
	for a in tries:
		if danger and a.size()==1 and rank_of(a[0],mode,level)!=rank_of(cards[-1],mode,level):continue
		if not classify(a,mode,level,prev).is_empty():return mask_of(cards,a)
	if mode==1:
		# A straight flush can beat a non-run (including a 4/5-card bomb).
		for suit in 4:
			for low in range(1,11):
				var run=[]
				var rest=wild.duplicate()
				for j in 5:
					var r=14 if low+j==1 else low+j
					var c=suit*13+r-2
					if c in cards and c not in wild:run.append(c)
					elif rest:run.append(rest.pop_back())
					else:break
				if run.size()==5 and classify(run,mode,level,prev):return mask_of(cards,run)
	for n in range(4,11):
		for k in keys:
			var a=groups[k].slice(0,n)
			if k!=level and a.size()<n:a+=wild.slice(0,n-a.size())
			if a.size()==n and not classify(a,mode,level,prev).is_empty():return mask_of(cards,a)
	var kings=groups.get(17,[])+groups.get(18,[])
	if not classify(kings,mode,level,prev).is_empty():return mask_of(cards,kings)
	return 0
