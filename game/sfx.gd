extends Node
# Original, non-musical Foley. Generate each short sample once, with a private
# random stream so changing sound preferences never changes game decisions.
const RATE=24000
const GROUP={"slide":"chips","select":"cards","lift":"table","dice":"table","shuffle":"cards","push":"chips","victory":"alerts","out":"alerts","pong":"table","kong":"table","hu":"table","threat":"table","click":"ui","deal":"cards","flip":"cards","fold":"cards","check":"table","call":"chips","raise":"chips","allin":"chips","award":"chips","move":"table","capture":"table","tile":"table","turn":"alerts","tick":"alerts"}
const DEFAULTS={"volume":3,"ui":2,"cards":3,"chips":3,"table":3,"alerts":2}
const SAMPLES=["raise","click","deal","raise","tile","turn"]
var cache={}
var voices=[]
var rng=RandomNumberGenerator.new()
var last_second=-1
var muted=false
var levels=DEFAULTS.duplicate()
var recent=[]
var touch=preload("res://haptics.gd").new()
var focused=true
var paused=false
var last_pick=-1000
var last_hover=-1000
var feedback_id=0
var warmer=Thread.new()
var cancel_warmup=Semaphore.new()

func _ready():
	rng.seed=819271
	for key in ["slide","select","click","lift"]:cache[key]=synth(key)
	for i in 8:
		var player=AudioStreamPlayer.new()
		add_child(player)
		voices.append(player)
	# Keep the first menu tap instant. Synthesize the rest off the game
	# thread while the player selects a table, prioritizing opening cues.
	if DisplayServer.get_name()!="headless" and OS.get_name()!="Web":
		var keys=["deal","turn","shuffle","raise","call","move","tile","flip"]
		for key in GROUP:
			if not cache.has(key) and key not in keys:keys.append(key)
		warmer.start(_warm.bind(keys,cancel_warmup))

func _warm(keys,cancel):
	for key in keys:
		if cancel.try_wait():return
		_install.call_deferred(key,pcm_bytes(key))
	_finish_warmup.call_deferred()

func _install(key,bytes):
	# A very quick start may have filled this entry on demand already.
	if not cache.has(key):cache[key]=wave(bytes)

func _finish_warmup():
	if warmer.is_started():warmer.wait_to_finish()

func _exit_tree():
	cancel_warmup.post()
	_finish_warmup()

static func synth(key):
	return wave(pcm_bytes(key))

