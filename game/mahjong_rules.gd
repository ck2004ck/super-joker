extends RefCounted
# IDs are part of the save filename and LAN protocol. Append only.
enum {CLASSIC, BATTLE, ENDLESS, GUANGDONG, CHANGSHA, MCR, CHONGQING, CHICKEN, RED, HANGZHOU, NANJING, HARBIN}
const CN=["四川血战 · 简版","四川 · 血战到底","四川 · 血流成河","广东 · 推倒胡","湖南 · 长沙麻将","国标麻将 · 常用番","重庆 · 血战到底","广东 · 鸡平胡","湖南 · 红中麻将","浙江 · 杭州麻将","江苏 · 南京麻将","东北 · 哈尔滨麻将"]
const EN=["Sichuan Classic","Sichuan Battle","Sichuan Endless","Guangdong","Changsha","MCR · Common patterns","Chongqing","Guangdong Chicken","Hunan Red Dragon","Hangzhou","Nanjing","Harbin"]
const ORDER=[MCR,NANJING,HANGZHOU,BATTLE,ENDLESS,CHONGQING,GUANGDONG,CHICKEN,CHANGSHA,RED,HARBIN,CLASSIC]
const ALIASES=["川渝成都","川渝成都","川渝成都","广州深圳","长沙","中国竞技八番","川渝重庆","广州鸡平糊","赖子癞子","江浙财神","江浙金陵砸二跑二十","黑龙江"]
const HINT=["108 张 · 旧存档","换三张 · 胡后离场","换三张 · 多次胡","136 张 · 含字牌","可吃 · 二五八将","八分起和 · 补花","定缺 · 自摸加底","可吃 · 三番爆胡","红中百搭 · 自摸","白板财神 · 自摸","二十硬花 · 砸二跑二十","开门 · 幺九 · 顺刻"]
const SHORT=["Legacy","Exchange · Exit","Exchange · Repeat","136 tiles","Chow · 2/5/8","8 minimum · Flowers","Void · Draw +1","Chow · 3 fan cap","Red wild · Draw only","White wild · Draw only","20 flowers · Base 20","Open · Terminals"]
const RULES=[
	"先定缺，缺门先打。胡后离场，每家应付 1 分。",
	"顺向换三张、定缺，缺门先打。胡后离场，最多三家胡。",
	"顺向换三张、定缺。胡后锁听，摸打到牌墙耗尽，可多次胡。",
	"136 张含字牌，不吃，无花无癞子。首胡结束。",
	"108 张，可吃。小胡限二五八将，清一色、碰碰胡、七对不限将。",
	"144 张，可吃，自动补花。常用番练习桌，不含全部 81 番。花外满 8 分起和，花每张加 1。三家各付 8，点炮者另付番分，自摸三家各加番分。",
	"108 张，不换牌，定缺先打，不吃。胡后离场，支持一炮多响。自摸每家加 1 底。",
	"136 张，可吃。鸡胡 1、全顺平胡 2、碰碰胡或混一色 4、清一色 8。自摸翻倍，封顶 8。十三幺 64；不胡七对。",
	"112 张，不吃，只自摸。红中百搭，不可碰杠；四中直接胡。每家 2 分，七对或无中各翻倍，四中 8 分。",
	"136 张，可吃，只自摸。固定白板财神，不可吃碰杠。每家 2 分，七对、财神配摸牌作将（爆头）各翻倍。",
	"144 张，不吃。中发白及春夏秋冬梅兰竹菊为硬花，自动补花。开门小胡须 4 硬花，门清或大胡不限。底 20，软硬花各 2，门清加 20（七对除外）。混一色、对对胡各 40，清一色、全球独钓各 60，七对 80 起。无花果加 60，杠后开花加 60。点炮可多响，自摸三家各一份。庄胡或流局连庄。",
	"112 张，可吃。须开门、至少两门数牌、有幺九或中、有顺有刻（中作将可代刻）。不可手把一，不摸宝。点炮 1，自摸每家 2。"]
const EN_RULES=[
	"Void a suit first. Winners leave. One point.",
	"Exchange three, void a suit. Winners leave, up to three.",
	"Exchange, void a suit. Lock after winning; repeat wins allowed.",
	"136 tiles with honors, no chow, flowers or wilds.",
	"108 tiles, chow allowed. Basic wins need a 2, 5 or 8 pair.",
	"144 tiles. Chow. Common patterns only. Need 8 before flowers (+1 each). All pay 8; discarder also pays fan, or all add fan on self-draw.",
	"Void a suit without exchanging. No chow. Winners leave. Self-draw adds 1.",
	"Chow. Mixed sets 1, runs 2, trips or half flush 4, flush 8. Double on draw, cap 8. Orphans 64. No seven pairs.",
	"112 tiles. No chow. Red wild, no calls on it. Draw only: 2 each, double for pairs or no wilds. Four reds win 8.",
	"136 tiles. Chow. White wild, no calls on it. Draw only: 2 each. Double for pairs and pairing the draw with a white.",
	"144 tiles. No chow. Replace dragons and 8 flowers. Open small wins need 4 hard flowers. Base 20 + 2 per flower. Closed +20 except pairs. Mixed flush or trips +40; flush or four calls +60; pairs +80 or more. No flowers or kong draw +60 each. Multi-win. Dealer repeats on win or draw.",
	"112 tiles. Open, two or more suits, terminal or red, run and triplet (red pair can replace triplet). No fourth call or treasure. Discard 1, draw 2 each."]

static func rules(i,en):
	var s=(EN_RULES if en else RULES)[i]
	if i in [BATTLE,ENDLESS,GUANGDONG,CHANGSHA,CHONGQING]:
		s+=("\nBase 1. Double for flush, pairs, trips and each kong. Cap 16." if en else "\n底 1，清一色、七对或碰碰胡及每杠各翻倍，封顶 16。")
		if i!=CHONGQING:s+=(" Double on draw." if en else "自摸再翻倍。")
	return (EN if en else CN)[i]+" · "+s

static func kinds(i):
	if i in [RED,HARBIN]:return range(27)+[31]
	if i==NANJING:return range(31)
	return range(34 if i in [GUANGDONG,MCR,CHICKEN,HANGZHOU] else 27)

static func wall(i):
	var tiles=kinds(i)
	if i==NANJING:tiles+=range(31,34)
	return tiles+tiles+tiles+tiles+(range(34,42) if i in [MCR,NANJING] else [])

static func wild(i):
	return 31 if i==RED else 33 if i==HANGZHOU else -1

static func chow(i):
	return i in [CHANGSHA,MCR,CHICKEN,HANGZHOU,HARBIN]
