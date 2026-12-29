extends RefCounted
# QR Version 1-L, byte mode, mask 0. Only IPv4 literals.
static func product(a,b):
	var s=0
	while b:
		if b&1:s^=a
		b>>=1
		a<<=1
		if a>255:a^=0x11d
	return s

static func encode(ip):
	assert(ip.is_valid_ip_address() and ip.length()<=15)
	var data=[64+(ip.length()>>4)]
	var prev=ip.length()
	for b in ip.to_ascii_buffer():
		data.append((prev&15)*16+(b>>4))
		prev=b
	data.append((prev&15)*16)
	var pad=236
	while data.size()<19:
		data.append(pad)
		pad=253-pad
	var parity=[0,0,0,0,0,0,0]
	var gen=[127,122,154,164,11,68,117]
	for b in data:
		var c=b^parity.pop_front()
		parity.append(0)
		for j in 7:parity[j]^=product(c,gen[j])
	data.append_array(parity)
	var m=[]
	for j in 21:
		var row=[]
		row.resize(21)
		m.append(row)
	for pt in [Vector2i(3,3),Vector2i(17,3),Vector2i(3,17)]:
		for y in 21:
			for x in 21:
				var r=maxi(absi(x-pt.x),absi(y-pt.y))
				if r<=4:m[y][x]=r!=4 and r!=2
	for k in range(8,13):
		m[6][k]=k%2==0
		m[k][6]=k%2==0
	for i in 15:
		var b=bool(0x77c4&(1<<i))
		if i<8:
			m[i if i<6 else i+1][8]=b
			m[8][20-i]=b
		else:
			m[8][7 if i==8 else 14-i]=b
			m[i+6][8]=b
	m[13][8]=true
	var index=0
	var up=true
	for r in [20,18,16,14,12,10,8,5,3,1]:
		for j in 21:
			var y=20-j if up else j
			for x in [r,r-1]:
				if m[y][x]!=null:continue
				m[y][x]=bool(data[index>>3]&(128>>(index%8)))!=((x+y)%2==0)
				index+=1
		up=not up
	return m