static func pcm_bytes(key):
	var noise=RandomNumberGenerator.new()
	noise.seed=key.hash()
	var length={"dice":0.47,"shuffle":0.35,"push":0.25,"victory":0.44,"out":0.28,"pong":0.17,"kong":0.21,"hu":0.34,"threat":0.24,"deal":0.104,"fold":0.14,"flip":0.13,"raise":0.22,"call":0.135,"allin":0.305,"award":0.41,"turn":0.17,"capture":0.15}.get(key,0.095)
	if key in ["slide","select","lift"]:length=0.061
	var pcm=PackedFloat32Array()
	pcm.resize(int(length*RATE))
	# A filtered paper scrape with a soft felt impact at the end.
	if key in ["deal","fold","flip","shuffle"]:
		var low=0.0
		var slow=0.0
		for i in pcm.size():
			var x=float(i)/pcm.size()
			var t=x*length
			var white=noise.randf_range(-1,1)
			low+=0.68*(white-low)
			slow+=0.25*(low-slow)
			var edge=sin(PI*x)
			pcm[i]=(low-slow)*edge*edge*(0.58 if key=="fold" else 0.79)
			if key=="shuffle":pcm[i]*=0.2+0.8*pow(absf(sin(PI*14*x)),4)
			if key=="flip":pcm[i]+=0.24*sin(TAU*t*(880-3300*t))*edge*exp(-24*t)
		impact(pcm,length*0.74,310,0.38,0.009,noise)
	elif key=="slide":
		impact(pcm,0,1740,0.57,0.008,noise)
		impact(pcm,0.002,510,0.34,0.009,noise)
	elif key in ["select","lift"]:
		var piece=key=="lift"
		impact(pcm,0,880 if piece else 1220,0.39,0.008,noise)
		impact(pcm,0.004,370 if piece else 620,0.29,0.009,noise)
		if not piece:
			var paper=0.0
			for i in pcm.size():
				var x=float(i)/pcm.size()
				var white=noise.randf_range(-1,1)
				paper+=0.42*(white-paper)
				pcm[i]+=(white-paper)*sin(PI*x)*exp(-3*x)*0.46
	elif key=="dice":
		# Two staggered ivory clacks per landing, quieter at each rebound.
		for at in [0.0,0.067,0.22,0.287,0.38,0.447]:
			var amp=0.55-at*0.86
			impact(pcm,at,noise.randf_range(1020,1380),amp,0.011,noise)
			impact(pcm,at+0.004,noise.randf_range(420,620),amp*0.7,0.014,noise)
	elif key in ["pong","kong","hu","threat","victory","out"]:
		var spec={"pong":[3,980],"kong":[4,740],"hu":[6,1040],"threat":[2,395],"victory":[9,1710],"out":[3,205]}[key]
		for j in spec[0]:
			var at=0.002+j*(length-0.09)/spec[0]
			var hz=spec[1]*noise.randf_range(0.92,1.12)
			impact(pcm,at,hz,0.52,0.021,noise)
			impact(pcm,at+0.004,hz*0.48,0.3,0.03,noise)
	elif key in ["raise","call","allin","award","push"]:
		var hits={"push":7,"call":2,"raise":5,"allin":8,"award":12}[key]
		for j in hits:
			var offset=j*(0.019 if key=="push" else 0.026)+noise.randf_range(0,0.009)
			impact(pcm,offset,noise.randf_range(1350,2150),0.51-0.17*j/hits,0.014,noise)
			impact(pcm,offset+0.003,noise.randf_range(340,480),0.27,0.011,noise)
	else:
		var hz={"check":285,"click":710,"move":355,"capture":450,"tile":950,"turn":1120,"tick":810}[key]
		impact(pcm,0.001,hz,0.64,0.036 if key=="turn" else 0.012,noise)
		if key in ["check","capture","tile"]:impact(pcm,0.044,hz*1.21,0.49,0.014,noise)
	var bytes=PackedByteArray()
	bytes.resize(2*pcm.size())
	for i in pcm.size():
		var fade=minf(1.0,(pcm.size()-i)/160.0)
		bytes.encode_s16(i*2,roundi(clampf(pcm[i]*fade,-0.98,0.98)*31000))
	return bytes

static func wave(bytes):
	var wav=AudioStreamWAV.new()
	wav.mix_rate=RATE
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.data=bytes
	return wav

static func impact(pcm,offset,hz,amp,decay,noise):
	var start=int(offset*RATE)
	for i in range(start,mini(pcm.size(),start+int(decay*6*RATE))):
		var t=(i-start)/float(RATE)
		var phase=TAU*hz*t
		var body=0.59*sin(phase)+0.26*sin(phase*1.78)+0.15*sin(phase*2.23)
		var snap=noise.randf_range(-0.55,0.55)*exp(-420*t)
		pcm[i]+=(body+snap)*amp*minf(1,t*3400)*exp(-t/decay)

func configure(cfg,off):
	muted=off
	touch.level=touch.setting(cfg.get("buzz",false))
	for k in levels:
		levels[k]=clampi(int(cfg.get(k if k=="volume" else "sfx_"+k,DEFAULTS[k])),0,4)
	for player in voices:
		if muted or not levels.volume or not levels[player.get_meta("group","volume")]:player.stop()

