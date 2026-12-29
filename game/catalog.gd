extends RefCounted
const CN=["德州扑克","掼蛋","三人斗地主","多人斗地主","炸金花","跑得快","升级 / 拖拉机","十三水","21 点","麻将","中国象棋","国际象棋"]
const EN=["Texas Hold’em","Guandan","Landlord · 3","Landlord · 4+","Three Card","Run Fast","Tractor","Chinese Poker","Blackjack","Mahjong","Xiangqi","Chess"]
const MIN=[2,4,3,4,2,3,4,2,1,4,2,2]
const MAX=[22,8,3,6,17,6,8,8,11,4,2,2]
const OPEN=[0,1,2,3,4,5,6,7,8,9,10,11]
const EXTENDED=[1,3,5,6,7]
const REGIONS=["四川血战 · 简版","四川 · 血战到底","四川 · 血流成河","广东 · 推倒胡","湖南 · 长沙麻将"]
const REGIONS_EN=["Sichuan Classic","Sichuan Battle","Sichuan Endless","Guangdong","Changsha"]
static func allowed(id,n):
	return n>=MIN[id] and n<=MAX[id] and (id not in [1,6] or n%2==0)
static func slots(id):
	return range(MAX[id],MIN[id]-1,-1).filter(func(n):return allowed(id,n))
const HELP=[
	["两张底牌与五张公共牌中选出最强五张","Make five from two hole cards and the board"],
	["对家组队 · 红桃级牌百搭 · 滑动选牌","Partners sit opposite · Heart level cards are wild"],
	["叫分抢地主 · 一打二 · 炸弹、春天翻倍","Bid for the kitty · Bombs and springs double"],
	["双副牌 · 四人经典 / 五、六人扩展","Two decks · Classic 4 or extended 5 / 6"],
	["看牌后跟注翻倍 · 选人比牌 · 最多十轮","Peek to double your cost · Showdown in 10 rounds"],
	["三至六人 · 有牌必压 · 报单放大","3–6 players · Must beat if possible"],
	["对家配合 · 亮主扣底","Team trick-taking"],
	["十三张牌分成三道","Arrange three hands"],
	["庄家 17 点停牌 · 允许一次分牌","Dealer stands on 17 · Split once"],
	["地方玩法 · 选择地区与规则","Choose regional house rules"],
	["楚河汉界 · 红方先行","Red moves first"],
	["王车易位 · 升变 · 白方先行","Castling · Promotion · White moves first"]]
static func count(id,en=false):
	return ("4 / 6 / 8" if id in [1,6] else str(MIN[id])+("–"+str(MAX[id]) if MIN[id]!=MAX[id] else ""))+(" players" if en else " 人")
