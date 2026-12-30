extends RefCounted
const PRESETS=[[5000,20,15],[5000,50,10],[3000,50,5],[1500,50,2],[20000,50,15],[3000,50,3]]
const VALUES={
	"threshold":[0,10,25,50,100],"quota":[0,1,2,3,4,5,6],"cutoff":[3,1,2,4,5,6,8,10],
	"reentry":[0,1,2,3],"addon":[0,1],"late":[0,1,2,3,4,6,8],"bba":[0,1,2,3,4,5,6,8,10],
	"ties":[0,1],"rest":[0,15,30,45,60],"protect":[0,1,2,3],"fee":[1,0,2]}
const CN=["补码阈值","累计补码上限","截止级别","重新报名次数","一次增购","延迟报名至","大盲前注自","同筹淘汰","休息间隔","现金桌保护","EV 费率"]
const EN=["Rebuy below / at","Rebuy cap","Last level","Re-entries","Add-on","Late reg to","BBA from","Bust ties","Break every","Protection","EV fee"]

static func read(d):
	var result={}
	for k in VALUES:
		var n=int(d.get(k,VALUES[k][0]))
		result[k]=n if n in VALUES[k] else VALUES[k][0]
	return result

static func describe(t,k,n):
	match k:
		"protect":return t.tr2(["关闭","全下保险","EV 提前结算","发两次"],["Off","Insurance","EV cashout","Run twice"])[n]
		"threshold","fee":return "%d%%"%n
		"ties":return t.tr2("庄左优先","Left of D") if n else t.tr2("并列","Shared")
		"quota":return "×%d"%n if n else t.tr2("按次数","By count")
		"addon":return t.tr2("开","On") if n else t.tr2("关","Off")
		"rest":return "%d min"%n if n else t.tr2("关","Off")
		"bba","late","cutoff":return "L%d"%n if n else t.tr2("关","Off")
	return str(n)

static func show(t,d,back,locked=false):
	d.merge(read(d))
	var rows=[]
	var i=0
	for k in VALUES:
		var cash=k in ["protect","fee"]
		var name=t.tr2(CN,EN)[i]
		i+=1
		if cash==d.freezeout:continue
		var disabled=locked or (k=="bba" and d.style in [4,8]) or (cash and d.style>=7)
		rows.append([name+" · "+describe(t,k,int(d[k])),cycle.bind(t,d,k,back),t.PANE if disabled else t.SKY,disabled])
	if d.freezeout:
		rows.append([t.tr2("补码次数","Rebuys")+" · "+str(d.get("event_limit",0)),cycle.bind(t,d,"event_limit",back),t.JADE,locked])
		rows.append([t.tr2("比赛预设","Presets"),presets.bind(t,d,back),t.GOLD,locked])
	var hint=t.tr2("阈值按初始筹码比例 · 每次一份初始筹码 · 超时放弃 · 每次休息 5 分钟","Threshold % of starting stack · One stack each · Timeout declines · 5 min breaks") if d.freezeout else t.tr2("单公共牌桌可选 · 多板及对庄沿用原桌规 · 仅虚拟筹码","Single-board games only · Multi-board and dealer games keep their rules · Play chips")
	t.dialog.present_grid(t,t.tr2("高级规则","Advanced rules"),hint,rows,3 if d.freezeout else 2,back)

static func cycle(t,d,k,back):
	var choices=range(7) if k=="event_limit" else VALUES[k]
	d[k]=choices[(choices.find(d.get(k,0))+1)%choices.size()]
	show(t,d,back)

static func presets(t,d,back):
	var rows=[]
	var labels=t.tr2(["休闲","标准","快速","极速","深筹","飞行"],["Casual","Standard","Fast","Turbo","Deep","Flight"])
	for i in PRESETS.size():
		var p=PRESETS[i]
		rows.append([labels[i]+" · %d · %d/%d · %d min"%[p[0],p[1]/2,p[1],p[2]],select.bind(t,d,i,back),t.SKY])
	t.dialog.present_grid(t,t.tr2("比赛预设","Tournament presets"),t.tr2("初始筹码 · 盲注 · 升盲间隔 · 行动 15 秒","Stack · Blinds · Levels · 15s action clock"),rows,2,show.bind(t,d,back))

static func select(t,d,i,back,mins=0):
	if i==5 and not mins:
		var rows=[]
		for m in [30,60,90,120]:rows.append(["≈ %d min"%m,select.bind(t,d,i,back,m),t.SKY])
		t.dialog.present_grid(t,t.tr2("飞行赛时长建议","Flight schedule"),t.tr2("每级 3 分钟 · 预计 10 级起，长航程适当放缓升盲，不保证结束时间","3 min base · Slower levels for longer flights · End time is approximate"),rows,2,presets.bind(t,d,back))
		return
	var p=PRESETS[i]
	d.minutes={60:5,90:10,120:15}.get(mins,p[2])
	if d.has("buy"):
		d.buy=p[0]
		d.bb=p[1]
		d.timer=15
	else:
		for j in 3:t.options[j]=t.VALUES[j].find([p[0],p[1],15][j])
	back.call()