func play(key,pitch=0.0,gain=1.0):
	if not focused or paused:return
	feedback_id+=1
	var group=GROUP[key]
	if muted or not levels.volume or not levels[group]:return
	recent.append(key)
	if recent.size()>16:recent.pop_front()
	if DisplayServer.get_name()=="headless":return
	if not cache.has(key):cache[key]=synth(key)
	var player=voices.pop_front()
	voices.append(player)
	player.set_meta("group",group)
	player.stream=cache[key]
	player.volume_db=linear_to_db(gain*0.67*levels.volume*levels[group]/16.0)
	player.pitch_scale=pitch if pitch>0 else rng.randf_range(0.96,1.04)
	player.play()

func pulse(key,strength=1.0):
	if focused and not paused:touch.pulse(key,strength)

func paired(sound,cue,pitch=0.0,gain=1.0,strength=1.0):
	# Every platform plays the same audio; only the motor output is mobile.
	play(sound,pitch,gain)
	if cue:pulse(cue,strength)

func chip_tick(ratio):
	paired("slide","slide",lerpf(0.86,1.24,ratio),1.0,lerpf(0.82,1.18,ratio))

func hover(piece,index):
	var now=Time.get_ticks_msec()
	if now-last_hover<60 or now-last_pick<80:return
	last_hover=now
	play("lift" if piece else "select",0.89+minf(index,24)*0.012,0.38)

func pick(piece,up,steps=0):
	var now=Time.get_ticks_msec()
	if now-last_pick<50:return
	last_pick=now
	var rise=minf(steps,10)*0.026
	paired("lift" if piece else "select","select",1.02+rise if up else 0.94-rise,1.0 if not steps else 0.82,1.0 if not steps else 0.85)

func await_action(op):
	# Guest actions land on a later frame. Suppress just the deferred button
	# click; the authoritative snapshot supplies the actual sound and pulse.
	if op in ["fold","call","raise","check","one","two","three","four","play","bid","pass","trump","arrange","peek","up","duel","hit","stand","split","double","exchange","lack","discard","hu","pong","kong","move","resign","claim"] or op.begins_with("chi"):
		feedback_id+=1

func button(before):
	# A confirmed action may already have played its own sound this frame.
	if before!=feedback_id:return
	paired("click","click",0.0,0.72)

func transition(old,v,confirmed_move=true):
	if v.phase==0 or v.get("observer",false) or v.get("paused",false):return
	var fresh=old.get("game_id",-1)!=v.game_id or old.get("hand",-1)!=v.hand or old.get("phase",0)==0
	var ended=v.phase==5 and old.get("phase")!=5
	var changed=fresh or old.get("turn")!=v.turn or old.get("phase")!=v.phase
	var mine=not fresh and (old.turn==v.me or v.get("shared",false))
	var before=feedback_id
	var cue=""
	if fresh:
		if v.phase!=5 and v.game_id<9:play("shuffle")
		if v.phase!=5:
			play("tile" if v.game_id==9 else "move" if v.game_id>=10 else "deal")
			if v.turn!=v.me or v.get("shared",false):cue="select"
	elif v.game_id>=10:
		if not confirmed_move and not ended:return
		if confirmed_move and v.last>=0 and v.last!=old.last and v.board!=old.board:
			var capture=old.board[int(v.last/100)%100]!=0 or old.board.count(0)<v.board.count(0)
			play("capture" if capture else "move")
			cue="capture" if capture or v.checked else "play"
			if v.checked:play("threat")
	elif v.game_id==0:
		var i=int(old.turn)
		if i>=0 and i<v.seats.size() and old.phase!=5:
			var p=v.seats[i]
			var prior=old.seats[i]
			if prior.active and not p.active:
				play("fold")
				if mine:cue="play"
			elif p.status=="全下" and prior.status!=p.status:
				play("allin")
				if mine:cue="allin"
			elif p.total>prior.total or (ended and p.status in ["跟注","下注","加注"]):
				var raised=v.target>old.target or p.status in ["加注","下注"]
				play("raise" if raised else "call")
				if mine:cue="raise" if raised else "play"
			elif changed and prior.bet==old.target:
				play("check")
				if mine:cue="play"
		if v.board.size()>old.board.size():
			if old.seats.any(func(s):return s.bet>0):play("push")
			play("flip")
		if v.freezeout and v.seats[int(v.me)].place>1 and not old.seats[int(v.me)].place:play("out")
	elif v.game_id==9:
		if v.details.size()>old.details.size():
			play("hu")
			if mine:cue="win"
		elif v.melds!=old.melds:
			for j in v.melds.size():
				if v.melds[j].size()>old.melds[j].size():
					play({3:"pong",4:"kong"}.get(int(v.melds[j].back()[1]),"tile"))
					if j==v.me:cue="capture"
		elif changed or old.get("wall")!=v.wall:
			play("tile")
			if mine:cue="play"
	elif v.pot>old.pot:
		play("call")
		if mine:cue="raise"
	elif changed or v.board!=old.board or v.get("hands")!=old.get("hands") or v.seats[int(v.me)].cards!=old.seats[int(v.me)].cards:
		play("flip")
		if mine:cue="play"
	if ended and not fresh:
		if v.game_id in [0,4,8]:play("award")
		if int(v.me) in v.winners and v.game_id!=9:play("victory")
		if before==feedback_id:play("check")
		cue="win" if int(v.me) in v.winners else "end"
	if changed:
		last_second=-1
		if v.turn==v.me and v.phase!=5 and not v.auto and not v.get("shared",false) and not v.get("running_out",false):
			play("turn",0.0,0.75)
			if not cue:cue="turn"
	if cue and not v.auto and not old.get("auto",false):pulse(cue)

func clock(t):
	if t.menu or t.covered or t.net.mode=="SOLO" or t.current.is_empty():return
	var v=t.current
	if v.get("paused",false) or v.get("observer",false) or v.phase in [0,5] or v.turn!=v.me or v.auto or v.game_id>=10:return
	var left=ceili((t.net.until-Time.get_ticks_msec())/1000.0)
	if left in range(1,6) and left!=last_second:
		last_second=left
		play("tick")

func settings(t,back=Callable()):
	var rows=[]
	var labels=t.tr2(["总音量","界面点击","发牌与翻牌","筹码碰撞","棋子与麻将","行动与倒计时"],["Master","Interface","Cards","Chips","Pieces & tiles","Turn & countdown"])
	var i=0
	for k in DEFAULTS:
		rows.append([labels[i]+"   ·   %d%%"%(levels[k]*25),change.bind(t,k,SAMPLES[i],back),t.JADE if levels[k] else t.PANE])
		i+=1
	rows.append([t.tr2("试听加注","Preview raise"),paired.bind("raise","raise"),t.SKY])
	rows.append([t.tr2("试听发牌","Preview deal"),paired.bind("deal","select"),t.SKY])
	var mobile=touch.supported()
	if mobile:rows.append([touch.label(t),cycle_touch.bind(t,back),t.JADE if touch.level else t.PANE])
	var title=t.tr2("音效设置与震动","Sound & haptics") if mobile else t.tr2("音效设置","Sound settings")
	t.dialog.present_grid(t,title,t.tr2("点击调节并试听 · 0% 关闭 · 自动保存","Tap to adjust and preview · 0% mutes · Saved automatically"),rows,3 if mobile else 2,back if back.is_valid() else t.dialog.dismiss)
	t.dialog.local_options=back.is_valid()

	for b in t.dialog.holder.get_children():
		if b is Button and b.pressed.is_connected(t.click_sound):b.pressed.disconnect(t.click_sound)

func cycle_touch(t,back=Callable()):
	touch.cycle(t)
	settings(t,back)

func change(t,key,sample,back=Callable()):
	var k=key if key=="volume" else "sfx_"+key
	if back.is_valid():
		t.personal.save(t,k,(t.cfg[k]+1)%5)
		t.muted=false
		configure(t.cfg,false)
	else:t.adjust(k)
	settings(t,back)
	play(sample)
